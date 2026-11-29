local t = require("fox.lib.foxnvim.test")
local describe, it, expect = t.describe, t.it, t.expect
local latex = require("fox.langs.latex")

describe("fox.langs.latex", function()
	local buf
	t.beforeEach(function()
		buf = vim.api.nvim_create_buf(false, true)
		vim.bo[buf].shiftwidth = 8
	end)
	t.afterEach(function()
		vim.api.nvim_buf_delete(buf, { force = true })
	end)

	it("applies two-space indentation when no EditorConfig is present", function()
		latex.apply_defaults(buf)
		expect(vim.bo[buf].shiftwidth).toBe(2)
		expect(vim.bo[buf].expandtab).toBe(true)
	end)

	it("preserves indentation supplied by EditorConfig", function()
		vim.b[buf].editorconfig_applied = true
		latex.apply_defaults(buf)
		expect(vim.bo[buf].shiftwidth).toBe(8)
	end)

	it("leaves BibTeX formatting to the language server", function()
		expect(latex.formatters_by_ft.tex).toEqual({ "latexindent" })
		expect(latex.formatters_by_ft.plaintex).toEqual({ "latexindent" })
		expect(latex.formatters_by_ft.bib).toBe(nil)
	end)

	it("offers offline command documentation and replaces the typed command", function()
		vim.api.nvim_buf_set_lines(buf, 0, -1, false, { "é \\sec" })
		local items
		require("fox.langs.latex.completion").get_completions(nil, { bufnr = buf, cursor = { 1, 7 } }, function(result)
			items = result.items
		end)
		local section
		for _, item in ipairs(items) do
			if item.label == "\\section" then
				section = item
			end
		end
		expect(section.textEdit.range.start.character).toBe(3)
		expect(section.textEdit.newText).toBe("\\section")
		expect(section.documentation.value:find("\\section%*") ~= nil).toBe(true)
	end)

	it("does not offer command completions without a backslash", function()
		vim.api.nvim_buf_set_lines(buf, 0, -1, false, { "section" })
		require("fox.langs.latex.completion").get_completions(nil, { bufnr = buf, cursor = { 1, 7 } }, function(result)
			expect(#result.items).toBe(0)
		end)
	end)
end)
