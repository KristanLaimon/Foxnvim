-- ============================================================================
-- FOX PLUGIN: Environments -- Multi-Project Workspace Container (Slots 1..9)
-- ============================================================================
-- WHAT IT DOES
--   1. Manages up to 9 concurrent, isolated project environments inside a single
--      Neovim instance without running multiple separate windows/processes.
--   2. Switch instantly between project cwds with <C-S-1>..<C-S-9> (and terminal
--      compat aliases <C-!>..<C-(>).
--   3. Provides a full interactive CRUD menu (<C-S-e> or :EnvironmentMenu) to
--      list, switch, create, rename, and close environment slots.
--   4. Scopes LSP servers per environment:
--      - On environment close: automatically stops all LSP clients whose root_dir
--        belongs to that closed environment.
--      - On environment switch: keeps dormant LSPs intact in memory (0% CPU)
--        instead of killing and cold-booting language servers.
--   5. Scopes terminals per environment:
--      - Each environment owns its own 9 terminal slots (<A-1>..<A-9>).
--      - Background terminal jobs keep running in their respective project roots.
--      - Closing an environment terminates its scoped terminal jobs.
--   6. Bufferline & UI Isolation:
--      - Bufferline tabs only show files belonging to the active environment.
--      - A discreet statusline indicator shows `󰒋 [Env N: name]` ONLY when > 1
--        environments are active. When only 1 environment is active, nothing is shown.
--   7. Session-only environments & Workspaces Compatibility:
--      - Environment state lives only in RAM until Neovim exits.
--      - Can export any environment slot as a named Workspace (:EnvironmentSaveAsWorkspace)
--        or load any saved Workspace into a slot (:EnvironmentLoadWorkspace).
-- ============================================================================

local lazy_req = require("fox.core.lazy_require")
local path = lazy_req("fox.core.path")
local DesktopEnvironment = require("fox.core.desktop_environment")

local M = {}

-- ============================================================================
-- CONFIGURATION
-- ============================================================================

M.settings = {
	--- Title on every notification from this module.
	notify_title = "FOX Environments",

	--- Maximum number of environment slots (1..9 for numeric pad/number row).
	max_slots = 9,

	--- Filetypes treated as transient UI during environment switches.
	transient_filetypes = {
		"TaskRunner",
		"toggleterm",
		"neo-tree",
		"alpha",
		"dashboard",
		"FoxGitCenter",
		"FoxConflict",
		"FoxConflictResult",
		"FoxLogDiff",
		"FoxDiffSidebar",
		"FoxDiffMode",
		"gitcommit",
	},

	keys = {
		--- Open the Environments CRUD menu.
		menu = { "<C-S-e>", "<C-S-E>", "<leader>ee" },
		--- Quick slot selection prefix: the slot number is appended (<C-S-1>..<C-S-9>).
		slot_prefix = "<C-S-",
		--- Terminal-compatible symbol prefix when Shift+1..9 produces symbols under Ctrl.
		symbols = { "!", "@", "#", "$", "%", "^", "&", "*", "(" },
	},
}

-- Fast O(1) transient lookup set (avoiding linear table scans and GC allocations)
local transient_set = {}
for _, ft in ipairs(M.settings.transient_filetypes) do
	transient_set[ft] = true
end

-- ============================================================================
-- STATE (Global for reload survival and cross-module inspection)
-- ============================================================================

_G._fox_environments = _G._fox_environments or {}
_G._fox_active_env_slot = _G._fox_active_env_slot or 1

-- Module-level fast caches
local _normalized_cwds = {}
local _active_count = 0
local _has_multiple_envs = false
local _cached_indicator = ""
local _cached_indicator_slot = nil

--- Synchronizes internal cached metrics for sub-millisecond query lookups.
local function sync_internal_state()
	local count = 0
	_normalized_cwds = {}
	for slot = 1, M.settings.max_slots do
		local env = _G._fox_environments[slot]
		if env ~= nil then
			count = count + 1
			if env.cwd and env.cwd ~= "" then
				_normalized_cwds[slot] = path.normalize(env.cwd)
			end
		end
	end
	_active_count = count
	_has_multiple_envs = (count > 1)
	_cached_indicator = ""
	_cached_indicator_slot = nil
end

-- ============================================================================
-- NOTIFICATIONS
-- ============================================================================

--- Notification helper.
--- @param msg string
--- @param level integer|nil
local function notify(msg, level)
	vim.notify(msg, level or vim.log.levels.INFO, { title = M.settings.notify_title })
end

--- Formats relative elapsed time.
--- @param timestamp integer|nil
--- @return string
local function format_relative_time(timestamp)
	if not timestamp then
		return ""
	end
	local diff = os.time() - timestamp
	if diff < 60 then
		return "just now"
	end
	local units = {
		{ limit = 3600, seconds = 60, label = "min" },
		{ limit = 86400, seconds = 3600, label = "hour" },
		{ limit = math.huge, seconds = 86400, label = "day" },
	}
	for _, unit in ipairs(units) do
		if diff < unit.limit then
			local value = math.floor(diff / unit.seconds)
			return string.format("%d %s%s ago", value, unit.label, value > 1 and "s" or "")
		end
	end
	return ""
end

-- ============================================================================
-- QUERY & METRIC API
-- ============================================================================

--- Returns the currently active environment slot number (1..9).
--- @return integer
function M.get_active_slot()
	return _G._fox_active_env_slot or 1
end

--- Returns environment record for a slot, or nil.
--- @param slot integer
--- @return table|nil
function M.get_environment(slot)
	return _G._fox_environments[slot]
end

--- Returns the currently active environment record, or nil.
--- @return table|nil
function M.get_active_environment()
	return _G._fox_environments[M.get_active_slot()]
end

--- Returns total number of currently configured active environments (O(1)).
--- @return integer
function M.get_active_count()
	if _active_count == 0 and not vim.tbl_isempty(_G._fox_environments) then
		sync_internal_state()
	end
	return _active_count
end

--- True when more than one environment is active (O(1)).
--- @return boolean
function M.has_multiple_environments()
	if _active_count == 0 and not vim.tbl_isempty(_G._fox_environments) then
		sync_internal_state()
	end
	return _has_multiple_envs
end

--- Formats statusline indicator badge for the active environment.
--- Returns an empty string when <= 1 environment is active, so Lualine renders nothing.
--- @return string
function M.indicator_status()
	if not M.has_multiple_environments() then
		return ""
	end
	local cur_slot = M.get_active_slot()
	if _cached_indicator ~= "" and _cached_indicator_slot == cur_slot then
		return _cached_indicator
	end

	local env = M.get_environment(cur_slot)
	local label = env and (env.name or env.cwd_name) or ("Env " .. cur_slot)
	_cached_indicator = string.format("󰒋 [%d: %s]", cur_slot, label)
	_cached_indicator_slot = cur_slot
	return _cached_indicator
end

-- ============================================================================
-- BUFFER & LSP SCOPING HELPERS
-- ============================================================================

--- Checks if a buffer belongs to neo-tree or transient UI (O(1) lookup).
--- @param buf integer
--- @return boolean
local function is_transient_buffer(buf)
	if not vim.api.nvim_buf_is_valid(buf) then
		return false
	end
	local bt = vim.bo[buf].buftype
	if bt == "terminal" or bt == "nofile" or bt == "quickfix" or bt == "prompt" or vim.b[buf].fox_is_task then
		return true
	end
	local ft = vim.bo[buf].filetype
	return ft == "neo-tree" or transient_set[ft] == true
end

--- Checks if neo-tree occupies any window.
--- @return boolean, integer|nil winid
local function is_neotree_open()
	for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
		if vim.api.nvim_win_is_valid(win) then
			local buf = vim.api.nvim_win_get_buf(win)
			if vim.api.nvim_buf_is_valid(buf) and vim.bo[buf].filetype == "neo-tree" and not vim.b[buf].fox_query_root then
				return true, win
			end
		end
	end
	return false, nil
end

function M.is_buffer_in_current_environment(bufnr)
	if not M.has_multiple_environments() then
		return true
	end
	if not vim.api.nvim_buf_is_valid(bufnr) then
		return false
	end

	local cur_slot = M.get_active_slot()
	local assigned_slot = vim.b[bufnr].fox_env_slot

	if assigned_slot ~= nil then
		return assigned_slot == cur_slot
	end

	local name = vim.api.nvim_buf_get_name(bufnr)
	if name == "" then
		-- Unnamed buffer belongs to the current session
		return true
	end

	local norm_name = path.normalize(name)
	local cur_norm_cwd = _normalized_cwds[cur_slot]

	if cur_norm_cwd and (norm_name == cur_norm_cwd or path.relative_to(norm_name, cur_norm_cwd) ~= nil) then
		vim.b[bufnr].fox_env_slot = cur_slot
		return true
	end

	-- Check if it belongs to another active environment
	for slot = 1, M.settings.max_slots do
		if slot ~= cur_slot then
			local other_norm_cwd = _normalized_cwds[slot]
			if other_norm_cwd and (norm_name == other_norm_cwd or path.relative_to(norm_name, other_norm_cwd) ~= nil) then
				vim.b[bufnr].fox_env_slot = slot
				return false
			end
		end
	end

	-- Old workspace buffers must not be adopted by whichever environment renders first.
	return false
end

--- Returns active LSP client names attached to buffers in the given environment.
--- @param env table
--- @return string[] client_names
function M.get_environment_lsps(env)
	if not env or not env.cwd then
		return {}
	end
	local get_clients = vim.lsp.get_clients or vim.lsp.get_active_clients
	if not get_clients then
		return {}
	end

	local norm_cwd = _normalized_cwds[env.slot] or path.normalize(env.cwd)
	local seen = {}
	local names = {}

	for _, client in ipairs(get_clients()) do
		local root = client.config and client.config.root_dir or client.root_dir
		if root then
			local norm_root = path.normalize(root)
			if norm_root == norm_cwd or path.relative_to(norm_root, norm_cwd) ~= nil then
				if not seen[client.name] then
					seen[client.name] = true
					table.insert(names, client.name)
				end
			end
		end
	end
	return names
end

--- Stops all LSP clients strictly scoped to an environment being closed,
--- provided no other active environment shares the exact same cwd.
--- @param env table
function M.stop_environment_lsps(env)
	if not env or not env.cwd then
		return
	end
	local norm_cwd = _normalized_cwds[env.slot] or path.normalize(env.cwd)

	-- Check if any remaining active environment shares this cwd
	for slot = 1, M.settings.max_slots do
		local other = _G._fox_environments[slot]
		if other and other ~= env and other.cwd then
			local other_cwd = _normalized_cwds[slot] or path.normalize(other.cwd)
			if other_cwd == norm_cwd then
				return
			end
		end
	end

	local get_clients = vim.lsp.get_clients or vim.lsp.get_active_clients
	if not get_clients then
		return
	end

	for _, client in ipairs(get_clients()) do
		local root = client.config and client.config.root_dir or client.root_dir
		if root then
			local norm_root = path.normalize(root)
			if norm_root == norm_cwd or path.relative_to(norm_root, norm_cwd) ~= nil then
				pcall(function()
					client:stop()
				end)
			end
		end
	end
end

-- ============================================================================
-- DESKTOP AND PROJECT STATE
-- ============================================================================

local function desktop_for(env)
	if not env.desktop then
		env.desktop = DesktopEnvironment.new()
	end
	return env.desktop
end

local function ensure_current_slot_initialized()
	local slot = M.get_active_slot()
	local env = _G._fox_environments[slot]
	if not env then
		local cwd = vim.fn.getcwd()
		local name = vim.fn.fnamemodify(cwd, ":t")
		env = {
			slot = slot,
			id = string.format("env_%d_%d", slot, os.time()),
			name = name ~= "" and name or cwd,
			cwd = cwd,
			cwd_name = name,
			created_at = os.time(),
			updated_at = os.time(),
			buffers = {},
			terminals = _G._fox_terminals or {},
		}
		_G._fox_environments[slot] = env
		sync_internal_state()
	end
	return env
end

function M.get_desktop()
	local env = ensure_current_slot_initialized()
	local desktop = desktop_for(env)
	desktop:capture(true)
	return desktop
end

local function snapshot_project(env)
	env.updated_at = os.time()
	env.terminals = _G._fox_terminals or env.terminals
	env.selected_terminal = _G._fox_selected_terminal or 1
	env.neotree_open = is_neotree_open()
	env.buffers = {}
	for _, buf in ipairs(vim.api.nvim_list_bufs()) do
		if vim.b[buf].fox_env_slot == env.slot and not is_transient_buffer(buf) then
			vim.b[buf].fox_env_listed = vim.bo[buf].buflisted
			if vim.bo[buf].buflisted then
				env.buffers[#env.buffers + 1] = vim.api.nvim_buf_get_name(buf)
			end
		end
	end
end

local function activate_project(env)
	_G._fox_active_env_slot = env.slot
	_G._fox_terminals = env.terminals
	_G._fox_selected_terminal = env.selected_terminal or 1
	sync_internal_state()
	for _, buf in ipairs(vim.api.nvim_list_bufs()) do
		if not is_transient_buffer(buf) then
			local listed = M.is_buffer_in_current_environment(buf) and vim.b[buf].fox_env_listed ~= false
			if vim.b[buf].fox_env_slot == nil and vim.api.nvim_buf_get_name(buf) == "" then
				listed = false
			end
			if vim.bo[buf].buflisted ~= listed then
				vim.bo[buf].buflisted = listed
			end
		end
	end
	local buf = vim.api.nvim_get_current_buf()
	if not is_transient_buffer(buf) and vim.api.nvim_buf_get_name(buf) == "" then
		vim.b[buf].fox_env_slot = env.slot
		vim.bo[buf].buflisted = true
	end
end

local function refresh_desktop()
	for module, method in pairs({
		["fox.ui.statusline_git"] = "invalidate",
		["fox.ui.statusline"] = "refresh",
		["fox.ui.tabline"] = "refresh",
		["plugins.fox.tools.workspaces"] = "update_badge",
	}) do
		local loaded = package.loaded[module]
		if type(loaded) == "table" and loaded[method] then
			pcall(loaded[method])
		end
	end
	vim.cmd.redrawtabline()
	vim.cmd.redrawstatus()
end

--- Creates a new environment in `slot` pointing to `dir`.
--- @param slot integer Target slot 1..9.
--- @param dir string Target directory path.
--- @param name string|nil Custom friendly label.
--- @param auto_switch boolean|nil Whether to switch immediately after creation.
--- @return table|nil env Created environment record.
function M.create_environment(slot, dir, name, auto_switch)
	if type(slot) ~= "number" or slot < 1 or slot > M.settings.max_slots then
		notify("Slot must be a number between 1 and " .. M.settings.max_slots, vim.log.levels.ERROR)
		return nil
	end

	dir = path.normalize(dir or vim.fn.getcwd())
	if vim.fn.isdirectory(dir) == 0 then
		notify("Directory does not exist: " .. dir, vim.log.levels.ERROR)
		return nil
	end

	-- Make sure slot 1 is captured if we are adding another environment
	local current = ensure_current_slot_initialized()
	desktop_for(current):capture(true)
	local previous = _G._fox_environments[slot]

	local cwd_name = vim.fn.fnamemodify(dir, ":t")
	if cwd_name == "" then
		cwd_name = dir
	end

	name = (name and name ~= "") and name or cwd_name

	local env = {
		slot = slot,
		id = string.format("env_%d_%d", slot, os.time()),
		name = name,
		cwd = dir,
		cwd_name = cwd_name,
		created_at = os.time(),
		updated_at = os.time(),
		buffers = {},
		terminals = previous and previous.terminals or {},
		selected_terminal = previous and previous.selected_terminal,
		desktop = previous and previous.desktop or DesktopEnvironment.new(),
		neotree_open = previous and previous.neotree_open or false,
	}

	_G._fox_environments[slot] = env
	if slot == M.get_active_slot() then
		_G._fox_terminals = env.terminals
	end
	sync_internal_state()
	notify(string.format("Created Environment #%d: '%s' (%s)", slot, name, cwd_name))

	if auto_switch ~= false then
		M.switch_environment(slot)
	end

	return env
end

--- Follow project changes made by Recent Projects, file explorers, or :cd.
function M.update_current_directory()
	ensure_current_slot_initialized()
	local env = M.get_active_environment()
	local cwd = path.normalize(vim.fn.getcwd())
	if path.normalize(env.cwd) == cwd then
		return
	end
	local name = vim.fn.fnamemodify(cwd, ":t")
	if env.name == env.cwd_name then
		env.name = name
	end
	env.cwd, env.cwd_name = cwd, name
	env.updated_at = os.time()
	sync_internal_state()
end

--- Switches to the target environment's live desktop.
--- @param target_slot integer Target slot 1..9.
--- @param callback function|nil
--- @return boolean ok
function M.switch_environment(target_slot, callback)
	if type(target_slot) ~= "number" or target_slot < 1 or target_slot > M.settings.max_slots then
		notify("Target slot must be between 1 and " .. M.settings.max_slots, vim.log.levels.ERROR)
		return false
	end

	if vim.g._fox_environment_switching then
		return false
	end
	local cur_slot = M.get_active_slot()
	if target_slot == cur_slot and _G._fox_environments[target_slot] then
		local directory = _G._fox_environments[target_slot].cwd
		if path.normalize(vim.fn.getcwd()) ~= path.normalize(directory) then
			local ok, err = pcall(vim.api.nvim_set_current_dir, directory)
			if not ok then
				notify(tostring(err), vim.log.levels.ERROR)
				return false
			end
		end
		notify(string.format("Already in Environment #%d (%s)", cur_slot, _G._fox_environments[cur_slot].name or ""))
		if callback then
			callback()
		end
		return true
	end

	local target_env = _G._fox_environments[target_slot]
	if not target_env then
		M.select_project_for_slot(target_slot, callback)
		return false
	end

	if vim.fn.isdirectory(target_env.cwd) ~= 1 then
		notify("Directory does not exist: " .. target_env.cwd, vim.log.levels.ERROR)
		return false
	end

	local cur_env = ensure_current_slot_initialized()
	local owner = DesktopEnvironment.owner(vim.api.nvim_get_current_tabpage())
	if not owner or owner == cur_env.desktop then
		M.update_current_directory()
	end
	snapshot_project(cur_env)
	local source, target = desktop_for(cur_env), desktop_for(target_env)
	local previous_cwd = vim.fn.getcwd(-1, -1)
	vim.g._fox_environment_switching = true
	local ok, err = source:MoveTo(target, function()
		-- Existing tab/window local directories are part of the desktop.
		if vim.fn.haslocaldir() == 0 then
			vim.api.nvim_set_current_dir(target_env.cwd)
		end
		activate_project(target_env)
	end, function()
		activate_project(cur_env)
		if vim.fn.haslocaldir() == 0 then
			vim.api.nvim_set_current_dir(previous_cwd)
		end
	end)
	vim.g._fox_environment_switching = false
	if not ok then
		notify("Could not switch desktop: " .. tostring(err), vim.log.levels.ERROR)
		return false
	end

	refresh_desktop()
	vim.api.nvim_exec_autocmds("User", { pattern = "FoxDesktopEnter", modeline = false, data = { slot = target_slot } })
	notify(string.format("Active Environment: #%d (%s)", target_slot, target_env.name or target_env.cwd_name))
	if callback then
		callback()
	end
	return true
end

--- Closes and unloads an environment, terminating its scoped LSPs, terminals, and buffers.
--- @param slot integer Target slot 1..9.
--- @param callback function|nil
function M.close_environment(slot, callback)
	slot = slot or M.get_active_slot()
	local env = _G._fox_environments[slot]
	if not env then
		notify("Environment slot #" .. slot .. " is not active", vim.log.levels.WARN)
		if callback then
			callback()
		end
		return
	end
	local query = package.loaded["fox.query"]
	if query and not query.can_replace(env.cwd, env.desktop) then
		return
	end

	local confirm_msg = string.format(
		"Close Environment #%d ('%s')?\nThis stops its scoped LSPs, terminals and unloads its buffers.",
		slot,
		env.name
	)
	if vim.fn.confirm(confirm_msg, "&Yes\n&No", 2) ~= 1 then
		if callback then
			callback()
		end
		return
	end

	local active = slot == M.get_active_slot()
	local terminals = env.terminals
	if active then
		desktop_for(env):capture(true)
		snapshot_project(env)
		local next_slot
		for s = 1, M.settings.max_slots do
			if s ~= slot and _G._fox_environments[s] then
				next_slot = s
				break
			end
		end
		if next_slot then
			if not M.switch_environment(next_slot) then
				return
			end
		else
			vim.cmd("noautocmd tabnew")
		end
	end

	if query and not query.close_root(env.cwd, env.desktop) then
		return
	end
	M.stop_environment_lsps(env)
	if env.desktop then
		env.desktop:destroy()
	end
	for _, pool in ipairs({ env.terminals, terminals }) do
		for _, term in pairs(pool) do
			if term.buf and vim.api.nvim_buf_is_valid(term.buf) then
				vim.api.nvim_buf_delete(term.buf, { force = true })
			end
		end
	end
	for _, buf in ipairs(vim.api.nvim_list_bufs()) do
		if vim.b[buf].fox_env_slot == slot then
			if #vim.fn.win_findbuf(buf) == 0 then
				pcall(vim.api.nvim_buf_delete, buf, { force = true })
			else
				vim.b[buf].fox_env_slot = nil
			end
		end
	end

	_G._fox_environments[slot] = nil
	if active and M.get_active_slot() == slot then
		_G._fox_active_env_slot, _G._fox_terminals, _G._fox_selected_terminal = 1, {}, 1
	end
	sync_internal_state()
	refresh_desktop()
	notify(string.format("Environment #%d ('%s') closed.", slot, env.name))
	if callback then
		callback()
	end
end

--- Renames an environment slot.
--- @param slot integer
--- @param new_name string|nil
--- @param callback function|nil
function M.rename_environment(slot, new_name, callback)
	slot = slot or M.get_active_slot()
	local env = _G._fox_environments[slot]
	if not env then
		notify("Environment slot #" .. slot .. " is not active", vim.log.levels.WARN)
		return
	end

	local function apply_rename(name)
		if name and name ~= "" then
			env.name = name
			env.updated_at = os.time()
			sync_internal_state()
			pcall(function()
				local statusline = package.loaded["fox.ui.statusline"]
				if statusline then
					statusline.refresh()
				end
			end)
			notify(string.format("Environment #%d renamed to '%s'", slot, name))
			if callback then
				callback()
			end
		end
	end

	if new_name and new_name ~= "" then
		apply_rename(new_name)
	else
		pcall(vim.ui.input, { prompt = "New Environment Name: ", default = env.name }, apply_rename)
	end
end

-- ============================================================================
-- WORKSPACES INTEGRATION
-- ============================================================================

--- Saves an environment slot as a named Workspace in `workspaces.lua`.
--- @param slot integer|nil Slot number. Defaults to active slot.
--- @param name string|nil Custom workspace name.
function M.save_as_workspace(slot, name)
	slot = slot or M.get_active_slot()
	local env = _G._fox_environments[slot]
	if not env then
		notify("Environment slot #" .. slot .. " is empty", vim.log.levels.WARN)
		return
	end

	local ws_name = (name and name ~= "") and name or (env.name .. " (Env " .. slot .. ")")
	local ok, workspaces = pcall(require, "plugins.fox.tools.workspaces")
	if ok and workspaces.save_workspace then
		workspaces.save_workspace(ws_name, function()
			notify(string.format("Saved Environment #%d as Workspace '%s'", slot, ws_name))
		end)
	else
		notify("Workspaces plugin is not available", vim.log.levels.ERROR)
	end
end

--- Loads a saved Workspace from `workspaces.lua` into an environment slot.
--- @param slot integer Target slot 1..9.
--- @param ws_identifier table|string|nil
function M.load_from_workspace(slot, ws_identifier)
	slot = slot or M.get_active_slot()
	local ok, workspaces = pcall(require, "plugins.fox.tools.workspaces")
	if not ok then
		notify("Workspaces plugin is not available", vim.log.levels.ERROR)
		return
	end

	local function load_ws(target_ws)
		if not target_ws then
			return
		end
		M.create_environment(slot, target_ws.cwd, target_ws.name, false)
		M.switch_environment(slot, function()
			workspaces.load_workspace(target_ws)
		end)
	end

	if ws_identifier then
		load_ws(ws_identifier)
	else
		pcall(workspaces.select_workspace)
	end
end

-- ============================================================================
-- PROJECT SELECTOR INTEGRATION
-- ============================================================================

--- Opens the Recent Projects selector (with option to switch to File Explorer)
--- to choose a project directory for a specific environment slot.
--- @param slot integer Target slot 1..9.
--- @param callback function|nil Callback after environment is created/selected.
function M.select_project_for_slot(slot, callback)
	slot = tonumber(slot) or 1
	local ok_tel, _ = pcall(require, "telescope")
	if not ok_tel then
		pcall(vim.ui.input, {
			prompt = string.format("Set Directory for Environment Slot #%d: ", slot),
			default = vim.fn.getcwd(),
		}, function(input_path)
			if input_path and input_path ~= "" then
				M.create_environment(slot, input_path, nil, true)
				if callback then
					callback()
				end
			end
		end)
		return
	end

	local on_project_selected = function(chosen_path)
		if chosen_path and chosen_path ~= "" then
			M.create_environment(slot, chosen_path, nil, true)
			if callback then
				callback()
			end
		end
	end

	local open_picker = _G.OpenRecentProjects
	if not open_picker then
		pcall(function()
			local ok, tel = pcall(require, "telescope")
			if ok then
				tel.load_extension("projects")
				open_picker = _G.OpenRecentProjects
			end
		end)
	end

	if open_picker then
		open_picker({
			slot = slot,
			prompt_title = string.format(
				" 🌐 Select Project for Environment Slot #%d | [e] File Explorer | [f] Favorite ",
				slot
			),
			results_title = string.format(
				"Recent Projects -> Slot #%d (Enter: Assign | e: Browse Folders | Esc: Cancel)",
				slot
			),
			on_select = on_project_selected,
		})
	else
		local ok_fe, fe = pcall(require, "plugins.fox.tools.file_explorer")
		if ok_fe and fe.open_folder_picker then
			fe.open_folder_picker({
				prompt_title = string.format(" 📁 Select Project Folder for Environment Slot #%d ", slot),
				on_select = on_project_selected,
			})
		else
			pcall(vim.ui.input, {
				prompt = string.format("Set Directory for Environment Slot #%d: ", slot),
				default = vim.fn.getcwd(),
			}, function(input_path)
				if input_path and input_path ~= "" then
					on_project_selected(input_path)
				end
			end)
		end
	end
end

-- ============================================================================
-- INTERACTIVE CRUD MENU (Telescope)
-- ============================================================================

--- Generates formatted rows for the CRUD Telescope picker.
--- @param current_cwd string
--- @return table[]
local function get_picker_entries(current_cwd)
	ensure_current_slot_initialized()
	local active_slot = M.get_active_slot()
	local entries = {}

	-- Batch fetch active LSP clients once to avoid repeated iteration inside loop
	local get_clients = vim.lsp.get_clients or vim.lsp.get_active_clients
	local all_clients = (get_clients and get_clients()) or {}

	for slot = 1, M.settings.max_slots do
		local env = _G._fox_environments[slot]
		local entry = { slot = slot, env = env }
		if env then
			local is_active = (slot == active_slot)
			local buf_cnt = #(env.buffers or {})
			local norm_cwd = _normalized_cwds[slot] or (env.cwd and path.normalize(env.cwd))
			local lsps = {}
			local seen = {}
			if norm_cwd then
				for _, client in ipairs(all_clients) do
					local root = client.config and client.config.root_dir or client.root_dir
					if root then
						local norm_root = path.normalize(root)
						if norm_root == norm_cwd or path.relative_to(norm_root, norm_cwd) ~= nil then
							if not seen[client.name] then
								seen[client.name] = true
								table.insert(lsps, client.name)
							end
						end
					end
				end
			end
			local lsp_str = #lsps > 0 and table.concat(lsps, ", ") or "none"
			local is_curr_cwd = norm_cwd and (norm_cwd == path.normalize(current_cwd or ""))

			entry.is_active = is_active
			entry.display = string.format(
				"[%d] %s %-16s  %s %-18s  •  %d buffer%s, LSP: %s  (%s)",
				slot,
				is_active and "● [ACTIVE]" or "○ [IDLE]  ",
				env.name,
				is_curr_cwd and "📍" or "📁",
				env.cwd_name or vim.fn.fnamemodify(env.cwd, ":t"),
				buf_cnt,
				buf_cnt == 1 and "" or "s",
				lsp_str,
				format_relative_time(env.updated_at)
			)
			entry.ordinal = string.format("%d %s %s", slot, env.name, env.cwd)
		else
			entry.is_active = false
			entry.display = string.format("[%d] ➕ -- Empty Slot %d -- (Enter or 'a' to configure)", slot, slot)
			entry.ordinal = string.format("%d empty", slot)
		end
		table.insert(entries, entry)
	end
	return entries
end

--- Formats markdown preview for the selected environment slot.
--- @param entry table
--- @return string[]
local function format_preview(entry)
	local slot = entry.slot
	local env = entry.env
	if not env then
		return {
			string.format("# ➕ Environment Slot #%d (Empty)", slot),
			"",
			"This slot is currently empty.",
			"",
			"### ⌨️ Available Actions:",
			"- **<CR>** / **Enter**: Configure & assign a project to this slot",
			"- **a**: Add / Set project directory (select from Recent Projects or File Explorer)",
			"- **1..9**: Quick switch to slot number",
		}
	end

	local lsps = M.get_environment_lsps(env)
	local lsp_str = #lsps > 0 and table.concat(lsps, ", ") or "(no active LSP attached)"
	local term_cnt = 0
	for _, _ in pairs(env.terminals or {}) do
		term_cnt = term_cnt + 1
	end

	local lines = {
		string.format("# 󰒋 Environment Slot #%d: %s", slot, env.name),
		"",
		"| Property | Value |",
		"|---|---|",
		string.format("| **Status** | %s |", entry.is_active and "🟢 **ACTIVE**" or "⚪ IDLE"),
		string.format("| **Project Root** | `%s` |", env.cwd),
		string.format("| **Folder Name** | `%s` |", env.cwd_name or ""),
		string.format("| **Active LSPs** | `%s` |", lsp_str),
		string.format("| **Terminals** | %d running |", term_cnt),
		string.format("| **Last Updated** | %s |", os.date("%Y-%m-%d %H:%M:%S", env.updated_at or os.time())),
		"",
		"### 📄 Open Buffers (" .. #(env.buffers or {}) .. "):",
		"----------------------------------------",
	}

	for i, bname in ipairs(env.buffers or {}) do
		table.insert(lines, string.format("  %d. `%s`", i, bname))
	end
	if #(env.buffers or {}) == 0 then
		table.insert(lines, "  *(no files)*")
	end

	table.insert(lines, "")
	table.insert(lines, "### ⌨️ Available Actions:")
	table.insert(lines, "- **<CR>** / **Enter**: Switch to this slot")
	table.insert(lines, "- **a**: Set / Reassign project directory (Recent Projects / Explorer)")
	table.insert(lines, "- **r** / **<F2>**: Rename this environment")
	table.insert(lines, "- **d** / **<Del>**: Close & delete this environment")
	table.insert(lines, "- **w**: Export slot as a Workspace")
	table.insert(lines, "- **1..9**: Quick switch to slot number")

	return lines
end

--- Opens the interactive Environments CRUD menu.
function M.open_menu()
	if not pcall(require, "telescope") then
		notify("Telescope is required for the Environments menu", vim.log.levels.ERROR)
		return
	end

	local pickers = require("telescope.pickers")
	local finders = require("telescope.finders")
	local conf = require("telescope.config").values
	local actions = require("telescope.actions")
	local action_state = require("telescope.actions.state")
	local previewers = require("telescope.previewers")
	local themes = require("telescope.themes")

	local current_cwd = vim.fn.getcwd()

	local function open_picker()
		pickers
			.new(
				themes.get_dropdown({
					prompt_title = " 🦊 Environments [Slots 1..9] (a: New | d: Close | r: Rename | w: Workspace) ",
					width = 0.85,
					results_title = "Environment Slots",
				}),
				{
					finder = finders.new_table({
						results = get_picker_entries(current_cwd),
						entry_maker = function(entry)
							return {
								value = entry,
								display = entry.display,
								ordinal = entry.ordinal,
							}
						end,
					}),
					sorter = conf.generic_sorter({}),
					previewer = previewers.new_buffer_previewer({
						title = "Environment Details",
						define_preview = function(self, entry)
							vim.api.nvim_buf_set_lines(self.state.bufnr, 0, -1, false, format_preview(entry.value))
							vim.api.nvim_set_option_value("filetype", "markdown", { buf = self.state.bufnr })
							if self.state.winid and vim.api.nvim_win_is_valid(self.state.winid) then
								vim.wo[self.state.winid].conceallevel = 3
								vim.wo[self.state.winid].concealcursor = "nvic"
								local ok, rm_ui = pcall(require, "render-markdown.core.ui")
								if ok and rm_ui and type(rm_ui.update) == "function" then
									rm_ui.update(self.state.bufnr, self.state.winid, "UserCommand", true)
								end
							end
						end,
					}),
					attach_mappings = function(prompt_bufnr, map)
						--- Reopens the picker after an action that changed the list.
						local function reopen()
							vim.schedule(M.open_menu)
						end

						--- Binds one action to several key/mode pairs.
						--- @param bindings table[] `{ mode, key }` pairs.
						--- @param fn function
						local function map_all(bindings, fn)
							for _, binding in ipairs(bindings) do
								map(binding[1], binding[2], fn)
							end
						end

						--- Current selection, or nil.
						local function selected()
							local sel = action_state.get_selected_entry()
							return sel and sel.value or nil
						end

						-- <Esc> in insert mode only leaves insert mode, so normal mode shortcuts work
						map("i", "<Esc>", function()
							pcall(vim.cmd, "stopinsert")
						end)
						map("n", "<Esc>", actions.close)
						map("n", "q", actions.close)

						-- Switch or configure on <CR>
						actions.select_default:replace(function()
							local val = selected()
							actions.close(prompt_bufnr)
							if not val then
								return
							end
							if val.env then
								M.switch_environment(val.slot)
							else
								vim.schedule(function()
									M.select_project_for_slot(val.slot, function() end)
								end)
							end
						end)

						-- 'a' / 'A' / '<C-a>': Add / Configure slot
						map_all({ { "i", "<C-a>" }, { "n", "a" }, { "n", "A" } }, function()
							local val = selected()
							local target_slot = val and val.slot or nil
							if not target_slot then
								for s = 1, M.settings.max_slots do
									if _G._fox_environments[s] == nil then
										target_slot = s
										break
									end
								end
							end
							target_slot = target_slot or 1
							actions.close(prompt_bufnr)
							vim.schedule(function()
								M.select_project_for_slot(target_slot, function() end)
							end)
						end)

						-- 'd' / 'D' / '<C-d>' / '<Del>': Close environment
						map_all({ { "i", "<C-d>" }, { "n", "d" }, { "n", "D" }, { "i", "<Del>" } }, function()
							local val = selected()
							if val and val.env then
								actions.close(prompt_bufnr)
								vim.schedule(function()
									M.close_environment(val.slot, reopen)
								end)
							end
						end)

						-- 'r' / 'R' / '<C-r>' / '<F2>': Rename environment
						map_all({ { "i", "<C-r>" }, { "n", "r" }, { "n", "R" }, { "n", "<F2>" } }, function()
							local val = selected()
							if val and val.env then
								actions.close(prompt_bufnr)
								vim.schedule(function()
									M.rename_environment(val.slot, nil, reopen)
								end)
							end
						end)

						-- 'w' / 'W' / '<C-w>': Export slot as a Workspace
						map_all({ { "i", "<C-w>" }, { "n", "w" }, { "n", "W" } }, function()
							local val = selected()
							if val and val.env then
								actions.close(prompt_bufnr)
								vim.schedule(function()
									M.save_as_workspace(val.slot)
								end)
							end
						end)

						-- 1..9 numeric keys to switch directly
						for slot = 1, M.settings.max_slots do
							map("n", tostring(slot), function()
								actions.close(prompt_bufnr)
								vim.schedule(function()
									M.switch_environment(slot)
								end)
							end)
						end

						return true
					end,
				}
			)
			:find()
	end

	open_picker()
end

-- ============================================================================
-- SETUP & KEYMAPS
-- ============================================================================

--- Registers all User Commands and global Keymaps.
function M.setup()
	if M._did_setup then
		return
	end
	M._did_setup = true
	sync_internal_state()

	local commands = {
		EnvironmentMenu = { fn = M.open_menu, opts = { desc = "Open Environments Manager CRUD menu" } },
		Environments = { fn = M.open_menu, opts = { desc = "Open Environments Manager CRUD menu" } },
		EnvironmentSwitch = {
			fn = function(opts)
				local slot = tonumber(opts.args)
				if slot then
					M.switch_environment(slot)
				else
					M.open_menu()
				end
			end,
			opts = { nargs = "?", desc = "Switch to environment slot 1..9" },
		},
		EnvironmentNew = {
			fn = function(opts)
				local args = vim.split(opts.args or "", "%s+", { trimempty = true })
				local slot = tonumber(args[1])
				local dir = args[2]
				local name = args[3]
				if not slot then
					for s = 1, M.settings.max_slots do
						if _G._fox_environments[s] == nil then
							slot = s
							break
						end
					end
				end
				slot = slot or 1
				if dir and dir ~= "" then
					M.create_environment(slot, dir, name, true)
				else
					M.select_project_for_slot(slot)
				end
			end,
			opts = { nargs = "*", desc = "Create new environment in a slot [slot] [dir] [name]" },
		},
		EnvironmentClose = {
			fn = function(opts)
				local slot = tonumber(opts.args) or M.get_active_slot()
				M.close_environment(slot)
			end,
			opts = { nargs = "?", desc = "Close environment slot and stop scoped LSPs/terminals" },
		},
		EnvironmentRename = {
			fn = function(opts)
				local args = vim.split(opts.args, "%s+", { trimempty = true })
				local slot = tonumber(args[1])
				local name = args[2]
				if not slot then
					slot = M.get_active_slot()
					name = args[1]
				end
				M.rename_environment(slot, name)
			end,
			opts = { nargs = "*", desc = "Rename environment slot [slot] [name]" },
		},
		EnvironmentSaveAsWorkspace = {
			fn = function(opts)
				local args = vim.split(opts.args, "%s+", { trimempty = true })
				local slot = tonumber(args[1]) or M.get_active_slot()
				local name = args[2]
				M.save_as_workspace(slot, name)
			end,
			opts = { nargs = "*", desc = "Save environment slot as a Workspace" },
		},
		EnvironmentLoadWorkspace = {
			fn = function(opts)
				local args = vim.split(opts.args, "%s+", { trimempty = true })
				local slot = tonumber(args[1]) or M.get_active_slot()
				local ws_name = args[2]
				M.load_from_workspace(slot, ws_name)
			end,
			opts = { nargs = "*", desc = "Load Workspace into an environment slot" },
		},
		EnvironmentList = {
			fn = function()
				local lines = { "🌐 FOX Environments:" }
				local active_slot = M.get_active_slot()
				for s = 1, M.settings.max_slots do
					local env = _G._fox_environments[s]
					if env then
						local mark = (s == active_slot) and "● [ACTIVE]" or "○"
						local lsps = M.get_environment_lsps(env)
						local lsp_str = #lsps > 0 and (" (LSPs: " .. table.concat(lsps, ", ") .. ")") or ""
						table.insert(lines, string.format("  [%d] %s %s -> %s%s", s, mark, env.name, env.cwd, lsp_str))
					else
						table.insert(lines, string.format("  [%d] -- Empty --", s))
					end
				end
				notify(table.concat(lines, "\n"))
			end,
			opts = { desc = "List status of all environment slots" },
		},
	}

	for name, spec in pairs(commands) do
		if vim.fn.exists(":" .. name) == 0 then
			vim.api.nvim_create_user_command(name, spec.fn, spec.opts)
		end
	end

	local function from_any_mode(fn)
		return function()
			local mode = vim.fn.mode()
			if mode == "i" or mode == "ic" or mode == "ix" or mode == "t" then
				pcall(vim.cmd, "stopinsert")
			end
			fn()
		end
	end

	-- Keymaps for switching slots: <C-S-1>..<C-S-9>, terminal symbols <C-!>..<C-(>, <C-S-!>..<C-S-(>, CSI-u, and modifyOtherKeys
	for slot = 1, M.settings.max_slots do
		local slot_keys = {
			M.settings.keys.slot_prefix .. slot .. ">",
		}

		local sym = M.settings.keys.symbols[slot]
		if sym then
			table.insert(slot_keys, "<C-" .. sym .. ">")
			table.insert(slot_keys, "<C-S-" .. sym .. ">")
		end

		-- CSI-u terminal sequence alias (e.g. \x1b[49;6u for Ctrl+Shift+1)
		table.insert(slot_keys, string.format("\x1b[%d;6u", 48 + slot))
		-- xterm modifyOtherKeys alias (e.g. \x1b[27;6;49~ for Ctrl+Shift+1)
		table.insert(slot_keys, string.format("\x1b[27;6;%d~", 48 + slot))

		for _, k in ipairs(slot_keys) do
			vim.keymap.set({ "n", "i", "v", "t" }, k, function()
				M.switch_environment(slot)
			end, {
				noremap = true,
				silent = true,
				desc = "Switch to Environment #" .. slot,
			})
		end
	end

	-- Keymap for opening menu
	for _, key in ipairs(M.settings.keys.menu) do
		vim.keymap.set({ "n", "i", "v", "t" }, key, from_any_mode(M.open_menu), {
			noremap = true,
			silent = true,
			desc = "Open Environments Manager",
		})
	end

	-- Autocmd to auto-tag buffers with active slot when opened
	local auto_tag_group = vim.api.nvim_create_augroup("FoxEnvironmentsBufferTagger", { clear = true })
	vim.api.nvim_create_autocmd({ "BufReadPost", "BufNewFile" }, {
		group = auto_tag_group,
		callback = function(args)
			if vim.api.nvim_buf_is_valid(args.buf) and not is_transient_buffer(args.buf) then
				if vim.b[args.buf].fox_env_slot == nil then
					local cur_slot = M.get_active_slot()
					local cur_norm_cwd = _normalized_cwds[cur_slot]
					local buf_path = vim.api.nvim_buf_get_name(args.buf)
					if buf_path ~= "" and cur_norm_cwd then
						local norm_name = path.normalize(buf_path)
						if norm_name == cur_norm_cwd or path.relative_to(norm_name, cur_norm_cwd) ~= nil then
							vim.b[args.buf].fox_env_slot = cur_slot
						end
					else
						vim.b[args.buf].fox_env_slot = cur_slot
					end
				end
			end
		end,
	})

	local desktop_group = vim.api.nvim_create_augroup("FoxDesktopEnvironment", { clear = true })
	vim.api.nvim_create_autocmd("TabNew", {
		group = desktop_group,
		callback = function()
			local desktop = DesktopEnvironment.current()
			if desktop then
				desktop.tabs[vim.api.nvim_get_current_tabpage()] = true
			end
		end,
	})
	vim.api.nvim_create_autocmd("TabLeave", {
		group = desktop_group,
		callback = function()
			local desktop = DesktopEnvironment.current()
			if desktop then
				desktop:capture(true)
			end
		end,
	})
	vim.api.nvim_create_autocmd("TabEnter", {
		group = desktop_group,
		callback = function()
			if vim.g._fox_environment_switching then
				return
			end
			local tab = vim.api.nvim_get_current_tabpage()
			local owner = DesktopEnvironment.owner(tab)
			if owner and not DesktopEnvironment.is_active(owner) then
				for slot, env in pairs(_G._fox_environments) do
					if env.desktop == owner then
						owner.tab, owner.focus = tab, vim.api.nvim_get_current_win()
						M.switch_environment(slot)
						break
					end
				end
			end
		end,
	})
	local capture_queued = false
	vim.api.nvim_create_autocmd({ "WinNew", "WinClosed", "WinResized", "WinEnter", "BufWinEnter", "TabClosed" }, {
		group = desktop_group,
		callback = function()
			if capture_queued or not DesktopEnvironment.current() then
				return
			end
			capture_queued = true
			vim.schedule(function()
				capture_queued = false
				local desktop = DesktopEnvironment.current()
				if desktop then
					desktop:capture(true)
				end
			end)
		end,
	})

	vim.api.nvim_create_autocmd("DirChanged", {
		group = vim.api.nvim_create_augroup("FoxEnvironmentsDirectory", { clear = true }),
		callback = function()
			local owner = DesktopEnvironment.owner(vim.api.nvim_get_current_tabpage())
			if not vim.g._fox_environment_switching and (not owner or DesktopEnvironment.is_active(owner)) then
				M.update_current_directory()
			end
		end,
	})
	M.get_desktop()
end

-- Export global reference for legacy/cross-module access
_G.Environments = M
package.loaded["plugins.fox.tools.environments"] = M

-- ============================================================================
-- LAZY.NVIM SPEC
-- ============================================================================

return setmetatable({
	name = "fox_environments",
	dir = require("fox.core.lazyspec").for_module(),
	event = "VeryLazy",
	cmd = {
		"EnvironmentMenu",
		"Environments",
		"EnvironmentSwitch",
		"EnvironmentNew",
		"EnvironmentClose",
		"EnvironmentRename",
		"EnvironmentList",
		"EnvironmentSaveAsWorkspace",
		"EnvironmentLoadWorkspace",
	},
	keys = {
		{ "<C-S-e>", mode = { "n", "i", "v", "t" }, desc = "Open Environments Manager" },
		{ "<leader>ee", mode = { "n" }, desc = "Open Environments Manager" },
		{ "<C-S-1>", mode = { "n", "i", "v", "t" }, desc = "Switch to Environment #1" },
		{ "<C-S-2>", mode = { "n", "i", "v", "t" }, desc = "Switch to Environment #2" },
		{ "<C-S-3>", mode = { "n", "i", "v", "t" }, desc = "Switch to Environment #3" },
		{ "<C-S-4>", mode = { "n", "i", "v", "t" }, desc = "Switch to Environment #4" },
		{ "<C-S-5>", mode = { "n", "i", "v", "t" }, desc = "Switch to Environment #5" },
		{ "<C-S-6>", mode = { "n", "i", "v", "t" }, desc = "Switch to Environment #6" },
		{ "<C-S-7>", mode = { "n", "i", "v", "t" }, desc = "Switch to Environment #7" },
		{ "<C-S-8>", mode = { "n", "i", "v", "t" }, desc = "Switch to Environment #8" },
		{ "<C-S-9>", mode = { "n", "i", "v", "t" }, desc = "Switch to Environment #9" },
		{ "<C-!>", mode = { "n", "i", "v", "t" }, desc = "Switch to Environment #1" },
		{ "<C-@>", mode = { "n", "i", "v", "t" }, desc = "Switch to Environment #2" },
		{ "<C-#>", mode = { "n", "i", "v", "t" }, desc = "Switch to Environment #3" },
		{ "<C-$>", mode = { "n", "i", "v", "t" }, desc = "Switch to Environment #4" },
		{ "<C-%>", mode = { "n", "i", "v", "t" }, desc = "Switch to Environment #5" },
		{ "<C-^>", mode = { "n", "i", "v", "t" }, desc = "Switch to Environment #6" },
		{ "<C-&>", mode = { "n", "i", "v", "t" }, desc = "Switch to Environment #7" },
		{ "<C-*>", mode = { "n", "i", "v", "t" }, desc = "Switch to Environment #8" },
		{ "<C-(>", mode = { "n", "i", "v", "t" }, desc = "Switch to Environment #9" },
	},
	dependencies = {
		"nvim-lua/plenary.nvim",
		"nvim-telescope/telescope.nvim",
	},
	config = M.setup,
}, { __index = M })
