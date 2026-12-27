local t = require("fox.lib.foxnvim.test")

t.describe("line endings with LSP", function()
	t.it("normalizes after BufReadPost with an incremental client attached", function()
		local path = vim.fn.tempname() .. ".txt"
		vim.fn.writefile({ "original" }, path)
		vim.cmd.edit(vim.fn.fnameescape(path))
		local buf = vim.api.nvim_get_current_buf()
		require("plugins.fox.editor.line_endings").setup()
		local changes = {}
		local id = vim.lsp.start({
			name = "line_endings_fixture",
			cmd = function(dispatchers)
				local closing = false
				return {
					request = function(method, _, callback)
						if method == "initialize" then
							vim.schedule(function()
								callback(nil, { capabilities = { textDocumentSync = 2 } })
							end)
						end
						return true, 1
					end,
					notify = function(method, params)
						if method == "textDocument/didChange" then
							changes[#changes + 1] = params
						end
						return true
					end,
					is_closing = function()
						return closing
					end,
					terminate = function()
						closing = true
						vim.schedule(function()
							dispatchers.on_exit(0, 0)
						end)
					end,
				}
			end,
		}, { bufnr = buf })
		assert(vim.wait(3000, function()
			local client = vim.lsp.get_client_by_id(id)
			return client and client.initialized and vim.lsp.buf_is_attached(buf, id)
		end, 10))
		vim.api.nvim_buf_set_lines(buf, 0, -1, false, { "first\r", "second", "third\r" })
		changes = {}
		vim.api.nvim_exec_autocmds("BufReadPost", { buffer = buf, group = "FoxLineEndings" })
		t.expect(vim.api.nvim_buf_get_lines(buf, 0, 1, false)[1]).toBe("first\r")
		assert(vim.wait(3000, function()
			return vim.bo[buf].fileformat == "dos"
		end, 10))
		t.expect(vim.api.nvim_buf_get_lines(buf, 0, -1, false)).toEqual({ "first", "second", "third" })
		vim.api.nvim_buf_set_lines(buf, 1, 2, false, { "edited" })
		assert(vim.wait(3000, function()
			return #changes > 0
		end, 10))
		vim.lsp.get_client_by_id(id):stop(true)
		vim.api.nvim_buf_delete(buf, { force = true })
		vim.fn.delete(path)
	end)
end)
