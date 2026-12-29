-- A workspace test tree. Language modules provide discovery and run adapters.
local DesktopEnvironment = require("fox.core.desktop_environment")

local explorers = DesktopEnvironment.scoped({})
local M = setmetatable({}, {
	__index = function(_, key)
		if key == "states" then
			return explorers()
		end
	end,
})
local state
local highlights = vim.api.nvim_create_namespace("fox_test_explorer")
local spinner = { "|", "/", "-", "\\" }

local function find_projects(root, previous, done)
	local old, projects, adapters = {}, {}, {}
	for _, project in ipairs(previous or {}) do
		old[project.path] = project
	end
	local cancelled, cancel_current, index = false, nil, 0
	local function next_adapter()
		if cancelled then
			return
		end
		index = index + 1
		local adapter = adapters[index]
		if not adapter then
			done(projects)
			return
		end
		cancel_current = adapter.projects(root, function(found)
			if cancelled then
				return
			end
			for _, project in ipairs(found) do
				projects[#projects + 1] = old[project.path] or project
			end
			next_adapter()
		end)
	end
	vim.schedule(function()
		if cancelled then
			return
		end
		for _, lang in pairs(require("fox.langs").langs) do
			if lang.test_adapter then
				adapters[#adapters + 1] = require(lang.test_adapter)
			end
		end
		next_adapter()
	end)
	return function()
		cancelled = true
		if cancel_current then
			cancel_current()
		end
	end
end

local function stop_spinner(owner)
	if owner.timer then
		owner.timer:stop()
		owner.timer:close()
		owner.timer = nil
	end
end

local function start_spinner(owner)
	if owner.timer then
		return
	end
	owner.frame = 1
	owner.timer = vim.uv.new_timer()
	owner.timer:start(
		120,
		120,
		vim.schedule_wrap(function()
			if not owner.timer then
				return
			end
			owner.frame = owner.frame % #spinner + 1
			if owner.buf and vim.api.nvim_buf_is_valid(owner.buf) and owner.status_line then
				vim.bo[owner.buf].modifiable = true
				vim.api.nvim_buf_set_lines(
					owner.buf,
					owner.status_line - 1,
					owner.status_line,
					false,
					{ " " .. spinner[owner.frame] .. " " .. owner.status }
				)
				vim.bo[owner.buf].modifiable = false
			end
		end)
	)
end

local function selected()
	return state.rows[vim.api.nvim_win_get_cursor(state.win)[1]]
end

local function render()
	if not state or not state.buf or not vim.api.nvim_buf_is_valid(state.buf) then
		return
	end
	local lines, rows, buttons = { " 🧪 TEST EXPLORER" }, {}, {}
	local function toolbar(items)
		local line, actions = " ", {}
		for _, item in ipairs(items) do
			local first = vim.fn.strdisplaywidth(line) + 1
			line = line .. "[" .. item[1] .. "] "
			actions[#actions + 1] = { first = first, last = vim.fn.strdisplaywidth(line) - 1, action = item[2] }
		end
		lines[#lines + 1], buttons[#lines + 1] = line, actions
	end
	toolbar({ { "▶ All", "run_all" }, { "↻ Refresh", "refresh_all" }, { "■ Stop", "stop" } })
	toolbar({ { "▶ Selected", "run_selected" }, { "! Failed", "run_failed" }, { "Filter", "filter" } })
	lines[#lines + 1] = " +----------------------------------+"
	state.status_line = #lines + 1
	lines[#lines + 1] = " " .. (state.timer and spinner[state.frame] or "•") .. " " .. state.status
	local counts = { Passed = 0, Failed = 0, NotExecuted = 0 }
	for _, project in ipairs(state.projects) do
		for _, test in ipairs(project.tests or {}) do
			if counts[test.outcome] then
				counts[test.outcome] = counts[test.outcome] + 1
			end
		end
	end
	lines[#lines + 1] = string.format(
		" ✅ %d  ❌ %d  ⏭ %d    Filter: %s",
		counts.Passed,
		counts.Failed,
		counts.NotExecuted,
		state.filter
	)
	lines[#lines + 1] = " +----------------------------------+"
	local function row(text, item)
		lines[#lines + 1] = text
		rows[#lines] = item
	end
	for _, project in ipairs(state.projects) do
		row((project.collapsed and " [+] 📁 " or " [-] 📁 ") .. project.name, { project = project })
		if not project.collapsed then
			local groups = {}
			for _, test in ipairs(project.tests or {}) do
				local method = test.name:match("^([^%(]+)") or test.name
				local group = method:match("^(.*)%.[^.]+$") or "Tests"
				groups[group] = groups[group] or {}
				groups[group][#groups[group] + 1] = test
			end
			for _, group in ipairs(vim.tbl_keys(groups)) do
				table.sort(groups[group], function(a, b)
					return a.name < b.name
				end)
			end
			local group_names = vim.tbl_keys(groups)
			table.sort(group_names)
			for _, group in ipairs(group_names) do
				local visible = {}
				for _, test in ipairs(groups[group]) do
					if state.filter == "All" or test.outcome == state.filter then
						visible[#visible + 1] = test
					end
				end
				if #visible > 0 then
					project.closed = project.closed or {}
					if project.closed[group] == nil then
						project.closed[group] = true
					end
					row(
						(project.closed[group] and "   [+] 📂 " or "   [-] 📂 ") .. group,
						{ project = project, group = group, tests = groups[group] }
					)
					if not project.closed[group] then
						for _, test in ipairs(visible) do
							local icon = ({ Passed = "✅", Failed = "❌", NotExecuted = "⏭", Running = "*" })[test.outcome]
								or "○"
							local name = test.name
							if group ~= "Tests" and name:sub(1, #group + 1) == group .. "." then
								name = name:sub(#group + 2)
							end
							row("       " .. icon .. " " .. name, { project = project, test = test, icon_length = #icon })
						end
					end
				end
			end
		end
	end
	lines[#lines + 1] = " +----------------------------------+"
	lines[#lines + 1] = " r/R run  d/D refresh  x stop"
	lines[#lines + 1] = " Enter open  / search  f filter"
	lines[#lines + 1] = " o output  q close"
	state.rows, state.buttons = rows, buttons
	vim.bo[state.buf].modifiable = true
	vim.api.nvim_buf_set_lines(state.buf, 0, -1, false, lines)
	vim.api.nvim_buf_clear_namespace(state.buf, highlights, 0, -1)
	vim.api.nvim_buf_add_highlight(state.buf, highlights, "Title", 0, 0, -1)
	for line, item in pairs(rows) do
		if item.test then
			local group = ({
				Passed = "DiagnosticOk",
				Failed = "DiagnosticError",
				NotExecuted = "DiagnosticWarn",
				Running = "DiagnosticInfo",
			})[item.test.outcome]
			if group then
				vim.api.nvim_buf_add_highlight(state.buf, highlights, group, line - 1, 7, 7 + item.icon_length)
			end
		end
	end
	vim.bo[state.buf].modifiable = false
end

local function stop()
	if state.job or state.scan_cancel then
		state.generation = state.generation + 1
		if state.job then
			pcall(state.job.kill, state.job, 15)
		end
		if state.scan_cancel then
			state.scan_cancel()
			state.scan_cancel = nil
		end
		stop_spinner(state)
		if state.results_dir then
			vim.fn.delete(state.results_dir, "rf")
			state.results_dir = nil
		end
		state.job = nil
		state.status = "Stopped"
		for _, project in ipairs(state.projects) do
			for _, test in ipairs(project.tests or {}) do
				if test.outcome == "Running" then
					test.outcome = nil
				end
			end
		end
		render()
	end
end

local function execute(cmd, done)
	local owner = state
	local generation = state.generation
	local ok, job = pcall(vim.system, cmd, { cwd = state.root, text = true, env = { VSLANG = "1033" } }, function(result)
		vim.schedule(function()
			if generation ~= owner.generation then
				return
			end
			local previous = state
			state = owner
			state.job = nil
			state.output = (result.stdout or "") .. (result.stderr or "")
			done(result)
			state = previous
		end)
	end)
	if ok then
		state.job = job
	else
		stop_spinner(state)
		if state.results_dir then
			vim.fn.delete(state.results_dir, "rf")
			state.results_dir = nil
		end
		for _, project in ipairs(state.projects) do
			for _, test in ipairs(project.tests or {}) do
				if test.outcome == "Running" then
					test.outcome = nil
				end
			end
		end
		state.status, state.output = "Could not start test runner", tostring(job)
		render()
	end
end

local function discover(projects)
	if state.job or state.scan_cancel then
		state.status = "Stop the current operation first"
		render()
		return
	end
	local index = 0
	local function next_project()
		index = index + 1
		local project = projects[index]
		if not project then
			stop_spinner(state)
			state.status = "Discovery complete"
			render()
			return
		end
		state.status = "Discovering " .. project.name
		render()
		execute(project.adapter.discovery_command(project), function(result)
			if result.code ~= 0 then
				stop_spinner(state)
				state.status = "Discovery failed: " .. project.name .. " (o: output)"
				render()
				return
			end
			local old, tests = {}, {}
			for _, test in ipairs(project.tests or {}) do
				old[test.name] = test
			end
			local names, recognized = project.adapter.parse_discovery(result.stdout or "")
			if not recognized then
				stop_spinner(state)
				state.status = "Unsupported runner or discovery output (o: output)"
				render()
				return
			end
			for _, name in ipairs(names) do
				tests[#tests + 1] = old[name] or { name = name }
			end
			project.tests = tests
			next_project()
		end)
	end
	start_spinner(state)
	next_project()
end

local function scan()
	if state.job or state.scan_cancel then
		state.status = "Stop the current operation first"
		render()
		return
	end
	local owner, generation = state, state.generation
	state.status = "Finding test projects"
	start_spinner(state)
	render()
	state.scan_cancel = find_projects(state.root, state.projects, function(projects)
		if owner.generation ~= generation then
			return
		end
		local previous = state
		state = owner
		state.scan_cancel = nil
		state.projects = projects
		if #projects == 0 then
			stop_spinner(state)
			state.status = "No supported test projects found"
			render()
		else
			discover(projects)
		end
		state = previous
	end)
end

local function run(projects, chosen)
	if state.job or state.scan_cancel then
		state.status = "Stop the current operation first"
		render()
		return
	end
	local index = 0
	local function next_project()
		index = index + 1
		local project = projects[index]
		if not project then
			stop_spinner(state)
			state.status = "Run complete"
			render()
			return
		end
		local names = chosen and chosen[project]
		if chosen and (not names or #names == 0) then
			next_project()
			return
		end
		local dir = vim.fn.tempname()
		vim.fn.mkdir(dir, "p")
		state.results_dir = dir
		local methods = {}
		for _, name in ipairs(names or {}) do
			methods[name:match("^([^%(]+)") or name] = true
		end
		for _, test in ipairs(project.tests or {}) do
			if not names or methods[test.name:match("^([^%(]+)") or test.name] then
				test.outcome = "Running"
			end
		end
		state.status = "Running " .. project.name .. (names and " (theory: all cases)" or "")
		render()
		execute(project.adapter.run_command(project, names, dir), function(result)
			local results, err = project.adapter.results(dir)
			vim.fn.delete(dir, "rf")
			state.results_dir = nil
			for _, test in ipairs(project.tests or {}) do
				if test.outcome == "Running" then
					local entry = results and results[test.name]
					test.outcome = entry and entry.outcome or nil
					test.details = entry
				end
			end
			if not results or not next(results) then
				stop_spinner(state)
				state.status = "Run failed: " .. (err or tostring(result.code)) .. " (o: output)"
				render()
				return
			end
			next_project()
		end)
	end
	start_spinner(state)
	next_project()
end

local function output()
	local item = selected()
	local details = item and item.test and item.test.details
	local text = details and (details.message .. "\n" .. details.stack) or state.output
	vim.cmd("botright new")
	local buf = vim.api.nvim_get_current_buf()
	vim.bo[buf].buftype, vim.bo[buf].bufhidden, vim.bo[buf].swapfile = "nofile", "wipe", false
	vim.api.nvim_buf_set_lines(buf, 0, -1, false, vim.split(text ~= "" and text or "No output", "\n", { plain = true }))
	vim.bo[buf].modifiable = false
	vim.keymap.set("n", "q", "<cmd>close<cr>", { buffer = buf, silent = true })
end

local function bind(buf, key, fn)
	local owner = state
	vim.keymap.set("n", key, function()
		state = owner
		fn()
	end, { buffer = buf, silent = true, nowait = true })
end

local function workspace_root()
	local path = require("fox.core.path")
	local name = vim.bo.buftype == "" and vim.api.nvim_buf_get_name(0) or ""
	local cwd = path.normalize(vim.fn.getcwd())
	local start = name ~= "" and vim.fs.dirname(name) or cwd
	local home, temp = path.normalize(vim.fn.expand("~")), path.normalize(vim.uv.os_tmpdir())
	local function is_broad(dir)
		return path.equals(dir, home) or path.equals(dir, temp) or path.equals(dir, vim.fs.dirname(dir))
	end
	while start and not is_broad(start) do
		local ok, entries = pcall(vim.fs.dir, start)
		if ok and entries then
			for entry, kind in entries do
				local lower = entry:lower()
				if kind == "file" and (lower:match("%.sln$") or lower:match("%.slnx$")) then
					return path.normalize(start), true
				end
			end
		end
		if name == "" or path.equals(start, cwd) then
			break
		end
		local parent = vim.fs.dirname(start)
		if not parent or path.equals(parent, start) then
			break
		end
		start = parent
	end
	local root = name == "" and cwd or path.normalize(require("fox.core.project").root())
	return root, not is_broad(root)
end

function M.open()
	for _, existing in pairs(explorers()) do
		if existing.win == vim.api.nvim_get_current_win() then
			DesktopEnvironment.close_window(existing.win, true)
			return
		end
	end
	local root, scoped = workspace_root()
	state = explorers()[root]
	if state and state.win and vim.api.nvim_win_is_valid(state.win) then
		DesktopEnvironment.close_window(state.win, true)
		return
	end
	if not state then
		state = { root = root, projects = {}, rows = {}, output = "", status = "Ready", generation = 0, filter = "All" }
		explorers()[root] = state
	end
	state.buf = vim.api.nvim_create_buf(false, true)
	vim.bo[state.buf].buftype, vim.bo[state.buf].bufhidden, vim.bo[state.buf].swapfile = "nofile", "wipe", false
	vim.bo[state.buf].filetype = "fox_test_explorer"
	state.win = DesktopEnvironment.open_window(state.buf, true, {
		win = -1,
		split = "right",
		width = math.min(52, math.max(38, math.floor(vim.o.columns * 0.28)), math.max(1, vim.o.columns - 10)),
	})
	vim.wo[state.win].number, vim.wo[state.win].relativenumber, vim.wo[state.win].cursorline = false, false, true
	vim.wo[state.win].wrap, vim.wo[state.win].winfixwidth = false, true
	vim.wo[state.win].signcolumn, vim.wo[state.win].foldcolumn = "no", "0"
	bind(state.buf, "q", function()
		DesktopEnvironment.close_window(state.win, true)
	end)
	bind(state.buf, "<Esc>", function()
		DesktopEnvironment.close_window(state.win, true)
	end)
	local actions = { stop = stop, output = output }
	actions.refresh_all = function()
		if not scoped then
			state.status = "Open a project or solution before scanning"
			render()
			return
		end
		scan()
	end
	actions.refresh_selected = function()
		local item = selected()
		if item then
			discover({ item.project })
		end
	end
	actions.run_all = function()
		run(state.projects)
	end
	actions.run_selected = function()
		local item = selected()
		if not item then
			return
		end
		local names = {}
		if item.test then
			names = { item.test.name }
		elseif item.tests then
			for _, test in ipairs(item.tests) do
				names[#names + 1] = test.name
			end
		else
			run({ item.project })
			return
		end
		run({ item.project }, { [item.project] = names })
	end
	actions.run_failed = function()
		local chosen = {}
		for _, project in ipairs(state.projects) do
			chosen[project] = {}
			for _, test in ipairs(project.tests or {}) do
				if test.outcome == "Failed" then
					chosen[project][#chosen[project] + 1] = test.name
				end
			end
		end
		run(state.projects, chosen)
	end
	actions.filter = function()
		local filters = { "All", "Passed", "Failed", "NotExecuted" }
		state.filter = filters[(vim.fn.index(filters, state.filter) + 1) % #filters + 1]
		render()
	end
	actions.activate = function()
		local item = selected()
		if not item then
			return
		end
		if item.group then
			item.project.closed[item.group] = not item.project.closed[item.group]
		elseif not item.test then
			item.project.collapsed = not item.project.collapsed
		else
			local location = item.project.adapter.source and item.project.adapter.source(item.project, item.test)
			if location then
				local win = require("fox.core.dock").find_code_win()
				if win then
					vim.api.nvim_set_current_win(win)
					vim.cmd.edit(vim.fn.fnameescape(location.path))
					vim.api.nvim_win_set_cursor(win, { location.line, 0 })
				else
					state.status = "No code window available"
				end
			else
				state.status = "Source location unavailable or ambiguous; press o for results"
			end
		end
		render()
	end
	for key, action in pairs({
		x = "stop",
		o = "output",
		D = "refresh_all",
		d = "refresh_selected",
		R = "run_all",
		r = "run_selected",
		F = "run_failed",
		f = "filter",
		["<CR>"] = "activate",
	}) do
		bind(state.buf, key, actions[action])
	end
	local owner = state
	local function click(mouse)
		if mouse.winid ~= state.win or mouse.line < 1 then
			return
		end
		for _, button in ipairs(state.buttons[mouse.line] or {}) do
			if mouse.wincol >= button.first and mouse.wincol <= button.last then
				actions[button.action]()
				return
			end
		end
		if state.rows[mouse.line] then
			vim.api.nvim_win_set_cursor(state.win, { mouse.line, 0 })
			actions.activate()
		end
	end
	bind(state.buf, "<LeftMouse>", function()
		click(vim.fn.getmousepos())
	end)
	-- Buffer-local mouse maps do not receive the first click from another window.
	local mouse_ns = vim.api.nvim_create_namespace("")
	vim.on_key(function(key)
		if key ~= vim.keycode("<LeftMouse>") or vim.api.nvim_get_current_win() == owner.win then
			return
		end
		local mouse = vim.fn.getmousepos()
		if mouse.winid ~= owner.win then
			return
		end
		local cursor = vim.api.nvim_win_get_cursor(owner.win)
		vim.schedule(function()
			if not vim.api.nvim_win_is_valid(owner.win) then
				return
			end
			state = owner
			if owner.buttons[mouse.line] then
				vim.api.nvim_win_set_cursor(owner.win, cursor)
			end
			click(mouse)
		end)
	end, mouse_ns)
	vim.api.nvim_create_autocmd("BufWipeout", {
		buffer = state.buf,
		once = true,
		callback = function()
			vim.on_key(nil, mouse_ns)
		end,
	})
	render()
	if not state.discovered and scoped then
		state.discovered = true
		scan()
	elseif not scoped then
		state.status = "Open a project or solution before scanning"
		render()
	end
end

function M.setup()
	vim.api.nvim_create_user_command("TestExplorer", M.open, {})
end

return setmetatable({
	name = "fox_test_explorer",
	dir = require("fox.core.lazyspec").for_module(),
	lazy = true,
	cmd = { "TestExplorer" },
	config = M.setup,
}, { __index = M })
