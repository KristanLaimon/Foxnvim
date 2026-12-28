-- ============================================================================
-- COLORSCHEME: visualstudio -- Visual Studio dark-inspired palette.
-- ============================================================================

vim.cmd("highlight clear")
if vim.fn.exists("syntax_on") == 1 then
	vim.cmd("syntax reset")
end

vim.g.colors_name = "visualstudio"

local p = {
	bg = "#1e1e1e",
	bg_dark = "#252526",
	bg_highlight = "#272727",
	bg_selected = "#264f78",
	fg = "#dcdcdc",
	fg_muted = "#808080",
	comment = "#57a64a",

	keyword = "#569cd6",
	func = "#dcdcaa",
	variable = "#9cdcfe",
	control = "#c586c0",
	string = "#d69d85",
	number = "#b5cea8",
	type = "#4ec9b0",
	operator = "#dcdcdc",
	declaration = "#569cd6",
	accent = "#007acc",
	error = "#f44747",
	warning = "#cca700",
	none = "NONE",
}

local highlights = {
	Normal = { fg = p.fg, bg = p.bg },
	NormalNC = { fg = p.fg, bg = p.bg },
	NormalFloat = { fg = p.fg, bg = p.bg_dark },
	FloatBorder = { fg = p.accent, bg = p.bg_dark },
	FloatTitle = { fg = p.accent, bg = p.bg_dark, bold = true },
	Cursor = { fg = p.bg, bg = p.accent },
	CursorLine = { bg = p.bg_highlight },
	CursorColumn = { bg = p.bg_highlight },
	ColorColumn = { bg = p.bg_dark },
	LineNr = { fg = "#858585" },
	CursorLineNr = { fg = p.accent, bold = true },
	VertSplit = { fg = "#3f3f46", bg = p.none },
	WinSeparator = { fg = "#3f3f46", bg = p.none },
	MatchParen = { fg = p.accent, bg = p.bg_selected, bold = true },

	Visual = { bg = p.bg_selected },
	VisualNOS = { bg = p.bg_selected },
	Search = { fg = p.fg, bg = p.bg_selected },
	IncSearch = { fg = p.bg, bg = p.accent, bold = true },
	CurSearch = { fg = p.bg, bg = p.accent, bold = true },

	StatusLine = { fg = p.fg, bg = p.bg_dark },
	StatusLineNC = { fg = p.fg_muted, bg = p.bg_dark },
	TabLine = { fg = p.fg_muted, bg = p.bg_dark },
	TabLineFill = { bg = p.bg_dark },
	TabLineSel = { fg = p.accent, bg = p.bg, bold = true },

	Pmenu = { fg = p.fg, bg = p.bg_dark },
	PmenuSel = { fg = p.fg, bg = p.bg_selected, bold = true },
	PmenuSbar = { bg = p.bg_dark },
	PmenuThumb = { bg = p.accent },

	Comment = { fg = p.comment },
	Constant = { fg = p.number },
	String = { fg = p.string },
	Character = { fg = p.string },
	Number = { fg = p.number },
	Boolean = { fg = p.keyword },
	Float = { fg = p.number },

	Identifier = { fg = p.variable },
	Function = { fg = p.func },
	Statement = { fg = p.control },
	Conditional = { fg = p.control },
	Repeat = { fg = p.control },
	Label = { fg = p.control },
	Operator = { fg = p.operator },
	Keyword = { fg = p.keyword },
	Exception = { fg = p.error, bold = true },

	PreProc = { fg = p.accent },
	Include = { fg = p.keyword },
	Define = { fg = p.keyword },
	Macro = { fg = p.keyword },

	Type = { fg = p.type },
	StorageClass = { fg = p.keyword },
	Structure = { fg = p.type },
	Typedef = { fg = p.type },

	Special = { fg = p.accent },
	Delimiter = { fg = p.fg },
	Error = { fg = p.error, bold = true },
	Todo = { fg = p.bg, bg = p.accent, bold = true },

	["@comment"] = { fg = p.comment },
	["@variable"] = { fg = p.variable },
	["@variable.builtin"] = { fg = p.keyword },
	["@variable.parameter"] = { fg = p.variable },
	["@variable.member"] = { fg = p.fg },
	["@function"] = { fg = p.func },
	["@function.method"] = { fg = p.func },
	["@keyword"] = { fg = p.keyword },
	["@keyword.conditional"] = { fg = p.control },
	["@keyword.repeat"] = { fg = p.control },
	["@keyword.return"] = { fg = p.control },
	["@string"] = { fg = p.string },
	["@number"] = { fg = p.number },
	["@type"] = { fg = p.type },
	["@type.builtin"] = { fg = p.keyword },
	["@property"] = { fg = p.fg },
	["@operator"] = { fg = p.operator },
	["@lsp.type.variable"] = { fg = p.variable },
	["@lsp.type.parameter"] = { fg = p.variable },
	["@lsp.type.property"] = { fg = p.fg },
	["@lsp.type.method"] = { fg = p.func },
	["@lsp.type.function"] = { fg = p.func },
	["@lsp.type.class"] = { fg = p.type },
	["@lsp.type.struct"] = { fg = p.type },
	["@lsp.type.interface"] = { fg = p.type },

	DiagnosticError = { fg = p.error },
	DiagnosticWarn = { fg = p.warning },
	DiagnosticInfo = { fg = p.func },
	DiagnosticHint = { fg = p.operator },

	GitSignsAdd = { fg = p.string },
	GitSignsChange = { fg = p.warning },
	GitSignsDelete = { fg = p.error },
	DiffAdd = { bg = "#1e3a29", fg = p.string },
	DiffChange = { bg = "#3a3520", fg = p.warning },
	DiffDelete = { bg = "#442323", fg = p.error },

	NeoTreeNormal = { fg = p.fg, bg = p.bg_dark },
	NeoTreeDirectoryName = { fg = p.accent, bold = true },
	TelescopeNormal = { fg = p.fg, bg = p.bg_dark },
	TelescopeBorder = { fg = p.accent, bg = p.bg_dark },
	TelescopeSelection = { fg = p.fg, bg = p.bg_selected, bold = true },

	-- NvChad Style Completion Kind Icon Highlights (Background + Accent)
	CmpKindBg_Function = { fg = p.bg, bg = p.func, bold = true },
	CmpKindBg_Method = { fg = p.bg, bg = p.func, bold = true },
	CmpKindBg_Constructor = { fg = p.bg, bg = p.func, bold = true },
	CmpKindBg_Snippet = { fg = p.bg, bg = p.declaration, bold = true },
	CmpKindBg_Variable = { fg = p.bg, bg = p.number, bold = true },
	CmpKindBg_Constant = { fg = p.bg, bg = p.number, bold = true },
	CmpKindBg_Value = { fg = p.bg, bg = p.number, bold = true },
	CmpKindBg_Keyword = { fg = p.bg, bg = p.keyword, bold = true },
	CmpKindBg_Statement = { fg = p.bg, bg = p.keyword, bold = true },
	CmpKindBg_Class = { fg = p.bg, bg = p.type, bold = true },
	CmpKindBg_Interface = { fg = p.bg, bg = p.type, bold = true },
	CmpKindBg_Struct = { fg = p.bg, bg = p.type, bold = true },
	CmpKindBg_TypeParameter = { fg = p.bg, bg = p.type, bold = true },
	CmpKindBg_Enum = { fg = p.bg, bg = p.type, bold = true },
	CmpKindBg_Field = { fg = p.bg, bg = p.string, bold = true },
	CmpKindBg_Property = { fg = p.bg, bg = p.string, bold = true },
	CmpKindBg_Operator = { fg = p.bg, bg = p.operator, bold = true },
	CmpKindBg_Module = { fg = p.bg, bg = p.accent, bold = true },
	CmpKindBg_Folder = { fg = p.bg, bg = p.accent, bold = true },
	CmpKindBg_File = { fg = p.bg, bg = p.string, bold = true },
	CmpKindBg_Text = { fg = p.fg, bg = p.bg_highlight, bold = true },
	CmpKindBg_Color = { fg = p.bg, bg = p.type, bold = true },
}

for hl, spec in pairs(highlights) do
	vim.api.nvim_set_hl(0, hl, spec)
end
