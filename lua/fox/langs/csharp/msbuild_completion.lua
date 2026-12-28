local M = {}

-- MSBuild Project Tools returns insertion-only edits even after a partial tag.
function M.fix_edits(ctx, items)
	local prefix = ctx.line:sub(1, ctx.cursor[2]):match("<[%w_.:%-]*$")
	if not prefix then
		return items
	end
	for _, item in ipairs(items) do
		local edit = item.textEdit
		local client = item.client_id and vim.lsp.get_client_by_id(item.client_id)
		if
			client
			and client.name == "msbuild_project_tools_server"
			and edit
			and edit.range
			and edit.newText:sub(1, 1) == "<"
		then
			local range = edit.range
			local encoding = client.offset_encoding or "utf-16"
			local cursor = vim.str_utfindex(ctx.line, encoding, ctx.cursor[2])
			if
				range.start.line == ctx.cursor[1] - 1
				and range.start.character == cursor
				and vim.deep_equal(range.start, range["end"])
			then
				range.start.character = vim.str_utfindex(ctx.line, encoding, ctx.cursor[2] - #prefix)
			end
		end
	end
	return items
end

-- Find the containing XML element without interpreting tags inside comments or quoted attributes.
function M.parent_element(text)
	local stack, pos = {}, 1
	while true do
		local start = text:find("<", pos, true)
		if not start then
			return stack[#stack]
		end
		local close
		if text:sub(start, start + 3) == "<!--" then
			close = text:find("-->", start + 4, true)
			if not close then
				return nil
			end
			pos = close + 3
		elseif text:sub(start, start + 8) == "<![CDATA[" then
			close = text:find("]]>", start + 9, true)
			if not close then
				return nil
			end
			pos = close + 3
		else
			local quote, index = nil, start + 1
			while index <= #text do
				local char = text:sub(index, index)
				if quote then
					if char == quote then
						quote = nil
					end
				elseif char == '"' or char == "'" then
					quote = char
				elseif char == ">" then
					break
				end
				index = index + 1
			end
			if index > #text then
				return nil
			end
			local tag = text:sub(start + 1, index - 1)
			local closing, name = tag:match("^%s*(/?)%s*([%w_.:%-]+)")
			if name then
				if closing == "/" then
					if stack[#stack] ~= name then
						return nil
					end
					table.remove(stack)
				elseif not tag:match("/%s*$") then
					stack[#stack + 1] = name
				end
			end
			pos = index + 1
		end
	end
end

local project_elements =
	{ PropertyGroup = true, ItemGroup = true, Import = true, ImportGroup = true, Target = true, Choose = true }
local catalogs = {}

local function read_catalog(catalog)
	local file = vim.fn.stdpath("data") .. "/msbuild-project-tools/help/" .. catalog .. ".json"
	local stat = vim.uv.fs_stat(file)
	local cached = catalogs[file]
	if stat and cached and cached.mtime == stat.mtime.sec and cached.size == stat.size then
		return cached.entries
	end
	local ok, content = pcall(vim.fn.readfile, file)
	if not ok then
		return nil
	end
	local entries
	ok, entries = pcall(vim.json.decode, table.concat(content, "\n"))
	if not ok then
		return nil
	end
	if stat then
		catalogs[file] = { mtime = stat.mtime.sec, size = stat.size, entries = entries }
	end
	return entries
end

local function item_attribute_completions(text, before, row)
	local start = text:match(".*()<")
	local tag = start and text:sub(start) or ""
	local name = tag:match("^<([%a_][%w_.%-]*)%s")
	if not name or M.parent_element(text:sub(1, start - 1)) ~= "ItemGroup" then
		return nil
	end
	local quote
	for char in tag:gmatch(".") do
		if quote then
			if char == quote then
				quote = nil
			end
		elseif char == '"' or char == "'" then
			quote = char
		elseif char == ">" then
			return nil
		end
	end
	local items = {}
	local function add(label, replacement, prefix, description, snippet)
		items[#items + 1] = {
			label = label,
			kind = 10,
			documentation = description,
			insertTextFormat = snippet and 2 or 1,
			textEdit = {
				range = {
					start = { line = row - 1, character = #before - #prefix },
					["end"] = { line = row - 1, character = #before },
				},
				newText = replacement,
			},
		}
	end
	if quote then
		local attribute, value = tag:match("([%w_.%-]+)%s*=%s*['\"]([^'\"]*)$")
		if attribute == "CopyToOutputDirectory" or attribute == "CopyToPublishDirectory" then
			for _, value_name in ipairs({ "PreserveNewest", "Always", "Never", "IfDifferent" }) do
				add(value_name, value_name, value or "", nil, false)
			end
		end
		return items
	end
	local prefix = before:match("([%w_.%-]*)$") or ""
	if not before:sub(#before - #prefix, #before - #prefix):match("%s") then
		return items
	end
	local metadata = {
		Include = "Adds items to the item group.",
		Update = "Updates existing items.",
		Remove = "Removes existing items.",
		Exclude = "Excludes items from Include.",
		Condition = "Controls whether this item is evaluated.",
		CopyToOutputDirectory = "Controls copying the item to the output directory.",
		CopyToPublishDirectory = "Controls copying the item to the publish directory.",
	}
	local catalog = read_catalog("items") or {}
	for _, entry in ipairs({ catalog["*"] or {}, catalog[name] or {} }) do
		for key, description in pairs(entry.metadata or {}) do
			metadata[key] = description
		end
	end
	metadata.CopyToOutputDirectory = "Controls copying the item to the output directory."
	metadata.CopyToPublishDirectory = "Controls copying the item to the publish directory."
	for key, description in pairs(metadata) do
		if not tag:match("%f[%w]" .. key .. "%s*=") then
			add(key, key .. '="$1"$0', prefix, description, true)
		end
	end
	return items
end

function M.new()
	return setmetatable({}, { __index = M })
end

function M.get_completions(_, ctx, callback)
	local before = ctx.line:sub(1, ctx.cursor[2])
	local lines = vim.api.nvim_buf_get_lines(ctx.bufnr, 0, ctx.cursor[1] - 1, false)
	lines[#lines + 1] = before
	local item_attributes = item_attribute_completions(table.concat(lines, "\n"), before, ctx.cursor[1])
	if item_attributes then
		callback({ items = item_attributes, is_incomplete_forward = true, is_incomplete_backward = true })
		return
	end
	local prefix = before:match("([%a_][%w_.%-]*)$")
	local previous = prefix and before:sub(#before - #prefix, #before - #prefix) or ""
	if not prefix or (previous ~= "" and not previous:match("[%s>]")) then
		callback({ items = {}, is_incomplete_forward = true })
		return
	end
	lines[#lines] = before:sub(1, #before - #prefix)
	local parent = M.parent_element(table.concat(lines, "\n"))
	local catalog = parent == "PropertyGroup" and "properties" or parent == "ItemGroup" and "items" or nil
	local entries = parent == "Project" and project_elements or nil
	if catalog then
		entries = read_catalog(catalog)
	end
	local items = {}
	for name, metadata in pairs(entries or {}) do
		if name:match("^[%a_][%w_.%-]*$") then
			local is_item = catalog == "items"
			local new_text = is_item and ("<" .. name .. ' Include="$1" />$0') or ("<" .. name .. ">$0</" .. name .. ">")
			if parent == "Project" and name == "Import" then
				new_text = '<Import Project="$1" />$0'
			elseif parent == "Project" and name == "Target" then
				new_text = '<Target Name="$1">$0</Target>'
			end
			items[#items + 1] = {
				label = name,
				kind = is_item and 7 or 10,
				documentation = type(metadata) == "table" and metadata.description or nil,
				insertTextFormat = 2,
				textEdit = {
					range = {
						start = { line = ctx.cursor[1] - 1, character = #before - #prefix },
						["end"] = { line = ctx.cursor[1] - 1, character = #before },
					},
					newText = new_text,
				},
			}
		end
	end
	callback({ items = items, is_incomplete_forward = true, is_incomplete_backward = true })
end

return M
