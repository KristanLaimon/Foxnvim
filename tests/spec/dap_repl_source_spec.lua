local t = require("fox.lib.foxnvim.test")
local source = require("fox.lsp.dap_repl_source").new()

t.describe("debug REPL completion", function()
	local old_dap, old_types
	t.beforeEach(function()
		old_dap, old_types = package.loaded.dap, package.loaded["blink.cmp.types"]
		package.loaded["blink.cmp.types"] = { CompletionItemKind = { Variable = 6 } }
	end)
	t.afterEach(function()
		package.loaded.dap, package.loaded["blink.cmp.types"] = old_dap, old_types
	end)

	t.it("completes object members for adapters without completion requests", function()
		local requests, result = {}, nil
		local session = { current_frame = { id = 7 }, capabilities = {} }
		function session.request(_, command, args, callback)
			requests[#requests + 1] = { command = command, args = args }
			if command == "evaluate" then
				callback(nil, { variablesReference = 12 })
			else
				callback(nil, { variables = { { name = "Name", value = "Fox" } } })
			end
		end
		package.loaded.dap = {
			session = function()
				return session
			end,
		}
		source:get_completions({ line = "dap> person.Na", cursor = { 1, 14 } }, function(value)
			result = value
		end)
		vim.wait(100, function()
			return result ~= nil
		end)
		t.expect(requests[1].args.expression).toBe("person")
		t.expect(requests[2].args.variablesReference).toBe(12)
		t.expect(result.items[1].label).toBe("Name")
	end)
end)
