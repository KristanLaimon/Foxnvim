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
		[=[
Start an environment with `\begin{environment}` and close it with `\end{environment}` using the same name. An environment applies rules to everything inside it. For example, `itemize` formats a bulleted list and `figure` arranges an illustration with a caption.

Braces mark required arguments. Any optional or additional arguments belong to the named environment and follow its name, as in `\begin{figure}[htbp]`.
]=],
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
		[=[
Print the number associated with `{key}`, a required key created with `\label{key}`. For a figure, place the label after its caption. For a section, place the label after the heading.

Write the word before the number yourself, as in `Figure~\ref{fig:overview}`. The `~` keeps the word and number together on one line. If the PDF displays `??`, check the key and recompile until the references settle.
]=],
		"See Section~\\ref{sec:methods}.\nSee Figure~\\ref{fig:overview}.",
	},
	{
		"pageref",
		[=[
Print the page number associated with `{key}`, a required key created with `\label{key}`. Recompile after changes that affect page breaks. For the number of the labeled figure, table or section itself, use `\ref{key}`.
]=],
		"See the discussion on page~\\pageref{sec:methods}.",
	},
	{
		"caption",
		[=[
Give a figure or table a numbered caption. Use `\caption[short caption]{full caption}`. The braces contain the caption printed beside the float. The optional shorter version appears in the list of figures or tables. Put `\label{key}` after the caption to capture the float number.
]=],
		"\\begin{figure}\n  \\centering\n  \\caption{System overview}\\label{fig:overview}\n\\end{figure}",
	},
	{
		"includegraphics",
		[=[
Insert an image. Load `\usepackage{graphicx}` before `\begin{document}`.

**Syntax** — `\includegraphics[options]{file}`

The file path in braces is required. A relative path like `images/diagram.png` usually starts at the folder you compile from. In the optional brackets, separate settings with commas.

- `width=0.8\linewidth` uses 80 percent of the current line width. `width=0.92\textwidth` uses 92 percent of the page’s text area. Use `height` for a height or `scale=0.5` for half the natural size. Combine width and height with `keepaspectratio` to fit within both limits without stretching.
- `angle=90` rotates the image counterclockwise. Key order matters when combining rotation and sizing.
- `trim={left bottom right top},clip` crops the specified amounts from each edge. For example, use `trim={0 5mm 0 5mm},clip` to trim the top and bottom.

Use the command by itself for an image in the text or inside `figure` to add a caption and give LaTeX control over placement.
]=],
		"\\usepackage{graphicx} % in the preamble\n% In the document:\n\\includegraphics[width=0.8\\linewidth]{images/diagram.png}",
	},
	{
		"cite",
		"Cite one or more bibliography keys. The appearance and optional arguments depend on the bibliography setup and packages. Run the appropriate bibliography tool and recompile to resolve citations.",
		"See \\cite{smith2024}.\nCompare \\cite{smith2024,jones2025}.",
	},
	{
		"parencite",
		"Cite bibliography keys in parentheses using biblatex. Optional prenote and postnote arguments add context or page numbers; the output depends on the citation style.",
		"\\parencite{smith2024}\n\\parencite[see][42]{smith2024}",
	},
	{
		"textcite",
		"Cite bibliography keys as part of the sentence using biblatex. Optional prenote and postnote arguments add context or page numbers; the output depends on the citation style.",
		"\\textcite{smith2024} discusses the result.\n\\textcite[42]{smith2024}",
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
	{
		"centering",
		"Center text and images in the current group or environment. It takes no arguments. Inside a figure, put it before the image. If you use braces to limit its scope, end the paragraph with `\\par` before closing the braces.",
		"\\begin{figure}[htbp]\n  \\centering\n  \\includegraphics[width=0.7\\linewidth]{images/diagram.png}\n  \\caption{Overview}\n\\end{figure}",
	},
	{
		"linewidth",
		"Use the width of a line of text in the current block. It takes no arguments. A list or minipage can make this width smaller than `\\textwidth`, the full width of the page's text area.",
		"\\includegraphics[width=0.8\\linewidth]{images/diagram.png}",
	},
	{
		"textwidth",
		"Use the width of the page's text area, excluding margins. It takes no arguments. Use `\\linewidth` when sizing for the current list, column or block.",
		"\\begin{minipage}{0.48\\textwidth}\n  This block uses 48 percent of the text area.\n\\end{minipage}",
	},
	{
		"textheight",
		"Use the height of the page's main text area, excluding margins, headers and footers. It takes no arguments.",
		"\\includegraphics[height=0.6\\textheight,keepaspectratio]{images/diagram.png}",
	},
	{
		"clearpage",
		"End the current page and place all pending figures and tables before continuing. It takes no arguments. Use `\\newpage` for a page break that does not flush the float queue.",
		"\\clearpage\n\\section{Appendix}",
	},
	{
		"hline",
		"Draw an unbroken horizontal rule across a table. Place it before the first row or after a row terminator. It takes no arguments.",
		"\\begin{tabular}{lr}\n  Item & Count \\\\\n  \\hline\n  Pen & 12 \\\\\n\\end{tabular}",
	},
	{
		"newcommand",
		"Define a new command with `\\newcommand{\\name}[count][default]{replacement}`. The count is optional and defaults to zero. Use `#1`, `#2` and so on in the replacement. The optional default makes the first argument optional. The name must be unused.",
		"\\newcommand{\\term}[1]{\\textbf{#1}}\nA \\term{technical term}.\n\\newcommand{\\quantity}[2][kg]{#2~#1}\n\\quantity{10} or \\quantity[g]{250}.",
	},
	{
		"renewcommand",
		"Redefine an existing command with `\\renewcommand{\\name}[count][default]{replacement}`. Optional argument count, default and numbered placeholders work like `\\newcommand`. The command must already exist.",
		"\\renewcommand{\\contentsname}{Contents}\n\\tableofcontents",
	},
	{
		"addcontentsline",
		"Write an entry with `\\addcontentsline{list}{level}{title}`. Use `toc` for the table of contents, `lof` for figures or `lot` for tables. For the contents, the level can be `section` or another heading level defined by your class. Recompile to display the new entry.",
		"\\section*{Acknowledgments}\n\\addcontentsline{toc}{section}{Acknowledgments}",
	},
	{
		"printbibliography",
		"Print the bibliography with `\\printbibliography[options]` from `biblatex`. Normally it includes cited entries. Optional settings include `title={...}` to change the heading and `heading=bibintoc` to add it to the table of contents. Register your bibliography file with `\\addbibresource` in the preamble.",
		"% Preamble: \\usepackage{biblatex}\n% Preamble: \\addbibresource{references.bib}\n\\printbibliography[heading=bibintoc,title={References}]",
	},
}

local float_placement = [=[
- `h` allows placement near this line if there is room.
- `t` allows the top of a page. `b` allows the bottom.
- `p` allows a dedicated page of floats.
- `!` relaxes some placement limits. Combine it with letters, for example `[!htbp]`.
- `H` fixes the float at this point in the text. Load `\usepackage{float}` in the preamble and use `[H]` by itself. If the figure does not fit, it can start on the next page.

You can combine `h`, `t`, `b` and `p` to give LaTeX more places to try. Letter order does not set priority. If you omit the brackets, your document class decides which placements it allows (typically `tbp`).
]=]

local environments = {
	figure = {
		[=[
Collect an image, diagram or other illustration with a caption. A *float* is a block LaTeX can move to a place where it fits.

**Syntax** — `\begin{figure}[placement] … \end{figure}`

The required `{figure}` names the environment. Optional `[placement]` controls where the entire figure can appear.

]=]
			.. float_placement
			.. [=[

Inside the figure, `\centering` centers the contents, `\includegraphics` inserts an image (requires `graphicx`), and `\caption` assigns the figure number. Put `\label{key}` after `\caption` so `\ref{key}` prints that number.

In a two-column document, use `figure*` to span both columns. Standard classes place this wide float at the top of a page or on a float page.
]=],
		[=[
% Preamble: \usepackage{graphicx}
\begin{figure}[htbp]
  \centering
  \includegraphics[width=0.8\linewidth]{images/diagram.png}
  \caption{System overview}
  \label{fig:overview}
\end{figure}
See Figure~\ref{fig:overview}.

% To keep a figure here, add \usepackage{float} to the preamble.
\begin{figure}[H]
  \centering
  \includegraphics[width=0.92\textwidth]{images/diagram.png}
  \caption{Diagram of the system}
  \label{fig:system}
\end{figure}]=],
	},
	table = {
		[=[
Create a floating block for a table and its caption.

**Syntax** — `\begin{table}[placement] … \end{table}`

Use `tabular` inside for rows and columns. Put `\label{key}` after `\caption` to capture the table number. Optional `[placement]` works as follows.

]=] .. float_placement,
		[=[
\begin{table}[htbp]
  \centering
  \caption{Requests by method}
  \label{tab:requests}
  \begin{tabular}{lr}
    Method & Requests \\
    GET & 42 \\
  \end{tabular}
\end{table}
See Table~\ref{tab:requests}.]=],
	},
	tabular = {
		[=[
Lay out a grid. `{columns}` is required. Use `l`, `c` and `r` for left, center and right alignment, `p{width}` for a wrapping column, and `|` for a vertical rule. Separate cells with `&` and end a row with `\\`. Use `\hline` between rows for a horizontal rule.

**Syntax** — `\begin{tabular}[position]{columns} … \end{tabular}`

Optional `[t]` or `[b]` aligns the top or bottom row with surrounding text. The default centers the grid vertically on that baseline. Wrap the grid in `table` for a floating caption, or use `longtable` for rows that can span multiple pages.
]=],
		[=[
\begin{tabular}{lp{4cm}r}
  Name & Description & Count \\
  \hline
  A & Text that wraps in its column & 3 \\
\end{tabular}]=],
	},
	longtable = {
		[=[
Typeset a table that can continue across pages. Load the `longtable` package and place the environment directly in the document.

**Syntax** — `\begin{longtable}[position]{columns} … \end{longtable}`

The required column specification works like `tabular`. Optional `[l]`, `[c]` or `[r]` aligns the whole table. Rows before `\endfirsthead` appear on the first page. Rows between it and `\endhead` repeat on following pages. Use `\endfoot` and `\endlastfoot` to define footers for continuing pages and the final page.
]=],
		[=[
% Preamble: \usepackage{longtable}
\begin{longtable}{lr}
  \caption{Inventory}\label{tab:inventory} \\
  Item & Count \\ \endfirsthead
  Item & Count \\ \endhead
  Pens & 12 \\
\end{longtable}]=],
	},
	minipage = {
		[=[
Create a block with its own line width and footnotes. Use it for side-by-side content. TeX keeps the entire block on one page.

**Syntax** — `\begin{minipage}[position][height][inner-position]{width} … \end{minipage}`

The required width is a length such as `0.48\linewidth`. Optional `[t]`, `[c]` or `[b]` sets the block's alignment with adjacent text (default `c`). Supply a height to reserve space and an inner position (`t`, `c`, `b` or `s`) to align or stretch the contents within it.
]=],
		[=[
\noindent
\begin{minipage}[t]{0.48\linewidth}
  Left column.
\end{minipage}\hfill
\begin{minipage}[t]{0.48\linewidth}
  Right column.
\end{minipage}]=],
	},
	document = {
		"Put the content that appears in the document between `\\begin{document}` and `\\end{document}`. Put the document class, package imports and global settings before this environment, in the preamble.",
		"\\documentclass{article}\n\\begin{document}\nHello, world.\n\\end{document}",
	},
	center = {
		"Center each line in this block horizontally and add vertical space around the block. Use two backslashes for an explicit line break. Inside a figure, use `\\centering` to center without the extra spacing.",
		"\\begin{center}\n  First line \\\\\n  Second line\n\\end{center}",
	},
	titlepage = {
		"Set the enclosed material on a dedicated title page. Place it inside `document`. Page counting and side effects on the surrounding pages depend on the document class.",
		"\\begin{titlepage}\n  \\centering\n  {\\LARGE Project Report\\par}\n  \\vfill\n  Author\n\\end{titlepage}",
	},
	itemize = {
		"Create a bulleted list. Start each item with `\\item`; use `\\item[label]` to replace its bullet. To nest a list, put another list environment inside an item.",
		"\\begin{itemize}\n  \\item First point\n  \\item Second point\n\\end{itemize}",
	},
	enumerate = {
		"Create a numbered list. Each `\\item` advances the item counter. Numbering style depends on nesting and the class. For options such as `[label=\\alph*)]`, load the `enumitem` package.",
		"\\begin{enumerate}\n  \\item Save the file.\n  \\item Compile the document.\n\\end{enumerate}",
	},
	description = {
		"Create a list of named terms. With `\\item[term]`, put the label in the brackets and the description after them.",
		"\\begin{description}\n  \\item[PDF] The compiled document.\n  \\item[Preamble] The setup before the document begins.\n\\end{description}",
	},
	equation = {
		"Display and number one equation. Put `\\label{key}` inside it to refer to that equation. For an unnumbered display, use `\\[ … \\]` or `equation*` with `amsmath`.",
		"\\begin{equation}\n  E = mc^2 \\label{eq:energy}\n\\end{equation}\nSee equation~\\ref{eq:energy}.",
	},
	align = {
		"Load `amsmath` to typeset aligned equations. Use `&` before the alignment point and two backslashes to end a row. LaTeX numbers each row. Use `\\notag` on a particular row or `align*` for a fully unnumbered block.",
		"\\begin{align}\n  x + 2 &= 5 \\\\\n  x &= 3\n\\end{align}",
	},
	quote = {
		"Set a short, indented quotation. Paragraph breaks in the source produce separate paragraphs inside the block.",
		"\\begin{quote}\n  A short quoted passage.\n\\end{quote}",
	},
}

local function documentation(description, example)
	return vim.trim(description) .. "\n\n**Examples**\n\n```tex\n" .. example .. "\n```"
end

function M.under_cursor(line, column, bufnr)
	local start = 1
	local name, token, arguments
	while true do
		local first, last, candidate = line:find("\\([%a]+%*?)", start)
		if not first or first - 1 > column then
			break
		end

		local command = candidate:gsub("%*$", "")
		local suffix = line:sub(last + 1)
		if command == "begin" or command == "end" then
			local environment, stop = suffix:match("^%s*{([%a*]+)}()")
			if environment then
				local info = environments[environment:gsub("%*$", "")]
				local placement_end = suffix:match("^%s*{[%a*]+}%s*%b[]()")
				if info and column < last + (placement_end or stop) - 1 then
					local title = "### `\\" .. command .. "{" .. environment .. "}`\n\n"
					return vim.split(title .. documentation(info[1], info[2]), "\n", { plain = true })
				end
			end
		end

		if column < last then
			name, token, arguments = command, candidate, suffix
			break
		end

		if command == "includegraphics" or command == "caption" or command == "label" then
			local options_end = suffix:match("^%s*%b[]()") or 1
			local content_end = suffix:match("^%s*%b{}()", options_end) or options_end
			if column < last + content_end - 1 then
				name, token, arguments = command, candidate, suffix
			end
		end
		start = last + 1
	end

	for _, command in ipairs(commands) do
		if command[1] == name then
			local title = "### `\\" .. token .. "`\n\n"
			local key = arguments:match("^%s*{([^{}%%]+)}")
			if bufnr and key and (name == "ref" or name == "pageref") then
				local field = name == "pageref" and "page" or "number"
				local value = require("fox.langs.latex.references").compiled_value(bufnr, vim.trim(key), field)
				if value then
					title = title .. "**Last compiled " .. field .. "** `" .. value .. "`\n\n"
				end
			end
			return vim.split(title .. documentation(command[2], command[3]), "\n", { plain = true })
		end
	end
end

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
					value = documentation(command[2], command[3]) .. "\n\n[LaTeX reference](https://latexref.xyz/)",
				},
			}
		end
	end
	callback({ items = items })
	return function() end
end

return M
