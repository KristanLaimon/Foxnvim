local t = require("fox.lib.foxnvim.test")
local nuget = require("plugins.fox.tools.nuget")

t.describe("NuGet search", function()
	t.it("passes the query as data and handles responses and failures", function()
		local original = vim.system
		local command, complete
		vim.system = function(args, _, callback)
			command, complete = args, callback
		end
		local ok, err = pcall(function()
			local packages, failure
			nuget.search_packages("a & b", function(result, search_error)
				packages, failure = result, search_error
			end)
			t.expect(command[9]).toBe("q=a & b")
			complete({ code = 0, stdout = '{"data":[{"id":"Example","version":"1.0"}]}' })
			assert(vim.wait(1000, function()
				return packages ~= nil
			end))
			t.expect(packages[1].id).toBe("Example")
			nuget.search_packages("invalid", function(_, search_error)
				failure = search_error
			end)
			complete({ code = 0, stdout = "invalid" })
			assert(vim.wait(1000, function()
				return failure ~= nil
			end))
			t.expect(failure).toBe("Invalid response from NuGet.org")
			failure = nil
			nuget.search_packages("offline", function(_, search_error)
				failure = search_error
			end)
			complete({ code = 1, stderr = "offline" })
			assert(vim.wait(1000, function()
				return failure ~= nil
			end))
			t.expect(failure).toBe("offline")
		end)
		vim.system = original
		assert(ok, err)
	end)
end)
