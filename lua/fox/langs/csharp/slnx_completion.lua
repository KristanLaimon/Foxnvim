local M = {}

-- https://github.com/microsoft/vs-solutionpersistence/blob/main/src/Microsoft.VisualStudio.SolutionPersistence/Serializer/Xml/Slnx.xsd
local children = {
	Solution = { "Configurations", "Project", "Folder", "Properties" },
	Folder = { "File", "Project", "Properties" },
	Configurations = { "BuildType", "Platform", "ProjectType" },
	Project = { "BuildDependency", "BuildType", "Platform", "Build", "Deploy", "Properties" },
	ProjectType = { "BuildType", "Platform", "Build", "Deploy" },
	Properties = { "Property" },
}
local attributes = {
	Solution = { "Description", "Version" },
	Folder = { "Name", "Id" },
	Project = { "Path", "Type", "DisplayName", "Id", "DefaultStartup" },
	File = { "Path" },
	Configurations = {},
	ProjectType = { "TypeId", "Name", "Extension", "BasedOn", "IsBuildable", "SupportsPlatform" },
	BuildType = { "Name", "Solution", "Project" },
	Platform = { "Name", "Solution", "Project" },
	Build = { "Solution", "Project" },
	Deploy = { "Solution", "Project" },
	BuildDependency = { "Project" },
	Properties = { "Name", "Scope" },
	Property = { "Name", "Value" },
}
local required = {
	Project = "Path",
	Folder = "Name",
	File = "Path",
	BuildDependency = "Project",
	Properties = "Name",
	Property = "Name",
	BuildType = "Name",
	Platform = "Name",
}

local function relative_path(from, path)
	local from_parts = vim.split(vim.fs.normalize(from), "/", { plain = true })
	local path_parts = vim.split(vim.fs.normalize(path), "/", { plain = true })
	if from_parts[1]:lower() ~= path_parts[1]:lower() then
		return nil
	end
	local function same(a, b)
		return vim.fn.has("win32") == 1 and a:lower() == b:lower() or a == b
	end
	while #from_parts > 0 and #path_parts > 0 and same(from_parts[1], path_parts[1]) do
		table.remove(from_parts, 1)
		table.remove(path_parts, 1)
	end
	return string.rep("../", #from_parts) .. table.concat(path_parts, "/")
end

function M.new()
	return setmetatable({}, { __index = M })
end

function M.get_completions(_, ctx, callback)
	local before = ctx.line:sub(1, ctx.cursor[2])
	local lines = vim.api.nvim_buf_get_lines(ctx.bufnr, 0, ctx.cursor[1] - 1, false)
	lines[#lines + 1] = before
	local text = table.concat(lines, "\n")
	local items = {}
	local function add(label, replacement, start, snippet)
		items[#items + 1] = {
			label = label,
			kind = 10,
			insertTextFormat = snippet and 2 or 1,
			textEdit = {
				range = {
					start = { line = ctx.cursor[1] - 1, character = start },
					["end"] = { line = ctx.cursor[1] - 1, character = #before },
				},
				newText = replacement,
			},
		}
	end
	local function project_paths()
		local solution_dir = vim.fs.dirname(vim.api.nvim_buf_get_name(ctx.bufnr))
		local paths = {}
		for _, path in ipairs(vim.fn.globpath(vim.fn.getcwd(), "**/*.*proj", false, true)) do
			local normalized = vim.fs.normalize(path)
			if not normalized:match("/obj/") and not normalized:match("/bin/") then
				local relative = relative_path(solution_dir, normalized)
				if relative then
					paths[#paths + 1] = relative
				end
			end
		end
		return paths
	end
	local function escape_path(path, quote)
		return path
			:gsub("&", "&amp;")
			:gsub("<", "&lt;")
			:gsub(quote == '"' and '"' or "'", quote == '"' and "&quot;" or "&apos;")
	end
	local tag_start = text:match(".*()<")
	local tag = tag_start and text:sub(tag_start) or ""
	local element = tag:match("^<([%a][%w]*)%s")
	local parent = require("fox.langs.csharp.msbuild_completion").parent_element
	if
		element
		and attributes[element]
		and ((element == "Solution" and text:sub(1, tag_start - 1):match("^%s*$")) or parent(text:sub(1, tag_start - 1)))
	then
		local attr, quote, value = tag:match("([%w]+)%s*=%s*(['\"])([^'\"]*)$")
		if (element == "Project" and attr == "Path") or (element == "BuildDependency" and attr == "Project") then
			for _, path in ipairs(project_paths()) do
				add(path, escape_path(path, quote), #before - #value, false)
			end
		elseif not quote then
			local prefix = before:match("([%w_]*)$") or ""
			if before:sub(#before - #prefix, #before - #prefix):match("%s") then
				for _, name in ipairs(attributes[element]) do
					if not tag:match("%f[%w]" .. name .. "%s*=") then
						add(name, name .. '="$1"$0', #before - #prefix, true)
					end
				end
			end
		end
	else
		local prefix = before:match("<?[%a_][%w_.%-]*$") or (before:match("<$") and "<")
		if prefix then
			local prefix_start = #text - #prefix + 1
			local container = parent(text:sub(1, prefix_start - 1))
			local options = container and children[container]
				or (text:sub(1, prefix_start - 1):match("^%s*$") and { "Solution" } or {})
			if container == "Solution" or container == "Folder" then
				for _, path in ipairs(project_paths()) do
					add(path, '<Project Path="' .. escape_path(path, '"') .. '" />', #before - #prefix, false)
				end
			end
			for _, name in ipairs(options or {}) do
				local attribute = required[name]
				if (name == "BuildType" or name == "Platform") and container ~= "Configurations" then
					attribute = "Project"
				end
				local body = attribute and (" " .. attribute .. '="$1"') or ""
				local insertion = children[name] and ("<" .. name .. body .. ">$0</" .. name .. ">")
					or ("<" .. name .. body .. " />$0")
				add(name, insertion, #before - #prefix, true)
			end
		end
	end
	callback({ items = items, is_incomplete_forward = true, is_incomplete_backward = true })
end

return M
