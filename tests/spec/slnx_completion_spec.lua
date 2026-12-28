local t = require("fox.lib.foxnvim.test")
local completion = require("fox.langs.csharp.slnx_completion")

t.describe("solution XML completion", function()
	t.it("offers contextual tags, attributes and local project paths", function()
		local root = vim.fn.tempname()
		vim.fn.mkdir(root .. "/App", "p")
		vim.fn.writefile({}, root .. "/App/App.csproj")
		vim.fn.writefile({}, root .. "/Root.csproj")
		local cwd = vim.fn.getcwd()
		vim.cmd.cd(vim.fn.fnameescape(root))
		local buf = vim.api.nvim_create_buf(false, true)
		vim.api.nvim_buf_set_name(buf, root .. "/App.slnx")
		local function complete(lines)
			vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
			local result
			local line = lines[#lines]
			completion.new():get_completions({ bufnr = buf, line = line, cursor = { #lines, #line } }, function(value)
				result = value.items
			end)
			return result
		end
		local function find(items, label)
			for _, item in ipairs(items) do
				if item.label == label then
					return item
				end
			end
		end
		local folder_project = find(complete({ "<Solution>", "  App" }), "App/App.csproj")
		t.expect(folder_project.textEdit.newText).toBe('<Project Path="App/App.csproj" />')
		local root_project = find(complete({ "<Solution>", "  <Roo" }), "Root.csproj")
		t.expect(root_project.textEdit.newText).toBe('<Project Path="Root.csproj" />')
		local project = find(complete({ "<Solution>", "  <Pro" }), "Project")
		t.expect(project.textEdit.newText).toBe('<Project Path="$1">$0</Project>')
		t.expect(project.textEdit.range.start.character).toBe(2)
		t.expect(find(complete({ "<Solution>", "<Configurations>", "  Bui" }), "BuildType") ~= nil).toBe(true)
		t.expect(find(complete({ "<Solution>", "<Project Pa" }), "Path") ~= nil).toBe(true)
		local path = find(complete({ "<Solution>", '<Project Path="App/' }), "App/App.csproj")
		t.expect(path.textEdit.newText).toBe("App/App.csproj")
		vim.api.nvim_buf_set_name(buf, root .. "/Nested/Workspace.slnx")
		t.expect(find(complete({ "<Solution>", '<Project Path="' }), "../App/App.csproj") ~= nil).toBe(true)
		t.expect(#complete({ "<Solution>", "<!--", "  Pro" })).toBe(0)
		vim.api.nvim_buf_delete(buf, { force = true })
		vim.cmd.cd(vim.fn.fnameescape(cwd))
		vim.fn.delete(root, "rf")
	end)
end)
