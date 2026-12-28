# Test Explorer

Open the right sidebar with `:TestExplorer` or the Command Palette. The explorer
discovers supported projects in the current workspace and runs commands in the
background. Normal Vim motions and `/`, `n`, and `N` work in the sidebar.
When the current file is inside a solution, discovery starts at the nearest
`.sln` or `.slnx` directory, including test projects in its subfolders. Project
scanning is asynchronous. Broad home, temporary, and filesystem roots are not
scanned without a more specific project context.

Click a project or group to expand it, a test to open its source, or a toolbar
button to run, refresh, stop, or filter. Groups start collapsed. An animated
ASCII character shows active discovery and test runs.

| Key | Action |
| --- | --- |
| `r` / `R` | Run selected test or group / run all |
| `F` | Run failed tests |
| `x` | Stop discovery or execution |
| `d` / `D` | Rediscover selected project / all projects |
| `Enter` | Expand a group or open a uniquely resolved test source |
| `f` | Cycle result filters |
| `o` | Open test details or runner output |
| `q` / `Esc` | Close the sidebar |

The first adapter supports C# xUnit projects that directly reference the
`xunit` package and use VSTest with `Microsoft.NET.Test.Sdk` and
`xunit.runner.visualstudio`. It requires `dotnet` on PATH. Microsoft Testing
Platform projects and other frameworks require their own adapter. Discovery
builds the project. Selecting an xUnit theory case runs the entire theory
method because VSTest filtering does not reliably select individual data rows.
Rediscovery of a selected item refreshes its containing project. Source
navigation is available only when the method name resolves uniquely in the
project's C# files. Results are kept in memory for the Neovim session. The
current adapter does not distinguish identical test names across target
frameworks; use a single-target project for unambiguous results.

## Adding an adapter

A language module can export `test_adapter` as a Lua module name. The adapter
exports `projects(root, callback)`, `discovery_command(project)`,
`parse_discovery(stdout)`, `run_command(project, names, results_dir)`, and
`results(results_dir)`. Projects provide `name`, `path`, and `adapter`;
discovery returns test display names and a boolean indicating whether the
output was recognized. Results map those names to `outcome`, `duration`,
`message`, and `stack`. `source(project, test)` may return a path and line.
`projects` calls the callback asynchronously with the projects and returns a
cancellation function. Commands are argument arrays, launched asynchronously
in the workspace.
