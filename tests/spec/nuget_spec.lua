local t = require("fox.lib.foxnvim.test")
local nuget = require("plugins.fox.tools.nuget")

t.describe("NuGet project references", function()
	t.it("reads common reference layouts, including centrally managed versions", function()
		local path = vim.fn.tempname() .. ".csproj"
		vim.fn.writefile({
			"<Project>",
			'<!-- <PackageReference Include="Ignored" Version="1" /> -->',
			'<PackageReference Include="Alpha" PrivateAssets="all" Version="1.0" />',
			"<PackageReference Include='Beta'><Version>2.0</Version></PackageReference>",
			'<PackageReference Include="Gamma" />',
			'<PackageReference Version="3.0" Include="Delta" />',
			"</Project>",
		}, path)
		local packages = nuget.parse_packages(path)
		vim.fn.delete(path)
		t.expect(#packages).toBe(4)
		t.expect(packages[1].name).toBe("Alpha")
		t.expect(packages[1].version).toBe("1.0")
		t.expect(packages[2].version).toBe("2.0")
		t.expect(packages[3].version).toBe("3.0")
		t.expect(packages[4].version).toBe("managed")
	end)

	t.it("surfaces errors after verbose dotnet output", function()
		local system, notify = vim.system, vim.notify
		local message, done
		vim.system = function(_, _, callback)
			callback({ code = 1, stdout = "info : restoring\nerror: package is incompatible\n", stderr = "" })
		end
		vim.notify = function(text, level)
			if level == vim.log.levels.ERROR then
				message = text
			end
		end
		local ok, err = pcall(function()
			nuget.run_dotnet({ "add", "project.csproj", "package", "Example" }, function(success)
				done = not success
			end)
			assert(vim.wait(1000, function()
				return done
			end))
			t.expect(message).toBe("error: package is incompatible")
		end)
		vim.system, vim.notify = system, notify
		assert(ok, err)
	end)
end)

t.describe("NuGet search", function()
	t.it("formats download counts compactly", function()
		t.expect(nuget.format_downloads(nil)).toBe("?")
		t.expect(nuget.format_downloads(999)).toBe("999")
		t.expect(nuget.format_downloads(100000)).toBe("100k")
		t.expect(nuget.format_downloads(1300000)).toBe("1.3M")
		t.expect(nuget.format_downloads(999950)).toBe("1M")
		t.expect(nuget.format_downloads(1200000000)).toBe("1.2B")
	end)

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
