local t = require("fox.lib.foxnvim.test")
local adapter = require("fox.langs.csharp.xunit")

t.describe("xUnit Test Explorer adapter", function()
	t.it("discovers individual theory cases and recognizes unsupported output", function()
		local names, found =
			adapter.parse_discovery("build\nThe following Tests are available:\n    A.B.Test\n    A.B.Theory(n: 1)\n")
		t.expect(found).toBe(true)
		t.expect(#names).toBe(2)
		t.expect(names[2]).toBe("A.B.Theory(n: 1)")
		local _, unsupported = adapter.parse_discovery("different runner output")
		t.expect(unsupported).toBe(false)
	end)

	t.it("reads TRX outcomes, XML entities, and failure details", function()
		local xml = [[<Results><UnitTestResult testName="A.B.Pass" outcome="Passed" />
<UnitTestResult testName="A.B.Theory(n: 2)" outcome="Failed" duration="00:00:01"><Output><ErrorInfo><Message>Expected &lt;1&gt;&#xA;actual &amp; 2</Message><StackTrace>file.cs:4</StackTrace></ErrorInfo></Output></UnitTestResult></Results>]]
		local results = adapter.parse_results(xml)
		t.expect(results["A.B.Pass"].outcome).toBe("Passed")
		t.expect(results["A.B.Theory(n: 2)"].message).toBe("Expected <1>\nactual & 2")
		t.expect(results["A.B.Theory(n: 2)"].stack).toBe("file.cs:4")
		local invalid = adapter.parse_results('<UnitTestResult testName="x" outcome="Passed">')
		t.expect(invalid).toBe(nil)
	end)

	t.it("selects a theory by its method rather than an unfilterable display name", function()
		local cmd = adapter.run_command({ path = "tests.csproj" }, { "A.B.Theory(n: 1)", "A.B.Theory(n: 2)" }, "results")
		t.expect(cmd[#cmd]).toBe("FullyQualifiedName=A.B.Theory")
	end)

	t.it("uses the working directory when opening from an unnamed buffer", function()
		local explorer = require("plugins.fox.tools.test_explorer")
		local cwd, dir, previous = vim.fn.getcwd(), vim.fn.tempname(), vim.api.nvim_get_current_buf()
		vim.fn.mkdir(dir, "p")
		vim.cmd.cd(dir)
		local buf = vim.api.nvim_create_buf(false, true)
		vim.api.nvim_set_current_buf(buf)
		local ok, err = pcall(explorer.open)
		local opened = explorer.states[require("fox.core.path").normalize(vim.fn.getcwd())]
		if opened and opened.win and vim.api.nvim_win_is_valid(opened.win) then
			vim.api.nvim_feedkeys("x", "x", false)
			vim.api.nvim_win_close(opened.win, true)
		end
		vim.api.nvim_set_current_buf(previous)
		vim.cmd.cd(cwd)
		vim.fn.delete(dir, "rf")
		t.expect(ok).toBe(true)
		t.expect(err).toBe(nil)
		t.expect(opened ~= nil).toBe(true)
	end)

	t.it("finds only projects beneath the selected root without blocking the caller", function()
		local dir = vim.fn.tempname()
		local root = dir .. "/workspace"
		vim.fn.mkdir(root .. "/tests/nested", "p")
		vim.fn.mkdir(dir .. "/unrelated", "p")
		vim.fn.mkdir(root .. "/tests/obj", "p")
		local csproj = { '<Project><PackageReference Include="xunit" /></Project>' }
		vim.fn.writefile(csproj, root .. "/tests/nested/inside.csproj")
		vim.fn.writefile(csproj, root .. "/tests/obj/generated.csproj")
		vim.fn.writefile(csproj, dir .. "/unrelated/outside.csproj")
		local found
		local cancel = adapter.projects(root, function(projects)
			found = projects
		end)
		t.expect(found).toBe(nil)
		local completed = vim.wait(3000, function()
			return found ~= nil
		end)
		cancel()
		vim.fn.delete(dir, "rf")
		t.expect(completed).toBe(true)
		t.expect(#found).toBe(1)
		t.expect(found[1].name).toBe("inside")
	end)

	t.it("does not report results after a scan is cancelled", function()
		local dir = vim.fn.tempname()
		vim.fn.mkdir(dir, "p")
		local called = false
		local cancel = adapter.projects(dir, function()
			called = true
		end)
		cancel()
		local finished = false
		vim.defer_fn(function()
			finished = true
		end, 50)
		local completed = vim.wait(3000, function()
			return finished
		end, 10)
		vim.fn.delete(dir, "rf")
		t.expect(completed).toBe(true)
		t.expect(called).toBe(false)
	end)
end)
