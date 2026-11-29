local M = {}
local namespace = vim.api.nvim_create_namespace("fox_embedded_sql")
local entries = {}

function M.check(buf, row, col)
	if not vim.api.nvim_buf_is_valid(buf) or vim.bo[buf].buftype ~= "" or vim.bo[buf].filetype == "sql" then
		return
	end
	local root = require("fox.query.storage").root()
	local profile = require("fox.query.embedded").profile(root)
	local embedded = profile and require("fox.query.embedded").at(buf, row, col)
	local entry = entries[buf]
	if not embedded then
		return
	end
	require("fox.query.embedded").highlight(buf, embedded)
	if not entry then
		entry = { shadow = vim.api.nvim_create_buf(false, true) }
		entries[buf] = entry
		vim.api.nvim_create_autocmd("DiagnosticChanged", {
			buffer = entry.shadow,
			callback = function()
				if not vim.api.nvim_buf_is_valid(buf) or vim.api.nvim_buf_get_changedtick(buf) ~= entry.tick then
					return
				end
				local translated = {}
				for _, diagnostic in ipairs(vim.diagnostic.get(entry.shadow)) do
					local copy = vim.deepcopy(diagnostic)
					copy.bufnr, copy.namespace = nil, nil
					if copy.lnum == 0 then
						copy.col = copy.col + entry.col
					end
					if copy.end_lnum == 0 and copy.end_col then
						copy.end_col = copy.end_col + entry.col
					end
					copy.lnum = copy.lnum + entry.row
					if copy.end_lnum then
						copy.end_lnum = copy.end_lnum + entry.row
					end
					translated[#translated + 1] = copy
				end
				vim.diagnostic.set(namespace, buf, translated)
			end,
		})
		vim.api.nvim_create_autocmd("BufWipeout", {
			buffer = buf,
			once = true,
			callback = function()
				entries[buf] = nil
				if vim.api.nvim_buf_is_valid(entry.shadow) then
					vim.api.nvim_buf_delete(entry.shadow, { force = true })
				end
			end,
		})
	end
	entry.tick, entry.row, entry.col = vim.api.nvim_buf_get_changedtick(buf), embedded.row, embedded.col
	vim.api.nvim_buf_set_lines(entry.shadow, 0, -1, false, vim.split(embedded.text, "\n", { plain = true }))
	vim.b[entry.shadow].fox_sql_root, vim.b[entry.shadow].fox_sql_dialect = root, profile.engine
	require("fox.langs.sql.diagnostics").check(entry.shadow, true)
end

function M.setup()
	local group = vim.api.nvim_create_augroup("FoxEmbeddedSqlDiagnostics", { clear = true })
	local revisions = {}
	vim.api.nvim_create_autocmd({ "CursorHold", "CursorHoldI", "TextChanged", "TextChangedI" }, {
		group = group,
		callback = function(args)
			if vim.bo[args.buf].buftype ~= "" or vim.bo[args.buf].filetype == "sql" then
				return
			end
			if args.event == "TextChanged" or args.event == "TextChangedI" then
				vim.diagnostic.reset(namespace, args.buf)
				require("fox.query.embedded").clear_highlights(args.buf)
			end
			revisions[args.buf] = (revisions[args.buf] or 0) + 1
			local revision = revisions[args.buf]
			vim.defer_fn(function()
				if revision == revisions[args.buf] and vim.api.nvim_get_current_buf() == args.buf then
					local cursor = vim.api.nvim_win_get_cursor(0)
					M.check(args.buf, cursor[1] - 1, math.max(0, cursor[2] - 1))
				end
			end, 650)
		end,
	})
end

return M
