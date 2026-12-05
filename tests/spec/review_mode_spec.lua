local t = require("fox.lib.foxnvim.test")
local describe, it, expect = t.describe, t.it, t.expect
local review = require("plugins.fox.git.review")

describe("review session navigation", function()
	it("moves across files in order and wraps in both directions", function()
		local root = vim.fn.tempname()
		vim.fn.mkdir(root, "p")
		vim.fn.writefile({ "a", "b" }, root .. "/a.lua")
		vim.fn.writefile({ "c", "d" }, root .. "/b.lua")
		local saved = vim.deepcopy(review.annotations)
		vim.cmd("tabnew " .. vim.fn.fnameescape(root .. "/a.lua"))
		for i = #review.annotations, 1, -1 do
			table.remove(review.annotations, i)
		end
		vim.list_extend(review.annotations, { { file = "b.lua", line = 2 }, { file = "a.lua", line = 1 } })
		local ok, err = pcall(function()
			review.jump_session_annotation("a.lua", root, 1)
			expect(vim.fn.expand("%:t")).toBe("b.lua")
			expect(vim.api.nvim_win_get_cursor(0)[1]).toBe(2)
			review.jump_session_annotation("b.lua", root, 1)
			expect(vim.fn.expand("%:t")).toBe("a.lua")
			review.jump_session_annotation("a.lua", root, -1)
			expect(vim.fn.expand("%:t")).toBe("b.lua")
		end)
		for i = #review.annotations, 1, -1 do
			table.remove(review.annotations, i)
		end
		vim.list_extend(review.annotations, saved)
		vim.cmd("tabclose!")
		vim.fn.delete(root, "rf")
		assert(ok, err)
	end)
end)
