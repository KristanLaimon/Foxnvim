local t = require("fox.lib.foxnvim.test")
local completion = require("fox.langs.csharp.msbuild_completion")

t.describe("MSBuild tag completion", function()
	t.it("replaces the whole partial tag without changing other servers' edits", function()
		local saved = vim.lsp.get_client_by_id
		vim.lsp.get_client_by_id = function(id)
			return { name = id == 1 and "msbuild_project_tools_server" or "other", offset_encoding = "utf-16" }
		end
		local function item(id)
			return {
				client_id = id,
				textEdit = {
					newText = "<DebugType>$0</DebugType>",
					range = { start = { line = 0, character = 6 }, ["end"] = { line = 0, character = 6 } },
				},
			}
		end
		local items = { item(1), item(2) }
		completion.fix_edits({ line = "é <Deb", cursor = { 1, 7 } }, items)
		vim.lsp.get_client_by_id = saved
		t.expect(items[1].textEdit.range.start.character).toBe(2)
		t.expect(items[2].textEdit.range.start.character).toBe(6)
	end)

	t.it("offers bare names according to their XML parent, excluding comments and values", function()
		local saved = vim.fn.readfile
		vim.fn.readfile = function(path)
			if path:match("properties%.json$") then
				return { '{"DebugType":{"description":"debug format"}}' }
			end
			return { '{"PackageReference":{"description":"package"}}' }
		end
		local buf = vim.api.nvim_create_buf(false, true)
		local function complete(lines)
			vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
			local line = lines[#lines]
			local result
			completion.new():get_completions({ bufnr = buf, line = line, cursor = { #lines, #line } }, function(value)
				result = value
			end)
			return result.items
		end
		local properties = complete({ '<Project Sdk="X">', '  <PropertyGroup Condition="x > y">', "    Deb" })
		t.expect(properties[1].label).toBe("DebugType")
		t.expect(properties[1].textEdit.newText).toBe("<DebugType>$0</DebugType>")
		t.expect(properties[1].textEdit.range.start.character).toBe(4)
		local entries = complete({ "<Project>", "<ItemGroup>", "  Pac" })
		t.expect(entries[1].label).toBe("PackageReference")
		t.expect(#complete({ "<Project>", "<PropertyGroup>", "<DebugType>", "  Deb" })).toBe(0)
		t.expect(#complete({ "<Project>", "<!-- <PropertyGroup>", "  Deb" })).toBe(0)
		vim.api.nvim_buf_delete(buf, { force = true })
		vim.fn.readfile = saved
	end)

	t.it("completes item attributes and copy modes across multiple lines", function()
		local buf = vim.api.nvim_create_buf(false, true)
		local function complete(lines)
			vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
			local line, result = lines[#lines], nil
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
		local update = find(complete({ "<Project>", "<ItemGroup>", "<None Up" }), "Update")
		t.expect(update.textEdit.newText).toBe('Update="$1"$0')
		t.expect(update.textEdit.range.start.character).toBe(6)
		local lines = { "<Project>", "<ItemGroup>", '<None Update="Assets/**/*"', "  CopyToOut" }
		local output = find(complete(lines), "CopyToOutputDirectory")
		t.expect(output.textEdit.newText).toBe('CopyToOutputDirectory="$1"$0')
		t.expect(find(complete(lines), "CopyToPublishDirectory") ~= nil).toBe(true)
		t.expect(find(complete(lines), "Update")).toBeNil()
		lines[4] = '  CopyToOutputDirectory="Pres'
		local value = find(complete(lines), "PreserveNewest")
		t.expect(value.textEdit.newText).toBe("PreserveNewest")
		t.expect(value.textEdit.range.start.character).toBe(#lines[4] - 4)
		lines[4] = "  CopyToPublishDirectory='If"
		t.expect(find(complete(lines), "IfDifferent") ~= nil).toBe(true)
		lines[4] = '  Update="Assets/'
		t.expect(#complete(lines)).toBe(0)
		t.expect(#complete({ "<Project>", "<!-- <ItemGroup>", "<None Cop" })).toBe(0)
		vim.api.nvim_buf_delete(buf, { force = true })
	end)
end)
