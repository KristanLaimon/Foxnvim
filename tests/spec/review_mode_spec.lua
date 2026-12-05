local t = require("fox.lib.foxnvim.test")

t.describe("Review mode notification", function()
	t.it("announces entry and keeps exit silent", function()
		local review = require("fox.review_mode")
		local saved_query, saved_notify, saved_render = package.loaded["fox.query"], vim.notify, review.render
		local messages = {}
		package.loaded["fox.query"] = nil
		vim.notify = function(message)
			messages[#messages + 1] = message
		end
		review.render = function() end
		local ok, err = pcall(function()
			review.toggle()
			t.expect(review.active).toBe(true)
			t.expect(#messages).toBe(1)
			t.expect(messages[1]).toContain("Review mode enabled")
			review.toggle()
			t.expect(review.active).toBe(false)
			t.expect(#messages).toBe(1)
		end)
		if review.active then
			review.disable()
		end
		review.render, vim.notify, package.loaded["fox.query"] = saved_render, saved_notify, saved_query
		assert(ok, err)
	end)
end)
