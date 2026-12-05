"""Fixture checks for terminal setup; no live terminal configuration is touched."""
import argparse
import contextlib
import io
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[2]
SCRIPTS = ROOT / "config/scripts"
SEQUENCE = "\x1b[114;7u"
BASH = shutil.which("sh") if os.name == "nt" else shutil.which("bash")


def load_settings(path):
    # Windows Terminal accepts trailing commas in its JSONC settings.
    return json.loads(re.sub(r",(\s*[}\]])", r"\1", path.read_text(encoding="utf-8-sig")))


def windows_setup(modern):
    with tempfile.TemporaryDirectory() as temporary:
        path = Path(temporary) / "Packages/Microsoft.WindowsTerminal_8wekyb3d8bbwe/LocalState/settings.json"
        path.parent.mkdir(parents=True)
        settings = {
            "actions": [{"command": "copy", "id": "User.Keep"}],
            "profiles": {"defaults": {"opacity": 87}},
        }
        if modern:
            settings["keybindings"] = [
                {"keys": "ctrl+alt+r", "id": "User.Old"},
                {"keys": "ctrl+shift+c", "id": "User.Keep"},
                {"keys": "ctrl+shift+q", "id": "User.OldQuery"},
                {"keys": "ctrl+shift+r", "id": "User.OldReview"},
            ]
        else:
            settings["actions"].append({"command": "paste", "keys": "ctrl+alt+r"})
        settings["actions"].extend([
            {"command": {"action": "sendInput", "input": "\x1b[81;6u"}, "keys": "ctrl+shift+q"},
            {"command": {"action": "sendInput", "input": "\x1b[82;6u"}, "keys": "ctrl+shift+r"},
        ])
        path.write_text(json.dumps(settings, indent=4), encoding="utf-8")
        environment = dict(os.environ, LOCALAPPDATA=temporary)

        def run(name, *arguments):
            result = subprocess.run(
                ["powershell.exe", "-NoProfile", "-ExecutionPolicy", "Bypass", "-File", str(SCRIPTS / name), *arguments],
                env=environment, capture_output=True, text=True,
            )
            assert result.returncode == 0, result.stdout + result.stderr

        for _ in range(2):
            run("setup-powershell.ps1", "-ShortcutsOnly")
            current = load_settings(path)
            assert current["profiles"]["defaults"]["opacity"] == 87
            assert any(action.get("id") == "User.Keep" for action in current["actions"])
            if modern:
                bindings = [item for item in current["keybindings"] if item.get("keys") == "ctrl+alt+r"]
                assert bindings == [{"keys": "ctrl+alt+r", "id": "FoxVim.ProjectReplace"}], bindings
                actions = [item for item in current["actions"] if item.get("id") == "FoxVim.ProjectReplace"]
            else:
                actions = [item for item in current["actions"] if item.get("keys") == "ctrl+alt+r"]
            assert len(actions) == 1, actions
            assert actions[0]["command"] == {"action": "sendInput", "input": SEQUENCE}, actions
            for key, code in (("q", 113), ("r", 114)):
                shortcut = "ctrl+shift+" + key
                if modern:
                    bindings = [item for item in current["keybindings"] if item.get("keys") == shortcut]
                    assert bindings == [{"keys": shortcut, "id": "FoxVim.Mode." + key}], bindings
                    actions = [item for item in current["actions"] if item.get("id") == "FoxVim.Mode." + key]
                else:
                    actions = [item for item in current["actions"] if item.get("keys") == shortcut]
                assert len(actions) == 1 and actions[0]["command"] == {"action": "sendInput", "input": f"\x1b[{code};6u"}, actions
        assert list(path.parent.glob("settings.json.backup.*"))
        run("unsetup-powershell.ps1")
        current = load_settings(path)
        assert all(item.get("keys") != "ctrl+alt+r" for item in current.get("keybindings", []))
        assert all(item.get("id") != "FoxVim.ProjectReplace" for item in current["actions"])
        assert all(item.get("keys") != "ctrl+alt+r" for item in current["actions"])
        for key in ("q", "r"):
            assert all(item.get("keys") != "ctrl+shift+" + key for item in current.get("keybindings", []))
            assert all(item.get("id") != "FoxVim.Mode." + key for item in current["actions"])
            assert all(item.get("keys") != "ctrl+shift+" + key for item in current["actions"])


def kitty_setup(include):
    with tempfile.TemporaryDirectory() as temporary:
        config = Path(temporary) / "kitty/kitty.conf"
        config.parent.mkdir()
        config.write_text("include user.conf\n" if include else "font_size 12\n")
        target = config.with_name("user.conf") if include else config
        base = "font_size 12\n"
        target.write_text(base)
        original = os.environ.get("XDG_CONFIG_HOME")
        os.environ["XDG_CONFIG_HOME"] = temporary
        try:
            def run(name):
                source = (SCRIPTS / name).read_text().split("python3 - <<'PY'\n", 1)[1].split("\nPY\n", 1)[0]
                with contextlib.redirect_stdout(io.StringIO()):
                    exec(compile(source, name, "exec"), {})

            run("setup-kitty.sh")
            configured = target.read_text()
            assert configured.count("map ctrl+alt+r send_text all \\x1b[114;7u\n") == 1
            assert configured.count("map ctrl+shift+q no_op\n") == 1
            assert configured.count("map ctrl+shift+r no_op\n") == 1
            run("setup-kitty.sh")
            assert target.read_text() == configured
            target.write_text(configured.replace("map ctrl+shift+r no_op\n", ""))
            run("setup-kitty.sh")
            assert target.read_text() == configured
            # Upgrade the last released block, which lacked project replacement.
            target.write_text(configured.replace("map ctrl+shift+r no_op\n", "").replace("map ctrl+alt+r send_text all \\x1b[114;7u\n", "").replace('allow_remote_control password\nremote_control_password "" set-spacing\n', ""))
            run("setup-kitty.sh")
            assert target.read_text() == configured
            run("unsetup-kitty.sh")
            assert target.read_text() == base
            if include:
                assert config.read_text() == "include user.conf\n"
        finally:
            if original is None:
                os.environ.pop("XDG_CONFIG_HOME", None)
            else:
                os.environ["XDG_CONFIG_HOME"] = original


def bash_setup(terminal):
    with tempfile.TemporaryDirectory() as temporary:
        root = Path(temporary)
        environment = dict(os.environ, HOME=temporary, XDG_CONFIG_HOME=temporary)
        paths = {
            "kitty": root / "kitty/kitty.conf",
            "alacritty": root / "alacritty/alacritty.toml",
            "wezterm": root / ".wezterm.lua",
        }
        path = paths[terminal]
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text("# User configuration\n")
        for script in ("setup-bash.sh", "setup-bash.sh", "unsetup-bash.sh"):
            result = subprocess.run([BASH, str(SCRIPTS / script), "--term=" + terminal], env=environment, capture_output=True, text=True)
            assert result.returncode == 0, result.stdout + result.stderr
            text = path.read_text()
            if script == "setup-bash.sh":
                if terminal == "kitty":
                    assert "map ctrl+shift+q send_text all \\x1b[113;6u" in text
                    assert "map ctrl+shift+r send_text all \\x1b[114;6u" in text
                else:
                    assert "[113;6u" in text and "[114;6u" in text
            else:
                assert text == "# User configuration\n", text


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--only-failure", action="store_true")
    args = parser.parse_args()
    checks = [("Kitty main config", lambda: kitty_setup(False)), ("Kitty include", lambda: kitty_setup(True))]
    if BASH:
        checks += [("Bash " + name, lambda name=name: bash_setup(name)) for name in ("kitty", "alacritty", "wezterm")]
    if shutil.which("powershell.exe"):
        checks += [("Windows Terminal legacy", lambda: windows_setup(False)), ("Windows Terminal modern", lambda: windows_setup(True))]
    failed = 0
    for name, check in checks:
        try:
            check()
            if not args.only_failure:
                print(f"PASS: {name}")
        except Exception as error:
            failed += 1
            print(f"FAIL: {name}: {error}")
    print(f"{len(checks) - failed} passed, {failed} failed")
    raise SystemExit(bool(failed))
