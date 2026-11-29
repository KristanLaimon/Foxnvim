local M = {}
local highlights = vim.api.nvim_create_namespace("fox_embedded_sql_highlights")

function M.profile(root)
	local storage = require("fox.query.storage")
	local session = storage.load(root, "private/session.json", {})
	for _, profile in ipairs(storage.profiles(root) or {}) do
		if session and session.profile == profile.id and session.fingerprint == storage.fingerprint(profile) then
			return profile, session.fingerprint
		end
	end
end

-- Only accept complete string nodes, so source code is never treated as SQL.
function M.at(buf, row, col)
	local ok, node = pcall(vim.treesitter.get_node, { bufnr = buf, pos = { row, col }, ignore_injections = true })
	if not ok or not node then
		local parsed = pcall(function()
			vim.treesitter.get_parser(buf):parse()
		end)
		if not parsed then
			return nil
		end
		ok, node = pcall(vim.treesitter.get_node, { bufnr = buf, pos = { row, col }, ignore_injections = true })
		if not ok then
			return nil
		end
	end
	while node do
		local kind = node:type()
		if
			kind == "string"
			or kind == "string_literal"
			or kind == "template_string"
			or kind == "raw_string_literal"
			or kind == "interpreted_string_literal"
		then
			local text = vim.treesitter.get_node_text(node, buf)
			local quote = text:match("^[^'\"`]*(['\"`])")
			local first = quote and text:find(quote, 1, true)
			local delimiter = first and text:sub(first, first + 2) == quote:rep(3) and quote:rep(3) or quote
			if delimiter and text:sub(-#delimiter) == delimiter then
				local content = text:sub(first + #delimiter, -#delimiter - 1)
				if content:match("^%s*%-%-[Ss][Qq][Ll][ \t]*\r?\n") then
					local start_row, start_col = node:range()
					return { text = content, row = start_row, col = start_col + first + #delimiter - 1, node = node }
				end
			end
		end
		node = node:parent()
	end
end

function M.statement(buf, row, col, engine)
	local embedded = M.at(buf, row, col)
	if not embedded then
		return nil, "Place the cursor inside a marked SQL string"
	end
	-- Escapes and interpolation require evaluating the host language first.
	if
		embedded.text:find("\\", 1, true)
		or embedded.text:find("$", 1, true)
		or embedded.text:find("{", 1, true)
		or vim.treesitter.get_node_text(embedded.node, buf):match("^[%a]*[fF]")
	then
		return nil, "Cannot run an SQL string containing escapes or interpolation"
	end
	local offset = vim.api.nvim_buf_get_offset(buf, row)
		+ col
		- vim.api.nvim_buf_get_offset(buf, embedded.row)
		- embedded.col
		+ 1
	return require("fox.query.sql").scope(embedded.text, offset, "statement", nil, engine)
end

function M.highlight(buf, embedded)
	vim.api.nvim_buf_clear_namespace(buf, highlights, 0, -1)
	pcall(function()
		local parser = vim.treesitter.get_string_parser(embedded.text, "sql")
		local query = vim.treesitter.query.get("sql", "highlights")
		if not query then
			return
		end
		for id, node in query:iter_captures(parser:parse()[1]:root(), embedded.text, 0, -1) do
			local row, col, end_row, end_col = node:range()
			vim.api.nvim_buf_set_extmark(buf, highlights, row + embedded.row, col + (row == 0 and embedded.col or 0), {
				end_row = end_row + embedded.row,
				end_col = end_col + (end_row == 0 and embedded.col or 0),
				hl_group = "@" .. query.captures[id] .. ".sql",
				priority = 110,
			})
		end
	end)
end

function M.clear_highlights(buf)
	vim.api.nvim_buf_clear_namespace(buf, highlights, 0, -1)
end

function M.setup()
	local group = vim.api.nvim_create_augroup("FoxEmbeddedSqlKeys", { clear = true })
	local installed = {}
	vim.api.nvim_create_autocmd(
		{ "BufEnter", "CursorMoved", "CursorMovedI", "InsertEnter", "TextChanged", "TextChangedI" },
		{
			group = group,
			callback = function(args)
				if vim.bo[args.buf].buftype ~= "" or vim.bo[args.buf].filetype == "sql" then
					return
				end
				local cursor = vim.api.nvim_win_get_cursor(0)
				local active = M.profile(require("fox.query.storage").root())
					and M.at(args.buf, cursor[1] - 1, math.max(0, cursor[2] - 1))
				installed[args.buf] = installed[args.buf] or {}
				for _, mapping in ipairs({
					{ "<C-CR>", false },
					{ "<C-S-CR>", true },
					{ "\27[13;5u", false },
					{ "\27[27;5;13~", false },
					{ "\27[13;6u", true },
					{ "\27[27;6;13~", true },
				}) do
					for _, mode in ipairs({ "n", "i" }) do
						local id = mode .. mapping[1]
						if active and not installed[args.buf][id] and vim.fn.maparg(mapping[1], mode) == "" then
							vim.keymap.set(mode, mapping[1], function()
								require("fox.query").run_embedded(mapping[2])
							end, { buffer = args.buf, silent = true, desc = "Run embedded SQL" })
							installed[args.buf][id] = true
						elseif not active and installed[args.buf][id] then
							local current = vim.fn.maparg(mapping[1], mode, false, true)
							if current.desc == "Run embedded SQL" then
								pcall(vim.keymap.del, mode, mapping[1], { buffer = args.buf })
							end
							installed[args.buf][id] = nil
						end
					end
				end
			end,
		}
	)
	vim.api.nvim_create_autocmd("BufWipeout", {
		group = group,
		callback = function(args)
			installed[args.buf] = nil
		end,
	})
end

return M
