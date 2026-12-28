-- A workspace test tree. Language modules provide discovery and run adapters.
local M = { states = {} }
local state
local highlights = vim.api.nvim_create_namespace("fox_test_explorer")

local function find_projects(root, previous)
	local old, projects = {}, {}
	for _, project in ipairs(previous or {}) do
		old[project.path] = project
	end
	for _, lang in pairs(require("fox.langs").langs) do
		if lang.test_adapter then
			local adapter = require(lang.test_adapter)
			for _, project in ipairs(adapter.projects(root)) do
				projects[#projects + 1] = old[project.path] or project
			end
		end
	end
	return projects
end

local function selected()
	return state.rows[vim.api.nvim_win_get_cursor(state.win)[1]]
end

local function render()
	if not state or not state.buf or not vim.api.nvim_buf_is_valid(state.buf) then
		return
	end
	local lines, rows =
		{
			" TEST EXPLORER",
			" r run  R all  F failed  x stop",
			" d refresh current  D refresh all",
			" / search  f filter  o output  q close",
			"",
			" " .. state.status,
			"",
		}, {}
	local counts = { Passed = 0, Failed = 0, NotExecuted = 0 }
	for _, project in ipairs(state.projects) do
		for _, test in ipairs(project.tests or {}) do
			if counts[test.outcome] then
				counts[test.outcome] = counts[test.outcome] + 1
			end
		end
	end
	lines[#lines + 1] =
		string.format(" Passed %d  Failed %d  Skipped %d", counts.Passed, counts.Failed, counts.NotExecuted)
	lines[#lines + 1] = " Filter: " .. state.filter
	local function row(text, item)
		lines[#lines + 1] = text
		rows[#lines] = item
	end
	for _, project in ipairs(state.projects) do
		row((project.collapsed and " + " or " - ") .. project.name, { project = project })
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
					row(
						(project.closed[group] and "   + " or "   - ") .. group,
						{ project = project, group = group, tests = groups[group] }
					)
					if not project.closed[group] then
						for _, test in ipairs(visible) do
							local icon = ({ Passed = "+", Failed = "!", NotExecuted = "-", Running = "*" })[test.outcome] or "?"
							row("     " .. icon .. " " .. test.name:sub(#group + 2), { project = project, test = test })
						end
					end
				end
			end
		end
	end
	state.rows = rows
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
				vim.api.nvim_buf_add_highlight(state.buf, highlights, group, line - 1, 5, 6)
			end
		end
	end
	vim.bo[state.buf].modifiable = false
end

local function stop()
	if state.job then
		state.generation = state.generation + 1
		pcall(state.job.kill, state.job, 15)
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
	if state.job then
		state.status = "Stop the current operation first"
		render()
		return
	end
	local index = 0
	local function next_project()
		index = index + 1
		local project = projects[index]
		if not project then
			state.status = "Discovery complete"
			render()
			return
		end
		state.status = "Discovering " .. project.name
		render()
		execute(project.adapter.discovery_command(project), function(result)
			if result.code ~= 0 then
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
	next_project()
end

local function run(projects, chosen)
	if state.job then
		state.status = "Stop the current operation first"
		render()
		return
	end
	local index = 0
	local function next_project()
		index = index + 1
		local project = projects[index]
		if not project then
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
				state.status = "Run failed: " .. (err or tostring(result.code)) .. " (o: output)"
				render()
				return
			end
			next_project()
		end)
	end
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

function M.open()
	for _, existing in pairs(M.states) do
		if existing.win == vim.api.nvim_get_current_win() then
			vim.api.nvim_win_close(existing.win, true)
			return
		end
	end
	local root = vim.api.nvim_buf_get_name(0) == "" and vim.fn.getcwd() or require("fox.core.project").root()
	state = M.states[root]
	if state and state.win and vim.api.nvim_win_is_valid(state.win) then
		vim.api.nvim_win_close(state.win, true)
		return
	end
	if not state then
		state = { root = root, projects = {}, rows = {}, output = "", status = "Ready", generation = 0, filter = "All" }
		M.states[root] = state
		state.projects = find_projects(root)
	end
	state.buf = vim.api.nvim_create_buf(false, true)
	vim.bo[state.buf].buftype, vim.bo[state.buf].bufhidden, vim.bo[state.buf].swapfile = "nofile", "wipe", false
	vim.bo[state.buf].filetype = "fox_test_explorer"
	state.win = vim.api.nvim_open_win(
		state.buf,
		true,
		{ win = -1, split = "right", width = math.min(52, math.max(30, math.floor(vim.o.columns * 0.28))) }
	)
	vim.wo[state.win].number, vim.wo[state.win].relativenumber, vim.wo[state.win].cursorline = false, false, true
	vim.wo[state.win].wrap, vim.wo[state.win].winfixwidth = false, true
	bind(state.buf, "q", function()
		vim.api.nvim_win_close(state.win, true)
	end)
	bind(state.buf, "<Esc>", function()
		vim.api.nvim_win_close(state.win, true)
	end)
	bind(state.buf, "x", stop)
	bind(state.buf, "o", output)
	bind(state.buf, "D", function()
		if not state.job then
			state.projects = find_projects(state.root, state.projects)
		end
		discover(state.projects)
	end)
	bind(state.buf, "d", function()
		local item = selected()
		if item then
			discover({ item.project })
		end
	end)
	bind(state.buf, "R", function()
		run(state.projects)
	end)
	bind(state.buf, "r", function()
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
	end)
	bind(state.buf, "F", function()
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
	end)
	bind(state.buf, "f", function()
		local filters = { "All", "Passed", "Failed", "NotExecuted" }
		state.filter = filters[(vim.fn.index(filters, state.filter) + 1) % #filters + 1]
		render()
	end)
	bind(state.buf, "<CR>", function()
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
	end)
	render()
	if #state.projects == 0 then
		state.status = "No supported test projects found"
		render()
	elseif not state.discovered then
		state.discovered = true
		discover(state.projects)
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
