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

	it("shows offline command help only when the cursor is on the command", function()
		local completion = require("fox.langs.latex.completion")
		local line = "é \\parencite{smith2024}"
		local docs = completion.under_cursor(line, 5)
		expect(table.concat(docs, "\n"):find("biblatex", 1, true) ~= nil).toBe(true)
		expect(completion.under_cursor(line, 15)).toBe(nil)
		expect(completion.under_cursor("\\subsubsection{Title}", 5) ~= nil).toBe(true)
		expect(completion.under_cursor("\\unknown{Title}", 3)).toBe(nil)
	end)

	it("shows figure help from the opening or closing environment and placement options", function()
		local completion = require("fox.langs.latex.completion")
		for _, line in ipairs({ "\\begin{figure}[H]", "\\end{figure}", "\\begin{figure*}[t]" }) do
			local column = (line:find("%[") or line:find("figure")) - 1
			local docs = table.concat(completion.under_cursor(line, column), "\n")
			expect(docs:find("float", 1, true) ~= nil).toBe(true)
			expect(docs:find("**Examples**", 1, true) ~= nil).toBe(true)
			expect(docs:find("\\begin{figure}[H]", 1, true) ~= nil).toBe(true)
		end

		local example = {
			{ "\\centering", "centering", "current group" },
			{ "\\includegraphics[width=0.92\\textwidth]{images/diagram.png}", "width=", "92 percent" },
			{ "\\includegraphics[width=0.92\\textwidth]{images/diagram.png}", "0.92", "92 percent" },
			{ "\\includegraphics[width=0.92\\textwidth]{images/diagram.png}", "textwidth", "excluding margins" },
			{ "\\includegraphics[width=0.92\\textwidth]{images/diagram.png}", "diagram.png", "relative path" },
			{ "\\caption{A system overview}", "caption", "full caption" },
			{ "\\label{fig:overview}", "label", "Associate a key" },
		}
		for _, part in ipairs(example) do
			local line, target, explanation = unpack(part)
			local docs = table.concat(completion.under_cursor(line, line:find(target, 1, true) - 1), "\n")
			expect(docs:find(explanation, 1, true) ~= nil).toBe(true)
			expect(docs:find("**Examples**", 1, true) ~= nil).toBe(true)
		end
	end)

	it("shows a compiled reference number from the main aux of an included file", function()
		local directory = vim.fn.tempname()
		vim.fn.mkdir(directory .. "/source", "p")
		vim.fn.mkdir(directory .. "/dist", "p")
		local function write(path, lines)
			vim.fn.writefile(lines, directory .. path)
		end

		local ok, err = pcall(function()
			local completion = require("fox.langs.latex.completion")
			local reference = "\\ref{fig:overview}"
			local function docs()
				return table.concat(completion.under_cursor(reference, 1, buf), "\n")
			end
			vim.api.nvim_buf_set_name(buf, directory .. "/source/chapter.tex")
			write("/source/main.tex", { "\\documentclass{article}", "\\input{chapter}" })
			write("/dist/wrong.aux", { "\\newlabel{fig:overview}{{99}{1}}" })
			expect(docs():find("Last compiled", 1, true)).toBe(nil)

			write("/dist/main.aux", { "\\@input{chapter.aux}" })
			write("/dist/chapter.aux", { "\\newlabel{fig:overview}{{3.2}{18}{Title}{figure.3.2}{}}" })
			expect(docs():find("**Last compiled number** `3.2`", 1, true) ~= nil).toBe(true)
			expect(completion.under_cursor(reference, 8, buf)).toBe(nil)

			write("/source/other.tex", { "\\documentclass{article}" })
			expect(docs():find("Last compiled", 1, true)).toBe(nil)
			vim.api.nvim_buf_set_lines(buf, 0, -1, false, { "% !TeX root = main.tex" })
			expect(docs():find("**Last compiled number** `3.2`", 1, true) ~= nil).toBe(true)

			local pages = table.concat(completion.under_cursor("\\pageref{fig:overview}", 1, buf), "\n")
			expect(pages:find("**Last compiled page** `18`", 1, true) ~= nil).toBe(true)
		end)
		vim.fn.delete(directory, "rf")
		assert(ok, err)
	end)

	it("does not offer command completions without a backslash", function()
		vim.api.nvim_buf_set_lines(buf, 0, -1, false, { "section" })
		require("fox.langs.latex.completion").get_completions(nil, { bufnr = buf, cursor = { 1, 7 } }, function(result)
			expect(#result.items).toBe(0)
		end)
	end)
end)
