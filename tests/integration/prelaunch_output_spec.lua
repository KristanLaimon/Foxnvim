local t = require("fox.lib.foxnvim.test")
local tasks = require("plugins.fox.dev.tasks")

t.describe("pre-launch output", function()
	t.it("closes successful output while preserving it in its task slot", function()
		local previous = vim.api.nvim_get_current_buf()
		local scratch = vim.api.nvim_create_buf(false, true)
		vim.api.nvim_set_current_buf(scratch)
		local code
		tasks.run_custom_command("echo fox-prelaunch-check", nil, function(result)
			code = result
		end, "Fox prelaunch check", { close_on_success = true })
		t.expect(vim.wait(10000, function()
			return code ~= nil
		end, 20)).toBe(true)
		t.expect(code).toBe(0)
		local slot = tasks.slots[tasks.last_slot]
		t.expect(slot.win).toBeNil()
		t.expect(vim.api.nvim_buf_is_valid(slot.buf)).toBe(true)
		vim.api.nvim_set_current_buf(previous)
		vim.api.nvim_buf_delete(scratch, { force = true })
	end)
end)
