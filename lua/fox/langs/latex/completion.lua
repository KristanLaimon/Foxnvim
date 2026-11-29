local M = {}

-- Core LaTeX commands; package-specific behavior is identified in each entry.
local commands = {
	{
		"documentclass",
		"Choose the document class. Place this before the document environment; options control settings such as font size and paper size.",
		"\\documentclass[11pt,a4paper]{article}\n\\begin{document}\nHello.\n\\end{document}",
	},
	{
		"usepackage",
		"Load a package in the preamble, before \\begin{document}. Optional arguments configure the package; package availability depends on your TeX installation.",
		"\\usepackage{graphicx}\n\\usepackage[margin=2.5cm]{geometry}",
	},
	{
		"begin",
		"Start a named environment and close it with a matching \\end. Environments control the interpretation or layout of their contents.",
		"\\begin{itemize}\n  \\item First item\n  \\item Second item\n\\end{itemize}\n\n\\begin{center}Centered text\\end{center}",
	},
	{
		"end",
		"Close the environment opened with the same name by \\begin. Nested environments must close in reverse order.",
		"\\begin{quote}\n  A quoted passage.\n\\end{quote}",
	},
	{
		"section",
		"Start a numbered section. The starred form omits the number and normally the table of contents entry; the optional argument supplies a shorter heading for the table of contents.",
		"\\section{Introduction}\n\\section[Short title]{A longer title}\n\\section*{Acknowledgments}",
	},
	{
		"subsection",
		"Start a subsection within the current section. The starred form is unnumbered; an optional argument supplies a shorter contents entry.",
		"\\section{Methods}\n\\subsection{Data collection}\n\\subsection*{Notes}",
	},
	{
		"subsubsection",
		"Start a subsection below \\subsection. Numbering and table-of-contents depth depend on the document class and counters.",
		"\\subsection{Methods}\n\\subsubsection{Sampling}",
	},
	{
		"paragraph",
		"Start a paragraph-level heading. Its display and numbering depend on the document class; the starred form is unnumbered.",
		"\\paragraph{Scope} This paragraph describes the scope.",
	},
	{
		"chapter",
		"Start a chapter in classes that define it, such as book and report. The standard article class does not provide \\chapter. The starred form is unnumbered.",
		"\\documentclass{report}\n\\begin{document}\n\\chapter{Background}\n\\end{document}",
	},
	{
		"textbf",
		"Typeset its argument in bold weight. The effect depends on the current font; keep the braces around the entire text to emphasize.",
		"A \\textbf{bold phrase} in a sentence.",
	},
	{
		"textit",
		"Typeset its argument in an italic font. For semantic emphasis that adapts to surrounding emphasis, use \\emph instead.",
		"A \\textit{technical term} in a sentence.",
	},
	{
		"emph",
		"Emphasize its argument. The visual effect depends on the surrounding font, so nested emphasis can switch back to upright text.",
		"This is \\emph{important}.\n\\emph{An emphasized phrase with \\emph{nested emphasis}.}",
	},
	{
		"item",
		"Start an item inside a list environment such as itemize, enumerate, or description. An optional argument replaces the generated label.",
		"\\begin{enumerate}\n  \\item First step\n  \\item Second step\n\\end{enumerate}\n\\begin{description}\n  \\item[Key] Value\n\\end{description}",
	},
	{
		"label",
		"Associate a key with the current numbered object so it can be referenced later. For figures and tables, place the label after the caption so it captures the correct number. Recompile to resolve references.",
		"\\section{Methods}\\label{sec:methods}\nSee Section~\\ref{sec:methods}.",
	},
	{
		"ref",
		"Print the number associated with a label. The label must exist, and cross-references can require another compilation. A nonbreaking space (~) keeps the preceding word together with the number.",
		"See Section~\\ref{sec:methods}.\nSee Figure~\\ref{fig:overview}.",
	},
	{
		"pageref",
		"Print the page number associated with a label. Cross-references can require another compilation.",
		"See the discussion on page~\\pageref{sec:methods}.",
	},
	{
		"caption",
		"Add a numbered caption inside a figure or table float. Place \\label after \\caption to reference the float number. The optional argument provides a short list entry.",
		"\\begin{figure}\n  \\centering\n  \\caption{System overview}\\label{fig:overview}\n\\end{figure}",
	},
	{
		"includegraphics",
		"Insert an image using the graphicx package. Set width relative to \\linewidth to fit the current text area. Supported image formats depend on the TeX engine.",
		"\\usepackage{graphicx} % in the preamble\n% In the document:\n\\includegraphics[width=0.8\\linewidth]{images/diagram.png}",
	},
	{
		"cite",
		"Cite one or more bibliography keys. The appearance and optional arguments depend on the bibliography setup and packages. Run the appropriate bibliography tool and recompile to resolve citations.",
		"See \\cite{smith2024}.\nCompare \\cite{smith2024,jones2025}.",
	},
	{
		"footnote",
		"Insert a footnote at the current position. Footnotes inside some environments, including tables, may require a different approach or an additional package.",
		"A statement with a source\\footnote{Additional context.}.",
	},
	{
		"tableofcontents",
		"Insert the table of contents using entries collected by previous compilations. Recompile after changing headings to update the contents and page numbers.",
		"\\begin{document}\n\\tableofcontents\n\\section{Introduction}\n\\end{document}",
	},
	{
		"input",
		"Read another TeX file at this position as if its contents appeared inline. Paths are resolved by TeX's file search rules; the file should contain material valid at the insertion point.",
		"\\input{sections/introduction.tex}\n\\input{sections/methods.tex}",
	},
	{
		"frac",
		"Typeset a fraction in math mode. Braces delimit numerator and denominator; use display math for a standalone equation.",
		"Inline: $\\frac{1}{2}$.\n\\[ \\frac{a+b}{c} \\]",
	},
	{
		"sqrt",
		"Typeset a square root in math mode. An optional argument supplies a root index.",
		"Inline: $\\sqrt{x}$.\n\\[ \\sqrt[3]{8} = 2 \\]",
	},
	{
		"sum",
		"Typeset a summation operator in math mode. Use _ and ^ for lower and upper limits; grouping in braces keeps multi-character limits together.",
		"\\[ \\sum_{i=1}^{n} i = \\frac{n(n+1)}{2} \\]",
	},
	{
		"url",
		"Typeset a URL using a package that defines \\url, such as url or hyperref. Hyperref can additionally make it clickable.",
		"\\usepackage{hyperref} % in the preamble\n% In the document:\n\\url{https://example.com/path}",
	},
}

function M.new()
	return setmetatable({}, { __index = M })
end

function M.get_trigger_characters()
	return { "\\" }
end

function M.get_completions(_, context, callback)
	local cursor = context.cursor or vim.api.nvim_win_get_cursor(0)
	local line = vim.api.nvim_buf_get_lines(context.bufnr, cursor[1] - 1, cursor[1], false)[1] or ""
	local prefix = line:sub(1, cursor[2])
	local start = prefix:match("()\\[%a]*$")
	local items = {}
	if start then
		for _, command in ipairs(commands) do
			items[#items + 1] = {
				label = "\\" .. command[1],
				kind = 3,
				detail = "LaTeX",
				textEdit = {
					range = {
						start = { line = cursor[1] - 1, character = start - 1 },
						["end"] = { line = cursor[1] - 1, character = cursor[2] },
					},
					newText = "\\" .. command[1],
				},
				documentation = {
					kind = "markdown",
					value = command[2]
						.. "\n\nExamples:\n```tex\n"
						.. command[3]
						.. "\n```\n\n[LaTeX reference](https://latexref.xyz/)",
				},
			}
		end
	end
	callback({ items = items })
	return function() end
end

return M
