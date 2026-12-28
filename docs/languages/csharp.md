# 🎯 C# / .NET / Blazor Development Suite

[← Back to Wiki Index](../index.md) | [← Back to Languages Overview](../languages.md)

FoxVim provides a full **C#**, **.NET**, and **Blazor** development environment, supporting solution files (`.sln`), project files (`.csproj`), NuGet package management, formatting with CSharpier, and debugging via `netcoredbg`.

---

## 🛠️ Toolchain Summary

| Feature | Tool / Package | Details |
| :--- | :--- | :--- |
| **Language Server (LSP)** | `omnisharp`, MSBuild Project Tools | `omnisharp` for C# source files; optional MSBuild Project Tools for project files |
| **Metadata & Decompilation** | Local `fox.langs.csharp.navigation` | Safe "Go to Definition" into external BCL/NuGet assemblies without UI freeze |
| **Formatters (Conform)** | `csharpier` | Code formatting for `.cs` files |
| **Treesitter Parsers** | `c_sharp` | Syntax highlighting for C# and Razor/Blazor constructs |
| **Autocompletion** | `blink.cmp` | IntelliSense completion, Roslyn analyzers, and auto-imports |
| **Debug Adapter (DAP)** | `netcoredbg` (`coreclr`) | Debug adapter for .NET Core / .NET 8/9, Blazor Server, and CLI apps |
| **Project Utilities** | `dotnet_creator`, `nuget` | Interactive project template creator and NuGet package search |

---

## MSBuild project IntelliSense

`.csproj`, `.fsproj`, `.vbproj`, `.props`, `.targets` and `.tasks` use the
[MSBuild Project Tools language server](https://github.com/tintoy/msbuild-project-tools-server).
It offers project-aware completions, property descriptions and NuGet references.
Typing an opening tag suggests elements appropriate to its parent, such as
property groups inside `Project` and properties inside `PropertyGroup`.
You can also type a bare name such as `Deb` inside a `Project`, `PropertyGroup`,
or `ItemGroup` and accept a complete tag from the MSBuild catalog. Inside an item, completion also suggests attributes and metadata, including `Update`, `CopyToOutputDirectory` and `CopyToPublishDirectory`, with copy mode values such as `PreserveNewest`.
Press `Ctrl-Space` to open completion and again to show its documentation; use
`K` on an existing element for hover information. Documentation and examples
depend on the server's metadata; custom properties and some SDK properties may
have no description. The server also documents limitations for dynamic items.

In `:LanguageManager`, expand **C# / .NET**, select **MSBuild Project Tools**,
and press `i`. The installer downloads the verified 0.6.5
[MSBuild Project Tools VSIX](https://open-vsx.org/extension/tintoy/msbuild-project-tools),
checks its SHA-256 checksum, and installs its server to
`stdpath('data')/msbuild-project-tools`. It requires the .NET SDK and `curl`,
plus `tar` on Windows or `unzip` on other platforms. Restart Neovim after
installation; `:LspInfo` should show `msbuild_project_tools_server` on a project file.
The server's `NuGet.Frameworks.dll` comes from the SDK selected at installation
to avoid an MSBuild assembly version mismatch. Projects selecting a different SDK
with `global.json` may need a matching assembly. The manager leaves an existing
server installation untouched; uninstalling this component removes its directory,
including any locally customized help files.
Project files retain the `xml` filetype and XML highlighting even without the
server. When `DOTNET_ROOT` points to a .NET installation, the server uses its
`dotnet` host for both startup and SDK discovery; otherwise it uses `dotnet` on
`PATH`. It starts in the project file's directory so SDK selection respects
that directory's `global.json`.

To add Microsoft's documented SDK properties, descriptions and available XML
examples to the server's local catalog, download the
[SDK reference Markdown](https://github.com/dotnet/docs/blob/main/docs/core/project-sdk/msbuild-props.md)
and run the following from the FoxVim directory (replace both paths):

```sh
python tools/update_msbuild_help.py path/to/language-server/help/properties.json path/to/msbuild-props.md path/to/updated-properties.json
```

Replace the server's `help/properties.json` with the generated file and restart
Neovim. The merger preserves existing server entries and adds `net8.0`,
`net9.0`, `net10.0` and `net11.0` framework choices. Installing or updating the
server may replace this catalog. The descriptions and examples are adapted from
[Microsoft's .NET documentation](https://github.com/dotnet/docs), licensed under
[CC BY 4.0](https://github.com/dotnet/docs/blob/main/LICENSE). The SDK reference
itself does not cover every MSBuild property; examples are included only where
the reference provides them. A compatible SDK is still required to build each
target framework.

For example, `<PublishSingleFile>true</PublishSingleFile>` enables single-file
publishing. See Microsoft's [.NET SDK property reference](https://learn.microsoft.com/en-us/dotnet/core/project-sdk/msbuild-props)
and [MSBuild property reference](https://learn.microsoft.com/en-us/visualstudio/msbuild/common-msbuild-project-properties)
for detailed descriptions and examples.

---

## 🧰 Ex Commands & Command Palette Actions

* `:TestExplorer` – Discover and run xUnit tests in the sidebar; see [Test Explorer](../test-explorer.md).

Accessible via **Command Palette** (`<C-S-p>` / `:CommandPalette`):

* `:CsharpNewType` – Reopen the type template popup for the current empty `.cs` buffer. See [file creation templates](../file-templates.md) to add menu choices.
* `:DotnetNew` – Interactive `.NET` project creator (`dotnet new` template picker).
* `:NugetManager` – Open NuGet package manager to search and add package references to `.csproj`.
* `:FormatDocument` – Format active `.cs` file using CSharpier or LSP fallback.
* `:LanguageManager` – Install or uninstall the C# / .NET language bundle.

---

## C# projects inside a larger workspace

OmniSharp uses the classic `.sln` root when present, otherwise the nearest
`.csproj` directory (including projects under a `.slnx` workspace). The launcher
passes this root through `--source` and uses it as its working directory, so opening
Neovim at the repository root does not make it scan unrelated sibling folders.
Restart Neovim after changing the C# launcher configuration.

## New C# files

Creating a `.cs` file through Neo-tree, the desktop file explorer, or `:edit NewType.cs`
opens a floating template menu. Opening an empty `.cs` file created by another tool
also offers the menu once per buffer. Choose with `j`/`k` or the arrow keys and press Enter.
Escape cancels; `:CsharpNewType` (also in the Command Palette) opens it again.

Templates include class, interface, record, struct, record struct, enum, static class,
abstract class, sealed class, delegate, and an empty file. Every generated type uses
explicit `internal` access and takes its name from the filename. Records require
C# 9+, and record structs require C# 10+.

The nearest ancestor `.csproj` supplies `RootNamespace`, falling back to the project
filename. Subfolders become namespace segments. For example, `Models/Customer.cs`
in a project with `RootNamespace` set to `Acme.App` produces:

```csharp
namespace Acme.App.Models;

internal class Customer
{
}
```

Templates use file-scoped namespaces. Without a
project or a nearby C# namespace declaration, the type is created in the global namespace. Keywords are escaped with
`@`; punctuation and non-ASCII characters in generated identifiers become `_`.
Namespace detection reads a literal `RootNamespace` and expands
`$(MSBuildProjectName)`; it does not evaluate imported properties, conditions, or
`Directory.Build.props`. With multiple projects in one folder, the first discovered
project is used. Adjust the generated namespace for those layouts.

The template is inserted into the buffer; save it normally. Existing content and
edits made while the menu is open are preserved. Creating a file with an existing
name reports an error without overwriting it.

---

## 🐞 Debugger Profiles (`<F5>`)

1. **`🎯 Launch .NET Assembly DLL (C#)`**: Auto-detects or prompts for compiled `.dll` inside `bin/Debug/net8.0/` or `net9.0/`.
2. **`🌐 Launch & Debug Blazor Server App`**: Launches Blazor Server application DLL with `ASPNETCORE_ENVIRONMENT=Development`.
3. **`🔌 Attach to Running .NET / Blazor Process`**: Pick running `dotnet` process ID to attach `netcoredbg`.

### Solution XML completion

In `.slnx` files, completion suggests solution elements and their attributes. Type a project or folder name inside `Solution` or `Folder` to insert a complete project entry. Path completion also searches project files under the current working directory, including that directory itself, and inserts paths relative to the solution file.
