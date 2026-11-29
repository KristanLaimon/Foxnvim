local t = require("fox.lib.foxnvim.test")

t.describe("Embedded SQL execution", function()
	t.it("runs the selected statement through the remembered SQLite connection", function()
		local query, storage = require("fox.query"), require("fox.query.storage")
		local embedded, inline = require("fox.query.embedded"), require("fox.query.inline")
		local cwd, root = vim.fn.getcwd(), vim.fn.tempname()
		local original_buf, original_win, old_at =
			vim.api.nvim_get_current_buf(), vim.api.nvim_get_current_win(), embedded.at
		vim.fn.mkdir(root, "p")
		vim.api.nvim_set_current_dir(root)
		local buf = vim.api.nvim_create_buf(false, false)
		local ok, err = xpcall(function()
			assert(vim.uv.fs_copyfile(vim.fn.stdpath("config") .. "/tests/query/fixture.db", root .. "/fixture.db"))
			local profile = { id = "local", engine = "sqlite", path = "fixture.db" }
			assert(storage.save(root, "connections.json", { profiles = { profile } }))
			assert(
				storage.save(root, "private/session.json", { profile = profile.id, fingerprint = storage.fingerprint(profile) })
			)
			vim.api.nvim_set_current_buf(buf)
			vim.api.nvim_buf_set_lines(
				buf,
				0,
				-1,
				false,
				{ "const q = `--SQL", "SELECT 42;", "SELECT name FROM things;", "`" }
			)
			embedded.at = function()
				return { text = "--SQL\nSELECT 42;\nSELECT name FROM things;\n", row = 0, col = 11, node = {} }
			end
			local old_text = vim.treesitter.get_node_text
			vim.treesitter.get_node_text = function()
				return "`--SQL\nSELECT 42;\nSELECT name FROM things;\n`"
			end
			vim.api.nvim_win_set_cursor(0, { 3, 8 })
			local started, start_err = pcall(query.run_embedded, true)
			vim.treesitter.get_node_text = old_text
			assert(started, start_err)
			local view = assert(inline.current())
			local item = view.consoles[buf]
			assert(
				vim.wait(10000, function()
					return item.result ~= nil
				end, 20),
				item.status
			)
			t.expect(item.result.sets[1].rows[1][1]).toBe("fox")
			t.expect(view.result_popup ~= nil).toBe(true)
		end, debug.traceback)
		embedded.at = old_at
		inline.detach(original_win)
		vim.api.nvim_set_current_win(original_win)
		vim.api.nvim_set_current_buf(original_buf)
		vim.api.nvim_buf_delete(buf, { force = true })
		query.close_root(root)
		vim.api.nvim_set_current_dir(cwd)
		vim.fn.delete(root, "rf")
		assert(ok, err)
	end)
end)
