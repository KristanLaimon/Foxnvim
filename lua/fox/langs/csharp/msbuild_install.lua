local M = { id = "msbuild-project-tools", label = "MSBuild Project Tools" }
local archive_url =
	"https://open-vsx.org/api/tintoy/msbuild-project-tools/0.6.5/file/tintoy.msbuild-project-tools-0.6.5.vsix"
local archive_sha256 = "9360ce7375fc14eed034fe959e2fe2f059da3649b86ac219b0534eed9a606c2e"

local function destination()
	return vim.fn.stdpath("data") .. "/msbuild-project-tools"
end

function M.installed()
	return vim.fn.filereadable(destination() .. "/MSBuildProjectTools.LanguageServer.Host.dll") == 1
end

function M.install(on_change)
	local data = vim.fn.stdpath("data")
	local target = destination()
	if vim.uv.fs_stat(target) then
		error("The existing MSBuild Project Tools directory is incomplete; move it before installing: " .. target)
	end
	local host = vim.env.DOTNET_ROOT
		and vim.fs.joinpath(vim.env.DOTNET_ROOT, vim.fn.has("win32") == 1 and "dotnet.exe" or "dotnet")
	if not host or vim.fn.executable(host) ~= 1 then
		host = vim.fn.exepath("dotnet")
	end
	if host == "" or vim.fn.executable("curl") ~= 1 then
		error("Installing MSBuild Project Tools requires dotnet and curl on PATH")
	end
	local extractor = vim.fn.has("win32") == 1 and "tar" or "unzip"
	if vim.fn.executable(extractor) ~= 1 then
		error("Installing MSBuild Project Tools requires " .. extractor .. " on PATH")
	end
	vim.fn.mkdir(data, "p")
	local temp, temp_err = vim.uv.fs_mkdtemp(data .. "/.msbuild-project-tools-XXXXXX")
	if not temp then
		error(temp_err)
	end
	local archive = temp .. "/server.zip"
	local source = temp .. "/extension/language-server"
	local function finish(err)
		vim.fn.delete(temp, "rf")
		vim.notify(
			err or "MSBuild Project Tools installed. Restart Neovim to enable it.",
			err and vim.log.levels.ERROR or vim.log.levels.INFO,
			{ title = "Language Manager" }
		)
		if on_change then
			on_change()
		end
	end
	local function run(cmd, done)
		local ok, err = pcall(
			vim.system,
			cmd,
			{ text = true },
			vim.schedule_wrap(function(result)
				if result.code ~= 0 then
					local message = vim.trim(result.stderr or "")
					finish("MSBuild Project Tools: " .. (message ~= "" and message or "command failed"))
				else
					local success, failure = pcall(done, result.stdout or "")
					if not success then
						finish("MSBuild Project Tools: " .. tostring(failure))
					end
				end
			end)
		)
		if not ok then
			finish("MSBuild Project Tools: " .. tostring(err))
		end
	end
	run({ "curl", "-fLsS", "-o", archive, archive_url }, function()
		assert(vim.fn.sha256(vim.fn.readblob(archive)) == archive_sha256, "download checksum mismatch")
		local cmd = extractor == "tar" and { extractor, "-xf", archive, "-C", temp }
			or { extractor, "-q", archive, "extension/language-server/*", "-d", temp }
		run(cmd, function()
			assert(
				vim.fn.filereadable(source .. "/MSBuildProjectTools.LanguageServer.Host.dll") == 1,
				"server missing from archive"
			)
			run({ host, "--version" }, function(output)
				local version = vim.trim(output)
				run({ host, "--list-sdks" }, function(sdks)
					local sdk_root
					for line in sdks:gmatch("[^\r\n]+") do
						local name, root = line:match("^([^%s]+)%s+%[(.+)%]")
						if name == version then
							sdk_root = root
							break
						end
					end
					assert(sdk_root, "cannot locate the selected .NET SDK " .. version)
					local assembly = vim.fs.joinpath(sdk_root, version, "NuGet.Frameworks.dll")
					local copied, copy_err = vim.uv.fs_copyfile(assembly, source .. "/NuGet.Frameworks.dll")
					assert(copied, "cannot copy the SDK's NuGet.Frameworks.dll: " .. tostring(copy_err))
					assert(not vim.uv.fs_stat(target), "installation directory appeared while installing")
					local moved, move_err = vim.uv.fs_rename(source, target)
					assert(moved, "cannot install server: " .. tostring(move_err))
					finish()
				end)
			end)
		end)
	end)
end

function M.uninstall(on_change)
	if vim.fn.delete(destination(), "rf") ~= 0 then
		error("Could not remove " .. destination())
	end
	if on_change then
		on_change()
	end
end

return M
