local t = require("fox.lib.foxnvim.test")
local cs = require("fox.langs.csharp")

t.describe("C# LSP launcher", function()
	t.it("advertises the project server's completion support to completion clients", function()
		local initialize = cs.lsp_config.msbuild_project_tools_server.on_init
		local client = { server_capabilities = {} }
		initialize(client)
		t.expect(client.server_capabilities.completionProvider.triggerCharacters[1]).toBe("<")
		t.expect(client.server_capabilities.completionProvider.resolveProvider).toBe(false)
		local advertised = { triggerCharacters = { ">" }, resolveProvider = true }
		client.server_capabilities.completionProvider = advertised
		initialize(client)
		t.expect(client.server_capabilities.completionProvider).toBe(advertised)
	end)

	t.it("uses the same dotnet host for MSBuild discovery and the server", function()
		local saved_start = vim.lsp.rpc.start
		local captured
		vim.lsp.rpc.start = function(cmd, dispatchers, options)
			captured = { cmd = cmd, dispatchers = dispatchers, options = options }
			return "rpc"
		end
		local config = { root_dir = vim.fn.tempname(), cmd_env = { TEST = "1", DOTNET_HOST_PATH = "wrong" } }
		local ok, result = pcall(cs.lsp_config.msbuild_project_tools_server.cmd, {}, config)
		vim.lsp.rpc.start = saved_start
		assert(ok, result)
		t.expect(result).toBe("rpc")
		t.expect(captured.options.cwd).toBe(config.root_dir)
		t.expect(captured.options.env.DOTNET_HOST_PATH).toBe(captured.cmd[1])
		t.expect(captured.options.env.TEST).toBe("1")
	end)

	t.it("starts MSBuild only for project files while keeping XML filetypes", function()
		require("fox.core.filetypes").setup()
		local project = vim.fn.tempname() .. ".csproj"
		t.expect(vim.filetype.match({ filename = project })).toBe("xml")
		local buf = vim.api.nvim_create_buf(false, true)
		vim.api.nvim_buf_set_name(buf, project)
		local root
		cs.lsp_config.msbuild_project_tools_server.root_dir(buf, function(dir)
			root = dir
		end)
		t.expect(root).toBe(vim.fs.dirname(project))
		vim.api.nvim_buf_set_name(buf, vim.fn.tempname() .. ".xml")
		root = nil
		cs.lsp_config.msbuild_project_tools_server.root_dir(buf, function(dir)
			root = dir
		end)
		t.expect(root).toBe(nil)
		vim.api.nvim_buf_delete(buf, { force = true })
	end)

	t.it("starts OmniSharp in the detected project rather than the editor directory", function()
		local saved_start = vim.lsp.rpc.start
		local saved_resolve = require("fox.lsp.tooling").resolve_command
		local captured
		vim.lsp.rpc.start = function(cmd, dispatchers, options)
			captured = { cmd = cmd, dispatchers = dispatchers, options = options }
			return "rpc"
		end
		require("fox.lsp.tooling").resolve_command = function(cmd)
			return cmd
		end
		local errors = {}
		local dispatchers = {
			on_error = function(code, err)
				errors[#errors + 1] = { code, err }
			end,
		}
		local config = { root_dir = "/workspace/backend", cmd_env = { TEST = "1" }, detached = false }
		local ok, result = pcall(cs.lsp_config.omnisharp.cmd, dispatchers, config)
		vim.lsp.rpc.start = saved_start
		require("fox.lsp.tooling").resolve_command = saved_resolve
		assert(ok, result)
		t.expect(result).toBe("rpc")
		t.expect(captured.cmd[#captured.cmd - 1]).toBe("--source")
		t.expect(captured.cmd[#captured.cmd]).toBe(config.root_dir)
		t.expect(captured.options.cwd).toBe(config.root_dir)
		t.expect(captured.options.env).toBe(config.cmd_env)
		t.expect(captured.options.detached).toBe(false)
		local invalid = vim.lsp.rpc.client_errors.INVALID_SERVER_MESSAGE
		captured.dispatchers.on_error(invalid, vim.NIL)
		t.expect(#errors).toBe(0)
		captured.dispatchers.on_error(invalid, "malformed message")
		captured.dispatchers.on_error(vim.lsp.rpc.client_errors.READ_ERROR, vim.NIL)
		t.expect(#errors).toBe(2)
		t.expect(errors[1][2]).toBe("malformed message")
		t.expect(errors[2][2]).toBe(vim.NIL)
	end)
end)
