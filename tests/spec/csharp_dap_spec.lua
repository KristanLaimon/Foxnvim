local t = require("fox.lib.foxnvim.test")
local cs = require("fox.langs.csharp")

t.describe("C# debugger source paths", function()
	t.it.os("windows", "uses Windows paths for coreclr breakpoint requests", function()
		local dap = { adapters = {}, listeners = { before = { event_initialized = {} } } }
		cs.dap_setup(dap)
		local received
		local session = {
			config = { type = "coreclr" },
			request = function(_, command, args)
				received = { command = command, args = args }
			end,
		}
		dap.listeners.before.event_initialized.fox_coreclr_paths(session)
		session:request("setBreakpoints", { source = { path = "C:/project/Controllers/Index.cs" } })
		t.expect(received.args.source.path).toBe([[C:\project\Controllers\Index.cs]])
		session:request("source", { source = { path = "C:/project/Index.cs" } })
		t.expect(received.args.source.path).toBe("C:/project/Index.cs")
	end)
end)
