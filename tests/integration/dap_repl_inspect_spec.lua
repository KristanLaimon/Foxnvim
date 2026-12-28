local t = require("fox.lib.foxnvim.test")
require("lazy").load({ plugins = { "nvim-dap", "blink.cmp" } })

t.describe("debug REPL inspection", function()
	t.it("routes function keys to the active debugger", function()
		require("lazy").load({ plugins = { "fox_tasks" } })
		local dap = require("dap")
		local old_over, old_into, old_continue = dap.step_over, dap.step_into, dap.continue
		local called = {}
		dap.step_over = function()
			called[#called + 1] = "over"
		end
		dap.step_into = function()
			called[#called + 1] = "into"
		end
		dap.continue = function()
			called[#called + 1] = "continue"
		end
		for _, key in ipairs({ "<F10>", "<F11>", "<F5>" }) do
			local mapping = vim.fn.maparg(key, "n", false, true)
			t.expect(type(mapping.callback)).toBe("function")
			mapping.callback()
		end
		dap.step_over, dap.step_into, dap.continue = old_over, old_into, old_continue
		t.expect(called).toEqual({ "over", "into", "continue" })
	end)
	t.it("opens a past object in an expandable popup and closes it with q", function()
		local ui = require("dap.ui")
		local repl = require("dap.repl")
		repl.open()
		for _, candidate in ipairs(vim.api.nvim_list_wins()) do
			if vim.bo[vim.api.nvim_win_get_buf(candidate)].filetype == "dap-repl" then
				vim.api.nvim_set_current_win(candidate)
				break
			end
		end
		local source = vim.api.nvim_get_current_buf()
		local item = {
			result = "Person",
			variablesReference = 1,
			variables = { { name = "Name", value = "Fox", variablesReference = 0 } },
		}
		ui.new_tree(require("dap.entity").variable.tree_spec).render(ui.layer(source), item)
		local count = vim.api.nvim_buf_line_count(source)
		local row
		for i, line in ipairs(vim.api.nvim_buf_get_lines(source, 0, -1, false)) do
			if line == "Person" then
				row = i
			end
		end
		t.expect(row ~= nil and row <= count).toBe(true)
		vim.api.nvim_win_set_cursor(0, { row, 0 })
		vim.fn.maparg("<CR>", "n", false, true).callback()
		local win = vim.api.nvim_get_current_win()
		t.expect(vim.api.nvim_win_get_config(win).relative).toBe("editor")
		t.expect(table.concat(vim.api.nvim_buf_get_lines(0, 0, -1, false), "\n")).toContain("Name: Fox")
		local close = vim.fn.maparg("q", "n", false, true).callback
		close()
		t.expect(vim.api.nvim_win_is_valid(win)).toBe(false)
		repl.close()
	end)
end)
