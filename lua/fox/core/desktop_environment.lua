--- A desktop owns live Neovim tabs. Their windows retain their IDs, buffers,
--- split tree, local options, views, floating anchors and buffer callbacks.
local DesktopEnvironment = {}
DesktopEnvironment.__index = DesktopEnvironment
local restore_windows
local panel_desktop
local Window = {}
Window.__index = Window

function Window.init(win)
	local window = setmetatable({ id = win }, Window)
	window:update()
	return window
end

function Window:update(config)
	if config then
		vim.api.nvim_win_set_config(self.id, config)
	end
	self.buffer = vim.api.nvim_win_get_buf(self.id)
	self.position = vim.api.nvim_win_get_position(self.id)
	self.width = vim.api.nvim_win_get_width(self.id)
	self.height = vim.api.nvim_win_get_height(self.id)
	self.config = vim.api.nvim_win_get_config(self.id)
end

function Window:suspend()
	if (self.config.external or self.config.relative ~= "") and not self.config.hide then
		vim.api.nvim_win_set_config(self.id, { hide = true })
	end
end

function Window:render()
	if
		(self.config.external or self.config.relative ~= "")
		and not self.config.hide
		and vim.api.nvim_win_is_valid(self.id)
	then
		vim.api.nvim_win_set_config(self.id, { hide = false })
	end
end

function Window:destroy(force)
	vim.api.nvim_win_close(self.id, force)
end

function DesktopEnvironment.new()
	return setmetatable(
		{ tabs = {}, windows = {}, stack = {}, panels = {}, state = {}, augroups = {} },
		DesktopEnvironment
	)
end

function DesktopEnvironment.current()
	if panel_desktop then
		return panel_desktop
	end
	local environments = _G._fox_environments
	local env = environments and environments[_G._fox_active_env_slot or 1]
	return env and env.desktop
end

function DesktopEnvironment.is_active(desktop)
	local env = (_G._fox_environments or {})[_G._fox_active_env_slot or 1]
	return desktop == (env and env.desktop)
end

--- Run a background panel callback in the window that owns it.
function DesktopEnvironment.window_call(win, callback)
	local previous = panel_desktop
	panel_desktop = DesktopEnvironment.owner(vim.api.nvim_win_get_tabpage(win))
	local ok, result = pcall(vim.api.nvim_win_call, win, callback)
	panel_desktop = previous
	if not ok then
		error(result, 0)
	end
	return result
end

function DesktopEnvironment.owner(tab)
	for _, env in pairs(_G._fox_environments or {}) do
		if env.desktop and env.desktop.tabs[tab] then
			return env.desktop
		end
	end
end

function DesktopEnvironment.active_tabs()
	local active = DesktopEnvironment.current()
	local tabs = {}
	for _, tab in ipairs(vim.api.nvim_list_tabpages()) do
		local owner = DesktopEnvironment.owner(tab)
		if not owner or owner == active then
			tabs[#tabs + 1] = tab
		end
	end
	return tabs
end

function DesktopEnvironment.active_windows()
	local windows = {}
	for _, tab in ipairs(DesktopEnvironment.active_tabs()) do
		vim.list_extend(windows, vim.api.nvim_tabpage_list_wins(tab))
	end
	return windows
end

function DesktopEnvironment.buffer_is_parked(buf)
	local active = DesktopEnvironment.current()
	if not active then
		return false
	end
	local slot = vim.b[buf].fox_env_slot
	if slot and slot ~= (_G._fox_active_env_slot or 1) then
		return true
	end
	for _, win in ipairs(vim.fn.win_findbuf(buf)) do
		local owner = DesktopEnvironment.owner(vim.api.nvim_win_get_tabpage(win))
		if owner and owner ~= active then
			return true
		end
	end
	return false
end

--- Native windows, including external plugin windows, participate by belonging
--- to a tab. Panel lifecycle hooks are for state Neovim does not own.
function DesktopEnvironment:register(panel)
	assert(
		type(panel.init) == "function" and type(panel.render) == "function" and type(panel.destroy) == "function",
		"desktop panels require init, render and destroy"
	)
	panel:init(self)
	self.panels[#self.panels + 1] = panel
	return panel
end

function DesktopEnvironment.open_window(buf, enter, config)
	local win = vim.api.nvim_open_win(buf, enter, config)
	local desktop = DesktopEnvironment.owner(vim.api.nvim_win_get_tabpage(win)) or DesktopEnvironment.current()
	if desktop then
		desktop.windows[win] = Window.init(win)
	end
	return win
end

function DesktopEnvironment.update_window(win, config)
	local desktop = DesktopEnvironment.owner(vim.api.nvim_win_get_tabpage(win))
	local window = desktop and desktop.windows[win]
	if window then
		window:update(config)
	else
		vim.api.nvim_win_set_config(win, config)
	end
end

function DesktopEnvironment.close_window(win, force)
	local desktop = DesktopEnvironment.owner(vim.api.nvim_win_get_tabpage(win))
	local window = desktop and desktop.windows[win]
	if window then
		window:destroy(force)
		desktop.windows[win] = nil
	else
		vim.api.nvim_win_close(win, force)
	end
end

function DesktopEnvironment.augroup(name)
	local desktop = DesktopEnvironment.current()
	if not desktop then
		return vim.api.nvim_create_augroup(name, { clear = true })
	end
	local group = vim.api.nvim_create_augroup(name .. "_" .. vim.api.nvim_get_current_tabpage(), { clear = true })
	desktop.augroups[group] = true
	return group
end

function DesktopEnvironment:capture(adopt)
	local stack = {}
	local live, tabs = {}, {}
	for _, tab in ipairs(vim.api.nvim_list_tabpages()) do
		if adopt and not DesktopEnvironment.owner(tab) then
			self.tabs[tab] = true
		end
		if self.tabs[tab] then
			tabs[tab] = true
			local windows = {}
			for _, win in ipairs(vim.api.nvim_tabpage_list_wins(tab)) do
				local window = self.windows[win]
				if window then
					window:update()
				else
					window = Window.init(win)
				end
				windows[#windows + 1] = window
				live[win] = window
			end
			stack[#stack + 1] = { id = tab, focus = vim.api.nvim_tabpage_get_win(tab), windows = windows }
		end
	end
	self.stack, self.windows, self.tabs = stack, live, tabs
	-- The active float is not always the tab's remembered split on reentry.
	local tab = vim.api.nvim_get_current_tabpage()
	if self.tabs[tab] then
		self.focus = vim.api.nvim_get_current_win()
		self.tab = tab
	end
	return stack
end

--- Jump between live tabs without firing leave handlers that dismiss pickers.
--- activate runs before any target panel hook, with the target tab selected.
function DesktopEnvironment:MoveTo(target, activate, rollback)
	self:capture(true)
	local mode = vim.api.nvim_get_mode().mode
	self.input_win = (mode == "t" or mode:sub(1, 1) == "i") and self.focus or nil
	local eventignore = vim.o.eventignore
	vim.o.eventignore = "all"
	local new_tab
	local ok, err = pcall(function()
		if self.input_win then
			vim.cmd.stopinsert()
		end
		for _, panel in ipairs(self.panels) do
			if panel.suspend then
				panel:suspend(self)
			end
		end
		for _, entry in ipairs(self.stack) do
			for _, window in ipairs(entry.windows) do
				window:suspend()
			end
		end
		local tab = target.tab
		if not tab or not vim.api.nvim_tabpage_is_valid(tab) then
			for candidate in pairs(target.tabs) do
				if vim.api.nvim_tabpage_is_valid(candidate) then
					tab = candidate
					break
				end
			end
		end
		if tab and vim.api.nvim_tabpage_is_valid(tab) then
			vim.api.nvim_set_current_tabpage(tab)
		else
			vim.cmd.tabnew()
			tab = vim.api.nvim_get_current_tabpage()
			new_tab = tab
			target.tabs[tab] = true
		end
		restore_windows(target)
		activate()
		for _, panel in ipairs(target.panels) do
			panel:render(target)
		end
		target:capture(true)
	end)
	if not ok then
		local recovered, recovery_error = pcall(function()
			if self.tab and vim.api.nvim_tabpage_is_valid(self.tab) then
				vim.api.nvim_set_current_tabpage(self.tab)
				restore_windows(self)
			end
			if new_tab and vim.api.nvim_tabpage_is_valid(new_tab) and new_tab ~= vim.api.nvim_get_current_tabpage() then
				vim.cmd.tabclose({ range = { vim.api.nvim_tabpage_get_number(new_tab) }, bang = true })
				target.tabs[new_tab] = nil
			end
			rollback()
			for _, panel in ipairs(self.panels) do
				panel:render(self)
			end
		end)
		if not recovered then
			err = tostring(err) .. "\nDesktop recovery failed: " .. tostring(recovery_error)
		end
	end
	vim.o.eventignore = eventignore
	local desktop = ok and target or self
	if desktop.input_win == vim.api.nvim_get_current_win() then
		vim.cmd.startinsert()
	end
	return ok, err
end

--- The caller first moves to another desktop so the last tab can be closed.
function DesktopEnvironment:destroy()
	local previous = panel_desktop
	panel_desktop = self
	local ok, err = pcall(function()
		for index = #self.panels, 1, -1 do
			self.panels[index]:destroy(self)
		end
		for group in pairs(self.augroups) do
			pcall(vim.api.nvim_del_augroup_by_id, group)
		end
		local tabs = vim.api.nvim_list_tabpages()
		for index = #tabs, 1, -1 do
			local tab = tabs[index]
			if self.tabs[tab] and vim.api.nvim_tabpage_is_valid(tab) then
				vim.cmd.tabclose({ range = { vim.api.nvim_tabpage_get_number(tab) }, bang = true })
			end
		end
		self.stack, self.tabs, self.windows, self.panels, self.state, self.augroups = {}, {}, {}, {}, {}, {}
	end)
	panel_desktop = previous
	if not ok then
		error(err, 0)
	end
end

--- Module state that follows the current desktop. Before environments are
--- initialized, the first desktop inherits the state of already open panels.
function DesktopEnvironment.scoped(defaults)
	local initial = vim.deepcopy(defaults)
	return function(owner)
		local desktop = owner or DesktopEnvironment.current()
		if not desktop then
			return defaults
		end
		if not desktop.state[initial] then
			desktop.state[initial] = defaults
			defaults = vim.deepcopy(initial)
		end
		return desktop.state[initial]
	end
end

--- A panel can keep its conventional state table while its fields follow the desktop.
function DesktopEnvironment.panel_state(defaults)
	local state = DesktopEnvironment.scoped(defaults)
	return setmetatable({}, {
		__index = function(_, key)
			return state()[key]
		end,
		__newindex = function(_, key, value)
			state()[key] = value
		end,
	})
end

restore_windows = function(desktop)
	for _, entry in ipairs(desktop.stack) do
		for _, window in ipairs(entry.windows) do
			window:render()
		end
	end
	local win = desktop.focus
	if
		win
		and vim.api.nvim_win_is_valid(win)
		and vim.api.nvim_win_get_tabpage(win) == vim.api.nvim_get_current_tabpage()
	then
		vim.api.nvim_set_current_win(win)
	end
end

return DesktopEnvironment
