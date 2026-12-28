-- xUnit via the VSTest dotnet test runner.
local M = {}

local function read(path)
	local f = io.open(path, "rb")
	if not f then
		return nil
	end
	local s = f:read("*a")
	f:close()
	return s
end

local function walk(dir, out, extension)
	local ok, entries = pcall(vim.fs.dir, dir)
	if not ok or not entries then
		return
	end
	for name, kind in entries do
		local path = vim.fs.joinpath(dir, name)
		if kind == "directory" and name ~= "bin" and name ~= "obj" and name ~= ".git" and name ~= "node_modules" then
			walk(path, out, extension)
		elseif kind == "file" and name:sub(-#extension) == extension then
			out[#out + 1] = path
		end
	end
end

function M.projects(root, done)
	local pending, projects, cancelled = { root }, {}, false
	local excluded = { bin = true, obj = true, [".git"] = true, [".vs"] = true, node_modules = true }
	local function next_directory()
		if cancelled then
			return
		end
		local dir = table.remove(pending)
		if not dir then
			table.sort(projects, function(a, b)
				return a.path < b.path
			end)
			done(projects)
			return
		end
		vim.uv.fs_scandir(dir, function(_, entries)
			vim.schedule(function()
				if cancelled then
					return
				end
				if not entries then
					next_directory()
					return
				end
				local function process_batch()
					if cancelled then
						return
					end
					for _ = 1, 128 do
						local name, kind = vim.uv.fs_scandir_next(entries)
						if not name then
							next_directory()
							return
						end
						local path = vim.fs.joinpath(dir, name)
						if kind == "directory" and not excluded[name] then
							pending[#pending + 1] = path
						elseif kind == "file" and name:lower():match("%.csproj$") then
							local source = read(path) or ""
							if source:lower():match("include%s*=%s*[\"']xunit[\"']") then
								projects[#projects + 1] = { path = path, name = vim.fn.fnamemodify(path, ":t:r"), adapter = M }
							end
						end
					end
					vim.schedule(process_batch)
				end
				process_batch()
			end)
		end)
	end
	next_directory()
	return function()
		cancelled = true
	end
end

function M.discovery_command(project)
	return { "dotnet", "test", project.path, "--list-tests" }
end

function M.parse_discovery(output)
	local names, seen, listing = {}, {}, false
	local found = false
	for line in (output .. "\n"):gmatch("([^\n]*)\n") do
		line = line:gsub("\r$", "")
		if line:find("The following Tests are available:", 1, true) then
			listing = true
			found = true
		elseif listing then
			local name = line:match("^    (.+)$")
			if name then
				name = vim.trim(name)
				if not seen[name] then
					names[#names + 1], seen[name] = name, true
				end
			elseif line:match("%S") then
				listing = false
			end
		end
	end
	return names, found
end

function M.source(project, test)
	local method = (test.name:match("^([^%(]+)") or test.name):match("([^.]+)$")
	if not method then
		return nil
	end
	local files, matches = {}, {}
	walk(vim.fs.dirname(project.path), files, ".cs")
	local escaped = vim.pesc(method)
	for _, file in ipairs(files) do
		local content = read(file) or ""
		local line = 0
		for text in (content .. "\n"):gmatch("([^\n]*)\n") do
			line = line + 1
			if text:match("%f[%a]public%f[%A].*%f[%w_]" .. escaped .. "%s*%(") then
				matches[#matches + 1] = { path = file, line = line }
			end
		end
	end
	if #matches == 1 then
		return matches[1]
	end
end

local function unescape(s)
	return (
		s:gsub("&#x([%x]+);", function(n)
			return vim.fn.nr2char(tonumber(n, 16))
		end)
			:gsub("&#(%d+);", function(n)
				return vim.fn.nr2char(tonumber(n))
			end)
			:gsub("&lt;", "<")
			:gsub("&gt;", ">")
			:gsub("&quot;", '"')
			:gsub("&apos;", "'")
			:gsub("&amp;", "&")
	)
end

local function attribute(tag, name)
	local value = tag:match(name .. '%s*=%s*"([^"]*)"') or tag:match(name .. "%s*=%s*'([^']*)'")
	return value and unescape(value)
end

function M.parse_results(xml)
	local result, pos = {}, 1
	while true do
		local start = xml:find("<UnitTestResult%s", pos)
		if not start then
			break
		end
		local i, quote = start, nil
		while i <= #xml do
			local c = xml:sub(i, i)
			if quote then
				if c == quote then
					quote = nil
				end
			elseif c == '"' or c == "'" then
				quote = c
			elseif c == ">" then
				break
			end
			i = i + 1
		end
		if i > #xml then
			return nil, "Invalid TRX result"
		end
		local tag, body = xml:sub(start, i), ""
		pos = i + 1
		if not tag:match("/%s*>$") then
			local a, b = xml:find("</UnitTestResult%s*>", pos)
			if not a then
				return nil, "Incomplete TRX result"
			end
			body, pos = xml:sub(pos, a - 1), b + 1
		end
		local name, outcome = attribute(tag, "testName"), attribute(tag, "outcome")
		if name and outcome then
			result[name] = {
				outcome = outcome,
				duration = attribute(tag, "duration"),
				message = unescape(body:match("<Message>(.-)</Message>") or ""),
				stack = unescape(body:match("<StackTrace>(.-)</StackTrace>") or ""),
			}
		end
	end
	return result
end

function M.run_command(project, names, results_dir)
	local cmd = { "dotnet", "test", project.path, "--logger", "trx", "--results-directory", results_dir }
	if names then
		local filters = {}
		local seen = {}
		for _, name in ipairs(names) do
			name = name:match("^([^%(]+)") or name
			-- VSTest filter expressions reserve these characters even without a shell.
			local value = name:gsub("[%%!%(%)&|=~]", function(c)
				return string.format("%%%02X", c:byte())
			end)
			if not seen[value] then
				filters[#filters + 1] = "FullyQualifiedName=" .. value
				seen[value] = true
			end
		end
		cmd[#cmd + 1], cmd[#cmd + 2] = "--filter", table.concat(filters, "|")
	end
	return cmd
end

function M.results(dir)
	local files, result = {}, {}
	if vim.fn.isdirectory(dir) == 0 then
		return nil, "No TRX results produced"
	end
	walk(dir, files, ".trx")
	if #files == 0 then
		return nil, "No TRX results produced"
	end
	for _, file in ipairs(files) do
		local parsed, err = M.parse_results(read(file) or "")
		if not parsed then
			return nil, err
		end
		for name, entry in pairs(parsed) do
			result[name] = entry
		end
	end
	return result
end

return M
