local path_utils = require("fox.core.path")

local M = {}

local function read_lines(path, ...)
	local ok, lines = pcall(vim.fn.readfile, path, ...)
	return ok and lines or {}
end

local function is_document(lines)
	for _, line in ipairs(lines) do
		if line:match("^%s*\\documentclass%f[^%a]") then
			return true
		end
	end
end

local function document_path(bufnr, path)
	local lines = vim.api.nvim_buf_get_lines(bufnr, 0, 50, false)
	local directory = vim.fs.dirname(path)
	for _, line in ipairs(lines) do
		local root = line:match("^%s*%%%s*![Tt][Ee][Xx]%s+[Rr][Oo][Oo][Tt]%s*=%s*(.-)%s*$")
		if root then
			local candidate = path_utils.is_absolute(root) and root or vim.fs.joinpath(directory, root)
			candidate = vim.fs.normalize(candidate)
			if vim.fn.filereadable(candidate) == 1 then
				return candidate
			end
			return nil
		end
	end

	if is_document(lines) then
		return path
	end

	-- shortcut: infer a single nearby main file, use a TeX root directive for ambiguous or unusual layouts.
	for _, parent in ipairs(vim.list_extend({ directory }, vim.iter(vim.fs.parents(directory)):totable())) do
		local document
		for candidate in vim.fs.dir(parent) do
			local candidate_path = vim.fs.joinpath(parent, candidate)
			if vim.endswith(candidate, ".tex") and is_document(read_lines(candidate_path, "", 50)) then
				if document then
					return nil
				end
				document = candidate_path
			end
		end
		if document or vim.uv.fs_stat(vim.fs.joinpath(parent, ".git")) then
			return document
		end
	end
end

local function auxiliary_path(bufnr, document)
	local directory = vim.fs.dirname(document)
	local filename = vim.fn.fnamemodify(document, ":t:r") .. ".aux"
	local texlab = vim.lsp.get_clients({ bufnr = bufnr, name = "texlab" })[1]
	local settings = texlab and texlab.settings.texlab or {}
	local aux_directory = (settings.build or {}).auxDirectory or settings.auxDirectory
	if aux_directory and aux_directory ~= "." then
		local root = settings.rootDirectory or texlab.root_dir or directory
		local build_directory = path_utils.is_absolute(aux_directory) and aux_directory
			or vim.fs.joinpath(root, aux_directory)
		local configured = vim.fs.joinpath(build_directory, filename)
		return vim.fn.filereadable(configured) == 1 and configured or nil
	end

	local latest, latest_time
	local function consider(path)
		local stat = vim.uv.fs_stat(path)
		if stat and stat.type == "file" then
			local time = stat.mtime.sec + stat.mtime.nsec / 1e9
			if not latest_time or time > latest_time then
				latest, latest_time = path, time
			end
		end
	end
	consider(vim.fs.joinpath(directory, filename))
	for _, parent in ipairs(vim.list_extend({ directory }, vim.iter(vim.fs.parents(directory)):totable())) do
		consider(vim.fs.joinpath(parent, "dist", filename))
		if vim.uv.fs_stat(vim.fs.joinpath(parent, ".git")) then
			break
		end
	end
	return latest
end

local function find_label(path, key, field, visited, directory)
	if visited[path] then
		return nil
	end
	visited[path] = true
	for _, line in ipairs(read_lines(path)) do
		local label, number, page = line:match("^\\newlabel(%b{})%s*{(%b{})(%b{})")
		if label == "{" .. key .. "}" then
			local value = (field == "page" and page or number):sub(2, -2)
			return value ~= "" and value or nil
		end

		local include = line:match("^\\@input{([^{}]+%.aux)}")
		if include then
			local child = vim.fs.normalize(vim.fs.joinpath(directory, include))
			if vim.startswith(child, directory .. "/") then
				local value = find_label(child, key, field, visited, directory)
				if value then
					return value
				end
			end
		end
	end
end

function M.compiled_value(bufnr, key, field)
	local path = vim.api.nvim_buf_get_name(bufnr)
	if path == "" then
		return nil
	end
	local document = document_path(bufnr, path)
	local aux = document and auxiliary_path(bufnr, document)
	if aux then
		return find_label(aux, key, field, {}, vim.fs.dirname(aux))
	end
end

return M
