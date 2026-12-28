-- ============================================================================
-- PLUGINS: blink.cmp completion sources owned by this config.
-- ============================================================================
-- WHAT IS REGISTERED HERE
--   launch_json  IntelliSense inside `.foxnvim/launch.json`: task names, runtimes
--                and modes (lua/plugins/fox/launch_cmp.lua).
--
--   `schemastore.nvim` is declared here too, because it is what jsonls and yamlls
--   pull their schemas from in lsp.lua.
--
-- WHY score_offset
--   Inside launch.json these completions are the relevant ones, so
--   they outrank the generic buffer and snippet sources.
--
-- OTHER SOURCES
--   editorconfig -> lua/plugins/lsp/editorconfig.lua
--   dap repl     -> lua/plugins/lsp/lsp.lua (sources.providers.dap)
-- ============================================================================

--- Sources added to blink.cmp: provider name -> definition.
local sources = {
	slnx = {
		name = "Solution",
		module = "fox.langs.csharp.slnx_completion",
		score_offset = 100,
		enabled = function()
			return vim.fn.expand("%:e"):lower() == "slnx"
		end,
	},
	msbuild_tags = {
		name = "MSBuild",
		module = "fox.langs.csharp.msbuild_completion",
		score_offset = 100,
		enabled = function()
			return #vim.lsp.get_clients({ bufnr = 0, name = "msbuild_project_tools_server" }) > 0
		end,
	},
	config_directives = {
		name = "Config",
		module = "fox.lsp.config_directives",
		score_offset = 100,
	},
	fox_query = {
		name = "Database",
		module = "fox.query.completion",
		score_offset = 100,
		enabled = function()
			if vim.bo.filetype == "sql" then
				return vim.b.fox_sql_dialect ~= nil or vim.b.fox_query_root ~= nil
			end
			local cursor = vim.api.nvim_win_get_cursor(0)
			return require("fox.query.embedded").at(vim.api.nvim_get_current_buf(), cursor[1] - 1, math.max(0, cursor[2] - 1))
				~= nil
		end,
	},
	fox_latex = {
		name = "LaTeX",
		module = "fox.langs.latex.completion",
		score_offset = 100,
		enabled = function()
			return vim.bo.filetype == "tex"
		end,
	},
	launch_json = {
		name = "LaunchJson",
		module = "plugins.fox.dev.launch_cmp",
		score_offset = 100,
		enabled = function()
			return vim.fn.expand("%:t") == "launch.json"
		end,
	},
}

return {
	{
		"b0o/schemastore.nvim",
		lazy = true,
	},
	{
		"saghen/blink.cmp",
		opts = function(_, opts)
			opts.sources = opts.sources or {}
			opts.sources.providers = opts.sources.providers or {}

			for name, definition in pairs(sources) do
				opts.sources.providers[name] = definition

				opts.sources.default = opts.sources.default or {}
				if not vim.tbl_contains(opts.sources.default, name) then
					table.insert(opts.sources.default, name)
				end
			end
		end,
	},
}
