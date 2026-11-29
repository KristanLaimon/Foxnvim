local t = require("fox.lib.foxnvim.test")

t.describe("Embedded SQL", function()
	t.it("recognizes the SQL marker only at the start of a string", function()
		local original_node, original_text = vim.treesitter.get_node, vim.treesitter.get_node_text
		local text = "`--SQL\nselect * from users\n`"
		local node = {
			type = function()
				return "template_string"
			end,
			range = function()
				return 0, 10, 2, 1
			end,
			parent = function()
				return nil
			end,
		}
		vim.treesitter.get_node = function()
			return node
		end
		vim.treesitter.get_node_text = function()
			return text
		end
		local ok, err = pcall(function()
			local embedded = require("fox.query.embedded")
			local result = embedded.at(0, 1, 2)
			t.expect(result.text).toBe("--SQL\nselect * from users\n")
			t.expect(result.col).toBe(11)
			text = "`other --SQL\nselect 1`"
			t.expect(embedded.at(0, 1, 2)).toBe(nil)
		end)
		vim.treesitter.get_node, vim.treesitter.get_node_text = original_node, original_text
		assert(ok, err)
	end)

	t.it("maps diagnostics to the source string and checks syntax independently of project settings", function()
		local buf = vim.api.nvim_create_buf(false, false)
		vim.api.nvim_buf_set_lines(buf, 0, -1, false, { "prefix", "const q = `--SQL", "SELECT CURDATE()", "`" })
		local embedded = require("fox.query.embedded")
		local diagnostics = require("fox.langs.sql.diagnostics")
		local original_at, original_profile, original_check = embedded.at, embedded.profile, diagnostics.check
		embedded.profile = function()
			return { engine = "sqlite" }
		end
		embedded.at = function()
			return { text = "--SQL\nSELECT CURDATE()\n", row = 1, col = 11 }
		end
		local forced
		diagnostics.check = function(shadow, force)
			forced = force
			vim.diagnostic.set(vim.api.nvim_create_namespace("embedded_test"), shadow, {
				{ lnum = 1, col = 7, end_lnum = 1, end_col = 14, message = "SQL error" },
			})
		end
		local ok, err = pcall(function()
			require("fox.query.embedded_diagnostics").check(buf, 2, 8)
			local found = vim.diagnostic.get(buf, { namespace = vim.api.nvim_create_namespace("fox_embedded_sql") })
			t.expect(forced).toBe(true)
			t.expect(#found).toBe(1)
			t.expect(found[1].lnum).toBe(2)
			t.expect(found[1].col).toBe(7)
		end)
		embedded.at, embedded.profile, diagnostics.check = original_at, original_profile, original_check
		vim.api.nvim_buf_delete(buf, { force = true })
		assert(ok, err)
	end)

	t.it("keeps dialect diagnostics without SQLFluff", function()
		local buf = vim.api.nvim_create_buf(false, true)
		vim.api.nvim_buf_set_lines(buf, 0, -1, false, { "SELECT CURDATE()" })
		vim.b[buf].fox_sql_dialect = "sqlite"
		local executable = vim.fn.executable
		vim.fn.executable = function()
			return 0
		end
		local ok, err = pcall(function()
			require("fox.langs.sql.diagnostics").check(buf, true)
			local found = vim.diagnostic.get(buf)
			t.expect(#found).toBe(1)
			t.expect(found[1].message).toContain("CURDATE")
		end)
		vim.fn.executable = executable
		vim.api.nvim_buf_delete(buf, { force = true })
		assert(ok, err)
	end)

	t.it("selects only the statement under the cursor and refuses interpolation", function()
		local buf = vim.api.nvim_create_buf(false, false)
		vim.api.nvim_buf_set_lines(buf, 0, -1, false, { "const q = `--SQL", "SELECT 1;", "SELECT 2;", "`" })
		local embedded = require("fox.query.embedded")
		local old_at, old_text = embedded.at, vim.treesitter.get_node_text
		local content = "--SQL\nSELECT 1;\nSELECT 2;\n"
		embedded.at = function()
			return { text = content, row = 0, col = 11, node = {} }
		end
		vim.treesitter.get_node_text = function()
			return "`" .. content .. "`"
		end
		local ok, err = pcall(function()
			local statement = embedded.statement(buf, 2, 4, "sqlite")
			t.expect(statement:find("SELECT 2", 1, true) ~= nil).toBe(true)
			t.expect(statement:find("SELECT 1", 1, true)).toBe(nil)
			content = "--SQL\nSELECT ${value}"
			local rejected, message = embedded.statement(buf, 1, 4, "sqlite")
			t.expect(rejected).toBe(nil)
			t.expect(message).toContain("interpolation")
		end)
		embedded.at, vim.treesitter.get_node_text = old_at, old_text
		vim.api.nvim_buf_delete(buf, { force = true })
		assert(ok, err)
	end)

	t.it("maps SQL Tree-sitter highlights into the source buffer", function()
		local buf = vim.api.nvim_create_buf(false, false)
		vim.api.nvim_buf_set_lines(buf, 0, -1, false, { "const q = `--SQL", "SELECT 1", "`" })
		local old_parser, old_query = vim.treesitter.get_string_parser, vim.treesitter.query.get
		vim.treesitter.get_string_parser = function()
			return {
				parse = function()
					return { {
						root = function()
							return {}
						end,
					} }
				end,
			}
		end
		vim.treesitter.query.get = function()
			return {
				captures = { "keyword" },
				iter_captures = function()
					local emitted = false
					return function()
						if emitted then
							return
						end
						emitted = true
						return 1, {
							range = function()
								return 1, 0, 1, 6
							end,
						}
					end
				end,
			}
		end
		local ok, err = pcall(function()
			require("fox.query.embedded").highlight(buf, { text = "--SQL\nSELECT 1\n", row = 0, col = 11 })
			local marks = vim.api.nvim_buf_get_extmarks(
				buf,
				vim.api.nvim_create_namespace("fox_embedded_sql_highlights"),
				0,
				-1,
				{ details = true }
			)
			t.expect(#marks).toBe(1)
			t.expect(marks[1][2]).toBe(1)
			t.expect(marks[1][4].hl_group).toBe("@keyword.sql")
		end)
		vim.treesitter.get_string_parser, vim.treesitter.query.get = old_parser, old_query
		vim.api.nvim_buf_delete(buf, { force = true })
		assert(ok, err)
	end)
end)
