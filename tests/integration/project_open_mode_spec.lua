local t = require("fox.lib.foxnvim.test")

t.describe("opening a project from the picker", function()
	for _, plain_enabled in ipairs({ false, true }) do
		t.it("opens Neo-tree in normal mode with plain editing " .. tostring(plain_enabled), function()
			local root = vim.fn.tempname()
			vim.fn.mkdir(root .. "/project", "p")
			local channel = vim.fn.jobstart({ vim.v.progpath, "--embed", "--headless", "-i", "NONE" }, { rpc = true })
			local function call(method, ...)
				return vim.rpcrequest(channel, method, ...)
			end
			local function lua(code, args)
				return call("nvim_exec_lua", code, args or {})
			end
			local function await(code)
				assert(
					vim.wait(5000, function()
						return lua(code)
					end, 10),
					code
				)
			end
			local ok, err = xpcall(function()
				call("nvim_ui_attach", 100, 40, { rgb = true })
				lua(
					[[
					local root, enabled = ...
					_G.test_project = root .. '/project'
					local plain = require('fox.core.plain_editing')
					plain.settings_file = root .. '/plain.json'
					if plain.enabled ~= enabled then assert(plain.toggle()) end
					local history = require('fox.projects.history')
					history.file = root .. '/history'
					assert(history.remember(test_project))
					require('fox.projects.favorites').load = function() return {} end
					local wsl = require('plugins.fox.tools.wsl')
					wsl.get_recent_projects = function() return {} end
					_G.AddOpenedFolder = function() end
					local pins = require('plugins.fox.ui.pinned_tabs')
					pins.load_pins = function() return {} end
					local envs = require('plugins.fox.tools.environments')
					envs.update_current_directory = function() end
					envs.stop_environment_lsps = function() end
					require('lazy').load({plugins={'fox_recent_projects'}})
					OpenRecentProjects()
				]],
					{ root, plain_enabled }
				)
				await("return vim.bo.filetype == 'TelescopePrompt'")
				await("return vim.fn.mode() == 'i'")
				call("nvim_input", "project")
				await("return require('telescope.actions.state').get_selected_entry() ~= nil")
				call("nvim_input", "<CR>")
				await("return vim.bo.filetype == 'neo-tree'")
				lua("vim.wait(300)")
				t.expect(lua("return vim.fn.mode() ")).toBe("n")
				lua([[
					vim.bo.modifiable = true
					vim.api.nvim_create_autocmd('ModeChanged', {
						pattern='*:i*', once=true,
						callback=function() _G.tree_entered_insert = vim.bo.filetype == 'neo-tree' end,
					})
				]])
				call("nvim_input", "i")
				await("return _G.tree_entered_insert and vim.fn.mode() == 'n'")
			end, debug.traceback)
			vim.fn.jobstop(channel)
			vim.fn.delete(root, "rf")
			assert(ok, err)
		end)
	end
end)

t.describe("starting Neovim with a project directory", function()
	for _, plain_enabled in ipairs({ false, true }) do
		t.it("opens Neo-tree in normal mode with plain editing " .. tostring(plain_enabled), function()
			local root = vim.fn.tempname()
			vim.fn.mkdir(root, "p")
			vim.fn.writefile({ vim.json.encode({ enabled = plain_enabled }) }, root .. "/plain.json")
			local setup = string.format(
				"lua vim.opt.rtp:prepend(%q); require('fox.core.plain_editing').settings_file = %q",
				vim.fn.stdpath("config"),
				root .. "/plain.json"
			)
			local channel = vim.fn.jobstart(
				{ vim.v.progpath, "--embed", "--headless", "-i", "NONE", "--cmd", setup, root },
				{ rpc = true }
			)
			local function call(method, ...)
				return vim.rpcrequest(channel, method, ...)
			end
			local ok, err = xpcall(function()
				call("nvim_ui_attach", 100, 40, { rgb = true })
				assert(
					vim.wait(5000, function()
						return call("nvim_exec_lua", "return vim.bo.filetype == 'neo-tree'", {})
					end, 10),
					"Neo-tree did not open"
				)
				call("nvim_exec_lua", "vim.wait(300)", {})
				t.expect(call("nvim_get_mode").mode).toBe("n")
			end, debug.traceback)
			vim.fn.jobstop(channel)
			vim.fn.delete(root, "rf")
			assert(ok, err)
		end)
	end
end)
