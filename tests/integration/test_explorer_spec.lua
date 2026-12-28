local t = require("fox.lib.foxnvim.test")

t.describe("Test Explorer sidebar", function()
	t.it("scopes discovery, animates, and handles mouse actions", function()
		local dir = vim.fn.tempname()
		local root = dir .. "/solution"
		vim.fn.mkdir(root .. "/tests", "p")
		vim.fn.mkdir(dir .. "/unrelated", "p")
		vim.fn.writefile({ "<Solution />" }, root .. "/project.slnx")
		vim.fn.writefile({ "public class Tests {}" }, root .. "/tests/Test.cs")
		local project = { '<Project><PackageReference Include="xunit" /></Project>' }
		vim.fn.writefile(project, root .. "/tests/Tests.csproj")
		vim.fn.writefile(project, dir .. "/unrelated/Other.csproj")
		local channel = vim.fn.jobstart(
			{ vim.v.progpath, "--embed", "--headless", "-u", "NONE", "-i", "NONE" },
			{ rpc = true }
		)
		local function call(method, ...)
			return vim.rpcrequest(channel, method, ...)
		end
		local function lua(code, args)
			return call("nvim_exec_lua", code, args or {})
		end
		local function wait(code, args)
			assert(
				vim.wait(5000, function()
					return lua(code, args)
				end, 20),
				code
			)
		end
		local function click(row, col)
			local pos = lua("return vim.fn.win_screenpos(_G.test_state.win)")
			call("nvim_input_mouse", "left", "press", "", 0, pos[1] + row - 2, pos[2] + col - 2)
			call("nvim_input_mouse", "left", "release", "", 0, pos[1] + row - 2, pos[2] + col - 2)
		end
		local ok, err = xpcall(function()
			call("nvim_ui_attach", 100, 35, { rgb = true })
			lua(
				[[
				local config, parent, root = ...
				vim.opt.rtp:prepend(config)
				vim.o.mouse = 'a'
				vim.cmd.cd(parent)
				vim.cmd.edit(vim.fn.fnameescape(root .. '/tests/Test.cs'))
				_G.code_win = vim.api.nvim_get_current_win()
				vim.system = function(command, _, callback)
					_G.last_command = command
					_G.test_callback = callback
					return { kill = function() _G.test_killed = true end }
				end
				_G.explorer = require('plugins.fox.tools.test_explorer')
				explorer.open()
				_G.test_state = explorer.states[require('fox.core.path').normalize(root)]
			]],
				{ vim.fn.stdpath("config"), dir, root }
			)
			t.expect(lua("return test_state ~= nil and test_state.scan_cancel ~= nil")).toBe(true)
			wait("return test_state.job ~= nil")
			t.expect(lua("return #test_state.projects")).toBe(1)
			local before = lua(
				"return vim.api.nvim_buf_get_lines(test_state.buf, test_state.status_line - 1, test_state.status_line, false)[1]"
			)
			wait(
				"return vim.api.nvim_buf_get_lines(test_state.buf, test_state.status_line - 1, test_state.status_line, false)[1] ~= ...",
				{ before }
			)
			lua(
				"test_callback({code=0, stdout='The following Tests are available:\\n    A.B.Test\\n    CompleteDisplayName\\n', stderr=''})"
			)
			wait("return test_state.job == nil")
			local group_row =
				lua("for row,item in pairs(test_state.rows) do if item.group == 'Tests' then return row end end")
			assert(group_row, "test group was not rendered")
			lua("vim.api.nvim_set_current_win(code_win)")
			click(group_row, 5)
			wait("return test_state.projects[1].closed.Tests == false")
			t.expect(
				lua(
					"return table.concat(vim.api.nvim_buf_get_lines(test_state.buf, 0, -1, false), '\\n'):find('CompleteDisplayName', 1, true) ~= nil"
				)
			).toBe(true)
			lua("vim.api.nvim_set_current_win(code_win)")
			local selected_col = lua("return test_state.buttons[3][1].first")
			click(3, selected_col)
			wait("return test_state.job ~= nil and test_state.status:find('Running',1,true) ~= nil")
			t.expect(lua("return vim.tbl_contains(last_command, '--filter')")).toBe(true)
			local stop_col = lua("return test_state.buttons[2][3].first")
			click(2, stop_col)
			wait("return test_state.job == nil and _G.test_killed == true")
			lua("_G.test_killed = false")
			local button_col = lua("return test_state.buttons[2][1].first")
			click(2, button_col)
			wait("return test_state.job ~= nil and test_state.status:find('Running',1,true) ~= nil")
			click(2, stop_col)
			wait("return test_state.job == nil and _G.test_killed == true")
			t.expect(lua("return test_state.timer == nil and test_state.status")).toBe("Stopped")
		end, debug.traceback)
		pcall(vim.rpcrequest, channel, "nvim_command", "qa!")
		vim.fn.jobstop(channel)
		vim.fn.delete(dir, "rf")
		assert(ok, err)
	end)
end)
