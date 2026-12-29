local DesktopEnvironment = require("fox.core.desktop_environment")

local M = {}

function M.open()
	local ui = require("dap.ui")
	local source = vim.api.nvim_get_current_buf()
	local cursor = vim.api.nvim_win_get_cursor(0)
	local layer = ui.get_layer(source)
	local info = layer and layer.get(cursor[1] - 1, 0, cursor[2])
	local item = info and info.item
	if type(item) ~= "table" or item.variablesReference == nil then
		return ui.trigger_actions({ mode = "first" })
	end

	local buf = vim.api.nvim_create_buf(false, true)
	vim.bo[buf].bufhidden = "wipe"
	local width = math.max(1, math.floor(vim.o.columns * 0.8))
	local height = math.max(1, math.floor(vim.o.lines * 0.7))
	local win = DesktopEnvironment.open_window(buf, true, {
		relative = "editor",
		row = math.max(0, math.floor((vim.o.lines - height) / 2) - 1),
		col = math.max(0, math.floor((vim.o.columns - width) / 2) - 1),
		width = width,
		height = height,
		style = "minimal",
		border = "rounded",
		title = " Debug value ",
		title_pos = "center",
	})
	vim.wo[win].wrap = false
	local opts = { buffer = buf, silent = true, nowait = true }
	for _, key in ipairs({ "q", "<Esc>" }) do
		vim.keymap.set("n", key, function()
			if vim.api.nvim_win_is_valid(win) then
				DesktopEnvironment.close_window(win, true)
			end
		end, opts)
	end
	vim.keymap.set("n", "<CR>", function()
		ui.trigger_actions({ mode = "first" })
	end, opts)
	ui.new_tree(require("dap.entity").variable.tree_spec).render(ui.layer(buf), item)
end

function M.setup()
	vim.api.nvim_create_autocmd("FileType", {
		group = vim.api.nvim_create_augroup("FoxDapReplInspect", { clear = true }),
		pattern = "dap-repl",
		callback = function(args)
			vim.keymap.set("n", "<CR>", M.open, { buffer = args.buf, silent = true, desc = "Inspect debug result" })
		end,
	})
end

return M
