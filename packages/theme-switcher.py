#!/usr/bin/env python3
"""Apply one of the generated desktop themes to the current user session."""

from __future__ import annotations

import argparse
import json
import os
import re
import shutil
import stat
import subprocess
import sys
import tempfile
from pathlib import Path
from typing import Any


DEFAULT_THEME = "coal"
STATE_NAME = "active-theme"


def config_home() -> Path:
    return Path(os.environ.get("XDG_CONFIG_HOME", Path.home() / ".config"))


def state_home() -> Path:
    return Path(os.environ.get("XDG_STATE_HOME", Path.home() / ".local/state"))


def available_profiles(root: Path) -> dict[str, Path]:
    return {
        path.name: path
        for path in sorted(root.iterdir())
        if path.is_dir() and (path / "theme.json").is_file() and (path / ".config").is_dir()
    }


def jsonc_to_json(text: str) -> str:
    """Remove JSONC comments without treating comment markers inside strings as syntax."""
    result: list[str] = []
    index = 0
    in_string = False
    escaped = False
    while index < len(text):
        char = text[index]
        following = text[index + 1] if index + 1 < len(text) else ""
        if in_string:
            result.append(char)
            if escaped:
                escaped = False
            elif char == "\\":
                escaped = True
            elif char == '"':
                in_string = False
            index += 1
            continue
        if char == '"':
            in_string = True
            result.append(char)
            index += 1
            continue
        if char == "/" and following == "/":
            index += 2
            while index < len(text) and text[index] not in "\r\n":
                index += 1
            continue
        if char == "/" and following == "*":
            index += 2
            while index + 1 < len(text) and text[index : index + 2] != "*/":
                index += 1
            index = min(index + 2, len(text))
            continue
        result.append(char)
        index += 1
    return re.sub(r",\s*([}\]])", r"\1", "".join(result))


def load_settings(path: Path, support: Path) -> dict[str, Any]:
    if path.exists():
        value = json.loads(jsonc_to_json(path.read_text(encoding="utf-8")))
        if not isinstance(value, dict):
            raise ValueError(f"Zed settings must be a JSON object: {path}")
        return value
    if support.exists():
        value = json.loads(support.read_text(encoding="utf-8"))
        if isinstance(value, dict):
            return value
    return {"icon_theme": "Material Icon Theme"}


def atomic_write(path: Path, content: bytes, mode: int = 0o644) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    fd, temporary = tempfile.mkstemp(prefix=f".{path.name}.theme-", dir=path.parent)
    try:
        with os.fdopen(fd, "wb") as stream:
            stream.write(content)
            stream.flush()
            os.fsync(stream.fileno())
        os.chmod(temporary, mode)
        os.replace(temporary, path)
    except BaseException:
        try:
            os.unlink(temporary)
        except FileNotFoundError:
            pass
        raise


def snapshot(path: Path) -> tuple[str, bytes | str | None, int]:
    if path.is_symlink():
        return ("symlink", os.readlink(path), 0o777)
    if path.exists():
        return ("file", path.read_bytes(), stat.S_IMODE(path.stat().st_mode))
    return ("missing", None, 0)


def restore(path: Path, previous: tuple[str, bytes | str | None, int]) -> None:
    kind, content, mode = previous
    if kind == "missing":
        try:
            path.unlink()
        except FileNotFoundError:
            pass
        return
    if kind == "symlink":
        path.parent.mkdir(parents=True, exist_ok=True)
        temporary = path.with_name(f".{path.name}.restore-{os.getpid()}")
        try:
            temporary.unlink()
        except FileNotFoundError:
            pass
        os.symlink(str(content), temporary)
        os.replace(temporary, path)
        return
    atomic_write(path, content if isinstance(content, bytes) else b"", mode)


def refresh_session() -> None:
    # These are config reloads, not process restarts; active terminal and editor
    # sessions are left alone.
    if shutil.which("dunstctl"):
        subprocess.run(["dunstctl", "reload"], check=False, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    if shutil.which("pkill"):
        subprocess.run(["pkill", "-USR2", "-x", "waybar"], check=False, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def apply_profile(theme_id: str, profile: Path, notify: bool = True) -> None:
    metadata = json.loads((profile / "theme.json").read_text(encoding="utf-8"))
    zed_name = metadata["zed_theme"]
    config_dir = config_home()
    settings_path = config_dir / "zed/settings.json"
    support_path = profile.parent / "_support/zed-settings.json"
    zed_settings = load_settings(settings_path, support_path)
    zed_settings["theme"] = zed_name
    settings_bytes = (json.dumps(zed_settings, indent=2, ensure_ascii=False) + "\n").encode("utf-8")

    outputs = [
        path for path in sorted((profile / ".config").rglob("*")) if path.is_file()
    ]
    staged: list[tuple[Path, bytes]] = []
    for source in outputs:
        relative = source.relative_to(profile / ".config")
        content = source.read_bytes().replace(b"@HOME@", str(Path.home()).encode())
        staged.append((config_dir / relative, content))
    # Install Zed's selected local theme before switching its setting to it.
    staged.sort(key=lambda item: (0 if "/zed/themes/" in str(item[0]) else 1, str(item[0])))
    active_path = state_home() / "nixconfig" / STATE_NAME
    staged.append((settings_path, settings_bytes))
    staged.append((active_path, (theme_id + "\n").encode("utf-8")))

    # Stage every file before changing any active config. If any replace fails,
    # restore the previous files and active selection.
    prepared: list[tuple[Path, str]] = []
    previous = {target: snapshot(target) for target, _ in staged}
    replaced: list[Path] = []
    try:
        for target, content in staged:
            target.parent.mkdir(parents=True, exist_ok=True)
            fd, temporary = tempfile.mkstemp(prefix=f".{target.name}.theme-", dir=target.parent)
            prepared.append((target, temporary))
            with os.fdopen(fd, "wb") as stream:
                stream.write(content)
                stream.flush()
                os.fsync(stream.fileno())
            os.chmod(temporary, 0o600 if target == active_path else 0o644)
        for target, temporary in prepared:
            os.replace(temporary, target)
            replaced.append(target)
        prepared.clear()
    except BaseException:
        for target in reversed(replaced):
            restore(target, previous[target])
        raise
    finally:
        for _, temporary in prepared:
            try:
                os.unlink(temporary)
            except FileNotFoundError:
                pass

    if notify and os.environ.get("WAYLAND_DISPLAY"):
        refresh_session()
        if shutil.which("notify-send"):
            subprocess.run(
                ["notify-send", "Theme changed", f"Applied {theme_id}"],
                check=False,
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
            )


def pick_theme(profiles: dict[str, Path], current: str) -> str | None:
    if not shutil.which("wofi"):
        raise RuntimeError("wofi is required to open the theme picker")
    labels = {
        f"{theme_id}  {'(current)' if theme_id == current else ''}".rstrip(): theme_id
        for theme_id in profiles
    }
    result = subprocess.run(
        ["wofi", "--dmenu", "--prompt", "Theme"],
        input="\n".join(labels) + "\n",
        text=True,
        capture_output=True,
        check=False,
    )
    if result.returncode != 0 or not result.stdout.strip():
        return None
    return labels.get(result.stdout.strip())


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--profiles", type=Path, required=True)
    action = parser.add_mutually_exclusive_group()
    action.add_argument("--restore", action="store_true", help="apply the saved theme, or coal by default")
    action.add_argument("--apply", metavar="THEME", help="apply a known theme profile")
    args = parser.parse_args()
    try:
        profiles = available_profiles(args.profiles)
        if not profiles:
            raise RuntimeError(f"no generated theme profiles found in {args.profiles}")
        active_path = state_home() / "nixconfig" / STATE_NAME
        saved = active_path.read_text(encoding="utf-8").strip() if active_path.is_file() else DEFAULT_THEME
        if saved not in profiles:
            saved = DEFAULT_THEME if DEFAULT_THEME in profiles else next(iter(profiles))

        if args.restore:
            selected = saved
        elif args.apply:
            selected = args.apply
            if selected not in profiles:
                raise RuntimeError(f"unknown theme '{selected}'")
        else:
            selected = pick_theme(profiles, saved)
            if selected is None:
                return 0

        apply_profile(selected, profiles[selected], notify=not args.restore)
        return 0
    except (OSError, ValueError, KeyError, json.JSONDecodeError, RuntimeError) as error:
        print(f"theme-switcher: {error}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
