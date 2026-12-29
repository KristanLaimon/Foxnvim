local t = require("fox.lib.foxnvim.test")
local envs = require("plugins.fox.tools.environments")
local DesktopEnvironment = require("fox.core.desktop_environment")

t.describe("desktop environment restoration", function()
	t.it("preserves native layouts, terminal focus and transient window callbacks across repeated switches", function()
		local api = vim.api
		local cwd = vim.fn.getcwd()
		local saved_envs, saved_slot = _G._fox_environments, _G._fox_active_env_slot
		local saved_terms, saved_selected = _G._fox_terminals, _G._fox_selected_terminal
		local original_tab = api.nvim_get_current_tabpage()
		local original_tabs = api.nvim_list_tabpages()
		local buffers = {}
		local function buffer()
			local buf = api.nvim_create_buf(false, true)
			buffers[#buffers + 1] = buf
			return buf
		end

		local ok, err = pcall(function()
			local original = DesktopEnvironment.new()
			for _, tab in ipairs(original_tabs) do
				original.tabs[tab] = true
			end
			_G._fox_environments = { [9] = { slot = 9, desktop = original, cwd = cwd } }
			_G._fox_active_env_slot, _G._fox_terminals = 1, {}
			vim.cmd.tabnew()
			local editor = api.nvim_get_current_win()
			local first = envs.create_environment(1, cwd, "First", false)
			local second = envs.create_environment(2, cwd, "Second", false)
			envs.create_environment(3, cwd, "Third", false)
			vim.cmd.tabnew()
			local extra_tab = api.nvim_get_current_tabpage()
			api.nvim_set_current_win(editor)
			local terminal = buffer()
			vim.b[terminal].fox_is_multi_term = true
			local split = api.nvim_open_win(terminal, true, { split = "below", height = 4 })
			_G._fox_terminals[4], _G._fox_selected_terminal = { buf = terminal, win = split }, 4

			local prompt = buffer()
			vim.bo[prompt].bufhidden = "wipe"
			local float = api.nvim_open_win(prompt, true, {
				relative = "win",
				win = split,
				row = 0,
				col = 2,
				width = 16,
				height = 3,
			})
			api.nvim_buf_set_lines(prompt, 0, -1, false, { "unsent input" })
			api.nvim_win_set_cursor(float, { 1, 4 })
			local fired = false
			api.nvim_create_autocmd("WinLeave", {
				buffer = prompt,
				callback = function()
					fired = true
				end,
			})
			local layout, config = vim.fn.winlayout(), api.nvim_win_get_config(float)
			t.expect(envs.switch_environment(2)).toBe(true)
			t.expect(_G._fox_selected_terminal).toBe(1)
			t.expect(vim.fn.bufwinid(terminal)).toBe(-1)

			local other = api.nvim_open_win(buffer(), true, {
				relative = "editor",
				row = 1,
				col = 1,
				width = 12,
				height = 2,
			})
			for _ = 1, 3 do
				t.expect(envs.switch_environment(3)).toBe(true)
				t.expect(envs.switch_environment(1)).toBe(true)
				t.expect(vim.fn.winlayout()).toEqual(layout)
				t.expect(api.nvim_get_current_win()).toBe(float)
				t.expect(api.nvim_win_get_config(float)).toEqual(config)
				t.expect(api.nvim_win_get_cursor(float)).toEqual({ 1, 4 })
				t.expect(api.nvim_buf_get_lines(prompt, 0, -1, false)).toEqual({ "unsent input" })
				t.expect(api.nvim_win_get_height(split)).toBe(4)
				t.expect(_G._fox_terminals[4].win).toBe(split)
				t.expect(_G._fox_selected_terminal).toBe(4)
				t.expect(fired).toBe(false)
				t.expect(envs.switch_environment(2)).toBe(true)
				t.expect(api.nvim_get_current_win()).toBe(other)
			end
			api.nvim_win_close(other, true)
			t.expect(envs.switch_environment(1)).toBe(true)
			t.expect(first.desktop.focus).toBe(float)
			t.expect(first.desktop.tabs[extra_tab]).toBe(true)
			t.expect(envs.switch_environment(2)).toBe(true)
			t.expect(api.nvim_win_is_valid(other)).toBe(false)
			t.expect(second.desktop.focus).toBe(api.nvim_get_current_win())
			t.expect(api.nvim_win_is_valid(editor)).toBe(true)

			local confirm = vim.fn.confirm
			vim.fn.confirm = function()
				return 1
			end
			local closed, close_err = pcall(envs.close_environment, 1)
			vim.fn.confirm = confirm
			assert(closed, close_err)
			t.expect(api.nvim_win_is_valid(editor)).toBe(false)
			t.expect(api.nvim_win_is_valid(float)).toBe(false)
			t.expect(api.nvim_tabpage_is_valid(extra_tab)).toBe(false)
			t.expect(envs.get_active_slot()).toBe(2)
		end)

		_G._fox_environments, _G._fox_active_env_slot = saved_envs, saved_slot
		_G._fox_terminals, _G._fox_selected_terminal = saved_terms, saved_selected
		api.nvim_set_current_tabpage(original_tab)
		for _, tab in ipairs(api.nvim_list_tabpages()) do
			if not vim.tbl_contains(original_tabs, tab) then
				vim.cmd.tabclose({ range = { api.nvim_tabpage_get_number(tab) }, bang = true })
			end
		end
		for _, buf in ipairs(buffers) do
			if api.nvim_buf_is_valid(buf) then
				api.nvim_buf_delete(buf, { force = true })
			end
		end
		api.nvim_set_current_dir(cwd)
		assert(ok, err)
	end)
end)
