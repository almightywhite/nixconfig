#!/usr/bin/env python3
"""Render application-native configuration files from desktop theme profiles."""

from __future__ import annotations

import argparse
import copy
import json
import re
from pathlib import Path
from typing import Any


MAIN_KEYS = (
    "Primary_background",
    "Secondary_background",
    "Border",
    "Hovering_Border",
    "Primary_accent",
    "Secondary_accent",
    "Editor_background",
)
TERMINAL_KEYS = (
    "Primary_text",
    "Text_selection",
    "Red",
    "Green",
    "Yellow",
    "Blue",
    "Magenta",
    "Cyan",
    "White",
    "Black",
    "Bright_red",
    "Bright_green",
    "Bright_yellow",
    "Bright_blue",
    "Bright_magenta",
    "Bright_cyan",
    "Bright_white",
    "Bright_black",
)
SYNTAX_KEYS = (
    "attribute",
    "comment",
    "constant",
    "function",
    "keyword",
    "number",
    "operator",
    "property",
    "punctuation.bracket",
    "punctuation.delimiter",
    "punctuation",
    "string",
    "string.escape",
    "tag",
    "type",
    "variable",
    "variable.special",
)
ANSI_KEYS = (
    "Black",
    "Red",
    "Green",
    "Yellow",
    "Blue",
    "Magenta",
    "Cyan",
    "White",
    "Bright_black",
    "Bright_red",
    "Bright_green",
    "Bright_yellow",
    "Bright_blue",
    "Bright_magenta",
    "Bright_cyan",
    "Bright_white",
)
ANSI_NAMES = (
    "black",
    "red",
    "green",
    "yellow",
    "blue",
    "magenta",
    "cyan",
    "white",
    "bright_black",
    "bright_red",
    "bright_green",
    "bright_yellow",
    "bright_blue",
    "bright_magenta",
    "bright_cyan",
    "bright_white",
)


def fail(message: str) -> None:
    raise ValueError(message)


def validate_color(value: Any, where: str) -> str:
    if not isinstance(value, str) or not re.fullmatch(r"#[0-9a-fA-F]{6}", value):
        fail(f"{where} must be a #RRGGBB color, got {value!r}")
    return value.lower()


def validate_app_colors(value: Any, where: str) -> None:
    if isinstance(value, dict):
        for key, item in value.items():
            validate_app_colors(item, f"{where}.{key}")
    elif isinstance(value, list):
        for index, item in enumerate(value):
            validate_app_colors(item, f"{where}[{index}]")
    elif not isinstance(value, str) or not re.fullmatch(r"#[0-9a-fA-F]{6}(?:[0-9a-fA-F]{2})?", value):
        fail(f"{where} must be an app color in #RRGGBB or #RRGGBBAA format, got {value!r}")


def strip_jsonc_comments(text: str) -> str:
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
    return "".join(result)


def validate_profile(path: Path) -> tuple[str, dict[str, Any]]:
    theme_id = path.stem
    if not re.fullmatch(r"[a-z0-9][a-z0-9_-]*", theme_id):
        fail(f"theme filename must be a lowercase slug: {path.name}")
    try:
        theme = json.loads(strip_jsonc_comments(path.read_text(encoding="utf-8")))
    except (OSError, json.JSONDecodeError) as error:
        fail(f"cannot read {path.name} as JSON: {error}")
    if not isinstance(theme, dict):
        fail(f"{path.name} must contain a JSON object")
    for section, keys in (("Main", MAIN_KEYS), ("Terminal", TERMINAL_KEYS)):
        values = theme.get(section)
        if not isinstance(values, dict):
            fail(f"{path.name} is missing the {section} object")
        for key in keys:
            if key not in values:
                fail(f"{path.name} is missing {section}.{key}")
            validate_color(values[key], f"{section}.{key}")
    syntax = theme.get("syntax")
    if not isinstance(syntax, dict):
        fail(f"{path.name} is missing the syntax object")
    for key in SYNTAX_KEYS:
        item = syntax.get(key)
        if not isinstance(item, dict) or "color" not in item:
            fail(f"{path.name} is missing syntax.{key}.color")
        validate_color(item["color"], f"syntax.{key}.color")
    zed = theme.get("Zed")
    if not isinstance(zed, dict):
        fail(f"{path.name} is missing the Zed style object")
    validate_app_colors(zed, "Zed")
    return theme_id, theme


def rgba(color: str, alpha: str) -> str:
    return f"{color}{alpha}"


def argb(color: str) -> str:
    return f"#ff{color[1:]}"


def write_text(root: Path, relative: str, text: str) -> None:
    target = root / relative
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_text(text, encoding="utf-8")


def write_json(root: Path, relative: str, value: Any) -> None:
    write_text(root, relative, json.dumps(value, indent=2, ensure_ascii=False) + "\n")


def palette_colors(value: Any) -> set[str]:
    if isinstance(value, dict):
        return set().union(*(palette_colors(item) for item in value.values()))
    if isinstance(value, list):
        return set().union(*(palette_colors(item) for item in value))
    if isinstance(value, str) and re.fullmatch(r"#[0-9a-fA-F]{6}(?:[0-9a-fA-F]{2})?", value):
        return {value.lower()}
    return set()


def verify_palette_coverage(theme: dict[str, Any], root: Path) -> None:
    generated = b"\n".join(path.read_bytes() for path in root.rglob("*") if path.is_file()).lower()
    missing = sorted(color for color in palette_colors(theme) if color.encode() not in generated)
    if missing:
        fail(f"generated configs do not use all source colors: {', '.join(missing)}")


def render_waybar(theme: dict[str, Any], dotfiles: Path, root: Path) -> None:
    main = theme["Main"]
    terminal = theme["Terminal"]
    text = (dotfiles / ".config/waybar/style.css").read_text(encoding="utf-8")
    definitions = "\n".join(
        f"@define-color {name} {value};"
        for name, value in {
            "bg": main["Primary_background"],
            "surface": main["Secondary_background"],
            "border": main["Border"],
            "hover_border": main["Hovering_Border"],
            "accent": main["Primary_accent"],
            "accent_secondary": main["Secondary_accent"],
            "fg": terminal["Primary_text"],
            "black": terminal["Black"],
            "red": terminal["Red"],
            "green": terminal["Green"],
            "yellow": terminal["Yellow"],
            "blue": terminal["Blue"],
            "magenta": terminal["Magenta"],
            "cyan": terminal["Cyan"],
            "bright_black": terminal["Bright_black"],
        }.items()
    )
    text = re.sub(
        r"(?s)^@define-color bg .*?;\s*@define-color fg .*?;",
        definitions + "\n\n",
        text,
        count=1,
    )
    text = text.replace("color: @fg;\n    background-color: @fg;", "color: @black;\n    background-color: @accent;")
    text += """

#battery.warning,
#temperature.warning { color: @yellow; }
#battery.critical,
#temperature.critical,
#network.disconnected { color: @red; }
"""
    write_text(root, ".config/waybar/style.css", text)


def render_wofi(theme: dict[str, Any], dotfiles: Path, root: Path) -> None:
    main = theme["Main"]
    terminal = theme["Terminal"]
    text = (dotfiles / ".config/wofi/style.css").read_text(encoding="utf-8")
    definitions = "\n".join(
        f"@define-color {name} {value};"
        for name, value in {
            "bg": main["Primary_background"],
            "border": main["Border"],
            "hover_border": main["Hovering_Border"],
            "black": terminal["Black"],
            "selection": terminal["Bright_white"],
        }.items()
    )
    for old, new in (
        ("#050505", "@bg"),
        ("#FFFFFF", "@selection"),
        ("#ffffff", "@selection"),
    ):
        text = text.replace(old, new)
    # Wofi is a layer-shell surface, so mirror Swindle's two focused border
    # bands with nested CSS borders rather than a single solid stroke.
    text = text.replace("border: 1px solid @bg;", "border: 3px solid @border;", 1)
    text = text.replace("border: 2px solid @bg;", "border: 2px solid @hover_border;")
    text = text.replace("border: 1px solid @bg;", "border: 1px solid @border;")
    text = text.replace("border-color: @bg;", "border-color: @hover_border;")
    text = text.replace("color: @bg;", "color: @black;")
    # Add color definitions last so the source-color substitutions above do
    # not rewrite the actual palette values into recursive @define-color refs.
    text = definitions + "\n\n" + text
    write_text(root, ".config/wofi/style.css", text)


def render_foot(theme: dict[str, Any], dotfiles: Path, root: Path) -> None:
    source = (dotfiles / ".config/foot/foot.ini").read_text(encoding="utf-8")
    head = source.split("[colors-dark]", 1)[0].rstrip()
    main = theme["Main"]
    terminal = theme["Terminal"]
    ansi = [terminal[key] for key in ANSI_KEYS]
    lines = [
        "[colors-dark]",
        f"background={terminal['Black'][1:]}",
        f"foreground={terminal['Primary_text'][1:]}",
        f"selection-background={terminal['Text_selection'][1:]}",
        f"selection-foreground={terminal['Black'][1:]}",
        f"cursor={terminal['Black'][1:]} {terminal['Bright_white'][1:]}",
    ]
    for index, value in enumerate(ansi):
        name = f"regular{index}" if index < 8 else f"bright{index - 8}"
        lines.append(f"{name}={value[1:]}")
    write_text(root, ".config/foot/foot.ini", head + "\n\n" + "\n".join(lines) + "\n")


def set_ini_values(text: str, section: str, values: dict[str, str]) -> str:
    pattern = re.compile(rf"(?ms)^\[{re.escape(section)}\]\s*$(.*?)(?=^\[|\Z)")
    match = pattern.search(text)
    if not match:
        return text.rstrip() + f"\n\n[{section}]\n" + "".join(f"{k} = {v}\n" for k, v in values.items())
    body = match.group(1)
    for key, value in values.items():
        line = re.compile(rf"(?m)^\s*{re.escape(key)}\s*=.*$")
        if line.search(body):
            body = line.sub(f"    {key} = {value}", body, count=1)
        else:
            body += f"\n    {key} = {value}\n"
    return text[: match.start(1)] + body + text[match.end(1) :]


def render_dunst(theme: dict[str, Any], dotfiles: Path, root: Path) -> None:
    source = (dotfiles / ".config/dunst/dunstrc").read_text(encoding="utf-8")
    main = theme["Main"]
    terminal = theme["Terminal"]
    common = {
        "background": f'"{main["Primary_background"]}"',
        "foreground": f'"{terminal["Primary_text"]}"',
        "frame_color": f'"{main["Border"]}"',
        "highlight": f'"{main["Primary_accent"]}"',
    }
    for section in ("urgency_low", "urgency_normal"):
        source = set_ini_values(source, section, common)
    critical = dict(common)
    critical["background"] = f'"{main["Secondary_background"]}"'
    critical["frame_color"] = f'"{terminal["Red"]}"'
    critical["highlight"] = f'"{terminal["Red"]}"'
    source = set_ini_values(source, "urgency_critical", critical)
    # The global frame color is separate from the urgency-specific colors.
    source = re.sub(
        r'(?m)^\s*frame_color\s*=.*$',
        f'    frame_color = "{main["Border"]}"',
        source,
        count=1,
    )
    write_text(root, ".config/dunst/dunstrc", source)


def render_swindle(theme: dict[str, Any], dotfiles: Path, root: Path) -> None:
    source = (dotfiles / ".config/swindle/config.lua").read_text(encoding="utf-8")
    main = theme["Main"]
    terminal = theme["Terminal"]
    values = {
        "root_color": main["Primary_background"],
        "inner_border_color": main["Border"],
        "outer_border_color": main["Border"],
        "inner_focus_color": main["Hovering_Border"],
        "outer_focus_color": main["Hovering_Border"],
        "inner_urgent_color": terminal["Red"],
        "outer_urgent_color": terminal["Bright_red"],
        "fullscreen_bg": main["Primary_background"],
    }
    for key, color in values.items():
        source = re.sub(
            rf"(?m)^(\s*{re.escape(key)}\s*=\s*)0x[0-9a-fA-F]+,?\s*$",
            rf"\g<1>0x{color[1:]}ff,",
            source,
            count=1,
        )
    source = re.sub(
        r"(?m)^(\s*fullscreen_bg\s*=.*)$",
        rf"\1\n    preselect_color = 0x{main['Primary_accent'][1:]}40,",
        source,
        count=1,
    )
    write_text(root, ".config/swindle/config.lua", source)


def render_qt(theme: dict[str, Any], dotfiles: Path, root: Path) -> None:
    main = theme["Main"]
    terminal = theme["Terminal"]
    role_names = (
        "window_text",
        "button",
        "light",
        "midlight",
        "dark",
        "mid",
        "text",
        "bright_text",
        "button_text",
        "base",
        "window",
        "shadow",
        "highlight",
        "highlighted_text",
        "link",
        "link_visited",
        "alternate_base",
        "no_role",
        "tooltip_base",
        "tooltip_text",
        "placeholder_text",
    )
    active = {
        "window_text": terminal["Primary_text"],
        "button": main["Secondary_background"],
        "light": main["Primary_accent"],
        "midlight": main["Secondary_accent"],
        "dark": terminal["Black"],
        "mid": main["Secondary_accent"],
        "text": terminal["Primary_text"],
        "bright_text": terminal["Bright_white"],
        "button_text": terminal["Primary_text"],
        "base": main["Secondary_background"],
        "window": main["Primary_background"],
        "shadow": terminal["Black"],
        "highlight": terminal["Text_selection"],
        "highlighted_text": terminal["Black"],
        "link": terminal["Blue"],
        "link_visited": terminal["Magenta"],
        "alternate_base": main["Secondary_background"],
        "no_role": main["Primary_background"],
        "tooltip_base": main["Secondary_background"],
        "tooltip_text": terminal["Primary_text"],
        "placeholder_text": terminal["Bright_black"],
    }
    inactive = dict(active)
    inactive["window_text"] = terminal["Primary_text"]
    disabled = dict(active)
    for key in ("window_text", "text", "button_text", "tooltip_text"):
        disabled[key] = terminal["Bright_black"]
    disabled["bright_text"] = terminal["Bright_red"]
    disabled["highlight"] = main["Secondary_accent"]
    disabled["highlighted_text"] = terminal["Primary_text"]
    disabled["link"] = terminal["Blue"]
    disabled["link_visited"] = terminal["Magenta"]
    disabled["placeholder_text"] = terminal["Bright_black"]

    def row(values: dict[str, str]) -> str:
        return ", ".join(argb(values[key]) for key in role_names)

    scheme = "\n".join(
        (
            "[ColorScheme]",
            f"active_colors={row(active)}",
            f"disabled_colors={row(disabled)}",
            f"inactive_colors={row(inactive)}",
        )
    ) + "\n"
    write_text(root, ".config/qt6ct/colors/nixconfig.conf", scheme)

    source = (dotfiles / ".config/qt6ct/qt6ct.conf").read_text(encoding="utf-8")
    source = re.sub(
        r"(?m)^color_scheme_path=.*$",
        "color_scheme_path=@HOME@/.config/qt6ct/colors/nixconfig.conf",
        source,
    )
    write_text(root, ".config/qt6ct/qt6ct.conf", source)


def render_fastfetch(theme: dict[str, Any], dotfiles: Path, root: Path) -> None:
    source = json.loads((dotfiles / ".config/fastfetch/config.jsonc").read_text(encoding="utf-8"))
    terminal = theme["Terminal"]
    white = terminal["Bright_white"]
    logo_colors = [white] * 9
    source["logo"]["color"] = {str(index + 1): color for index, color in enumerate(logo_colors)}
    source["display"]["color"] = {
        "keys": white,
        "title": white,
        "output": white,
        "separator": white,
    }
    for module in source.get("modules", []):
        if isinstance(module, dict) and "keyColor" in module:
            module["keyColor"] = white
    write_json(root, ".config/fastfetch/config.jsonc", source)


def render_cava(theme: dict[str, Any], dotfiles: Path, root: Path, theme_id: str) -> None:
    source = (dotfiles / ".config/cava/config").read_text(encoding="utf-8")
    source = re.sub(r"(?m)^\s*;\s*live-config\s*=.*$", "live-config = 1", source, count=1)
    source = re.sub(r"(?m)^\s*;\s*theme\s*=.*$", f"theme = 'nixconfig_{theme_id}'", source, count=1)
    write_text(root, ".config/cava/config", source)
    terminal = theme["Terminal"]
    colors = (
        terminal["Red"],
        terminal["Yellow"],
        terminal["Green"],
        terminal["Cyan"],
        terminal["Blue"],
        terminal["Magenta"],
        terminal["Bright_cyan"],
        terminal["Bright_white"],
    )
    rows = [
        "[color]",
        f"background = '{theme['Main']['Primary_background']}'",
        f"foreground = '{terminal['Primary_text']}'",
        "gradient = 1",
    ]
    rows.extend(f"gradient_color_{index} = '{color}'" for index, color in enumerate(colors, 1))
    write_text(root, f".config/cava/themes/nixconfig_{theme_id}", "\n".join(rows) + "\n")


def render_neovim(theme: dict[str, Any], root: Path) -> None:
    main = theme["Main"]
    terminal = theme["Terminal"]
    syntax = theme["syntax"]
    groups: dict[str, tuple[str, str | None]] = {
        "Normal": (terminal["Primary_text"], main["Primary_background"]),
        "NormalFloat": (terminal["Primary_text"], main["Secondary_background"]),
        "Comment": (syntax["comment"]["color"], None),
        "Constant": (syntax["constant"]["color"], None),
        "String": (syntax["string"]["color"], None),
        "Character": (syntax["string"]["color"], None),
        "Number": (syntax["number"]["color"], None),
        "Boolean": (syntax["constant"]["color"], None),
        "Float": (syntax["number"]["color"], None),
        "Function": (syntax["function"]["color"], None),
        "Identifier": (syntax["variable"]["color"], None),
        "@property": (syntax["property"]["color"], None),
        "@variable.builtin": (syntax["variable.special"]["color"], None),
        "Statement": (syntax["keyword"]["color"], None),
        "Conditional": (syntax["keyword"]["color"], None),
        "Repeat": (syntax["keyword"]["color"], None),
        "Label": (syntax["keyword"]["color"], None),
        "Operator": (syntax["operator"]["color"], None),
        "Keyword": (syntax["keyword"]["color"], None),
        "Exception": (syntax["keyword"]["color"], None),
        "PreProc": (syntax["tag"]["color"], None),
        "Include": (syntax["tag"]["color"], None),
        "Define": (syntax["attribute"]["color"], None),
        "Type": (syntax["type"]["color"], None),
        "StorageClass": (syntax["type"]["color"], None),
        "Structure": (syntax["type"]["color"], None),
        "Typedef": (syntax["type"]["color"], None),
        "Special": (syntax["attribute"]["color"], None),
        "SpecialChar": (syntax["string.escape"]["color"], None),
        "Delimiter": (syntax["punctuation.delimiter"]["color"], None),
        "Punctuation": (syntax["punctuation"]["color"], None),
        "@punctuation.bracket": (syntax["punctuation.bracket"]["color"], None),
        "@punctuation.delimiter": (syntax["punctuation.delimiter"]["color"], None),
        "@punctuation": (syntax["punctuation"]["color"], None),
        "Visual": (terminal["Black"], terminal["Text_selection"]),
        "Search": (terminal["Black"], terminal["Yellow"]),
        "IncSearch": (terminal["Black"], terminal["Bright_yellow"]),
        "CursorLine": (None, main["Secondary_accent"]),
        "LineNr": (terminal["Bright_black"], None),
        "CursorLineNr": (main["Primary_accent"], None),
        "StatusLine": (terminal["Primary_text"], main["Secondary_background"]),
        "StatusLineNC": (terminal["Bright_black"], main["Secondary_background"]),
        "WinSeparator": (main["Border"], None),
        "DiagnosticError": (terminal["Red"], None),
        "DiagnosticWarn": (terminal["Yellow"], None),
        "DiagnosticInfo": (terminal["Blue"], None),
        "DiagnosticHint": (terminal["Cyan"], None),
        "DiffAdd": (terminal["Green"], None),
        "DiffChange": (terminal["Blue"], None),
        "DiffDelete": (terminal["Red"], None),
    }
    lines = ["vim.cmd('highlight clear')", "vim.g.colors_name = 'nixconfig'"]
    for group, (fg, bg) in groups.items():
        fields = []
        if fg:
            fields.append(f"fg = {json.dumps(fg)}")
        if bg:
            fields.append(f"bg = {json.dumps(bg)}")
        syntax_key = {
            "Comment": "comment",
            "Constant": "constant",
            "String": "string",
            "Function": "function",
            "Identifier": "variable",
            "@property": "property",
            "@variable.builtin": "variable.special",
            "Statement": "keyword",
            "Conditional": "keyword",
            "Repeat": "keyword",
            "Label": "keyword",
            "Operator": "operator",
            "Keyword": "keyword",
            "Exception": "keyword",
            "Type": "type",
            "Delimiter": "punctuation.delimiter",
            "Punctuation": "punctuation",
            "@punctuation.bracket": "punctuation.bracket",
            "@punctuation.delimiter": "punctuation.delimiter",
            "@punctuation": "punctuation",
        }.get(group)
        if syntax_key:
            style = syntax[syntax_key].get("font_style")
            weight = syntax[syntax_key].get("font_weight")
            if style == "italic":
                fields.append("italic = true")
            if weight and weight >= 600:
                fields.append("bold = true")
        lines.append(f"vim.api.nvim_set_hl(0, {json.dumps(group)}, {{ {', '.join(fields)} }})")
    write_text(root, ".config/nvim/colors/nixconfig.lua", "\n".join(lines) + "\n")


def gtk_colors(theme: dict[str, Any]) -> dict[str, str]:
    main = theme["Main"]
    terminal = theme["Terminal"]
    return {
        "bg": main["Primary_background"],
        "surface": main["Secondary_background"],
        "border": main["Border"],
        "hover_border": main["Hovering_Border"],
        "accent": main["Primary_accent"],
        "accent_secondary": main["Secondary_accent"],
        "selection": terminal["Text_selection"],
        "fg": terminal["Primary_text"],
        "black": terminal["Black"],
        "muted": terminal["Bright_black"],
        "red": terminal["Red"],
        "green": terminal["Green"],
        "yellow": terminal["Yellow"],
        "blue": terminal["Blue"],
        "magenta": terminal["Magenta"],
    }


def render_gtk(theme: dict[str, Any], root: Path) -> None:
    c = gtk_colors(theme)
    gtk3 = f"""@define-color theme_bg_color {c['bg']};
@define-color theme_fg_color {c['fg']};
@define-color theme_base_color {c['surface']};
@define-color theme_text_color {c['fg']};
@define-color theme_selected_bg_color {c['selection']};
@define-color theme_selected_fg_color {c['black']};
@define-color borders {c['border']};
@define-color accent_color {c['accent']};
@define-color error_color {c['red']};
@define-color success_color {c['green']};
@define-color warning_color {c['yellow']};

window, dialog, popover, menu {{ color: @theme_fg_color; background-color: @theme_bg_color; }}
headerbar, toolbar, notebook > header {{ color: @theme_fg_color; background-color: @theme_bg_color; border-color: @borders; }}
button {{ color: @theme_fg_color; background-color: @theme_base_color; border-color: @borders; }}
button:hover, entry:focus {{ border-color: {c['hover_border']}; }}
entry, textview, treeview, list {{ color: @theme_text_color; background-color: @theme_base_color; }}
.thunar .standard-view, window.thunar .standard-view,
.thunar .standard-view .view, window.thunar .standard-view .view {{
    color: @theme_text_color;
    background-color: {c['surface']};
}}
*:selected {{ color: @theme_selected_fg_color; background-color: @theme_selected_bg_color; }}
.thunar .standard-view .view:selected,
window.thunar .standard-view .view:selected {{
    color: @theme_selected_fg_color;
    background-color: @theme_selected_bg_color;
}}
"""
    gtk4 = f"""@define-color window_bg_color {c['bg']};
@define-color window_fg_color {c['fg']};
@define-color view_bg_color {c['surface']};
@define-color view_fg_color {c['fg']};
@define-color headerbar_bg_color {c['bg']};
@define-color headerbar_fg_color {c['fg']};
@define-color card_bg_color {c['surface']};
@define-color popover_bg_color {c['surface']};
@define-color popover_fg_color {c['fg']};
@define-color accent_color {c['accent']};
@define-color accent_bg_color {c['selection']};
@define-color accent_fg_color {c['black']};
@define-color destructive_color {c['red']};
@define-color destructive_bg_color {c['red']};
@define-color destructive_fg_color {c['black']};
@define-color success_color {c['green']};
@define-color warning_color {c['yellow']};
@define-color error_color {c['red']};
@define-color shade_color {c['accent_secondary']};
@define-color scrollbar_outline_color {c['border']};

window, dialog {{ color: @window_fg_color; background-color: @window_bg_color; }}
headerbar {{ color: @headerbar_fg_color; background-color: @headerbar_bg_color; }}
popover, menu {{ color: @popover_fg_color; background-color: @popover_bg_color; }}
entry, textview, listview, columnview {{ color: @view_fg_color; background-color: @view_bg_color; }}
button {{ border-color: {c['border']}; }}
button:hover, entry:focus {{ border-color: {c['hover_border']}; }}
*:selected {{ color: @accent_fg_color; background-color: @accent_bg_color; }}
"""
    write_text(root, ".config/gtk-3.0/gtk.css", gtk3)
    write_text(root, ".config/gtk-4.0/gtk.css", gtk4)


def render_zed(theme: dict[str, Any], root: Path, theme_id: str) -> str:
    main = theme["Main"]
    terminal = theme["Terminal"]
    syntax = copy.deepcopy(theme["syntax"])
    zed_name = f"NixConfig {theme_id}"
    background = main["Primary_background"]
    rgb = tuple(int(background[index : index + 2], 16) for index in (1, 3, 5))
    appearance = "light" if sum(rgb) / 3 > 145 else "dark"
    style = copy.deepcopy(theme["Zed"])

    # Keep the existing Mini Dark UI palette intact. Only replace its main
    # surfaces, editor text, border, syntax, and ANSI roles with profile values.
    for key in (
        "surface.background",
        "background",
        "status_bar.background",
        "title_bar.background",
        "tab_bar.background",
        "panel.background",
    ):
        style[key] = main["Primary_background"]
    for key in (
        "tab.active_background",
        "toolbar.background",
        "editor.background",
        "editor.gutter.background",
        "terminal.background",
    ):
        style[key] = main["Editor_background"]
    style["border"] = main["Secondary_accent"]
    style["editor.foreground"] = rgba(terminal["Primary_text"], "8F")
    style["terminal.foreground"] = rgba(terminal["Primary_text"], "DF")
    style["text"] = terminal["Primary_text"]
    style["syntax"] = syntax
    for name, key in zip(ANSI_NAMES, ANSI_KEYS, strict=True):
        style[f"terminal.ansi.{name}"] = terminal[key]
    zed_theme = {
        "$schema": "https://zed.dev/schema/themes/v0.2.0.json",
        "name": zed_name,
        "author": "Nix configuration",
        "themes": [{"name": zed_name, "appearance": appearance, "style": style}],
    }
    write_json(root, f".config/zed/themes/nixconfig-{theme_id}.json", zed_theme)
    return zed_name


def render_profile(theme_id: str, theme: dict[str, Any], args: argparse.Namespace) -> None:
    root = args.out / theme_id
    root.mkdir(parents=True, exist_ok=True)
    render_waybar(theme, args.dotfiles, root)
    render_wofi(theme, args.dotfiles, root)
    render_foot(theme, args.dotfiles, root)
    render_dunst(theme, args.dotfiles, root)
    render_swindle(theme, args.dotfiles, root)
    render_qt(theme, args.dotfiles, root)
    render_fastfetch(theme, args.dotfiles, root)
    render_cava(theme, args.dotfiles, root, theme_id)
    render_neovim(theme, root)
    render_gtk(theme, root)
    zed_name = render_zed(theme, root, theme_id)
    verify_palette_coverage(theme, root)
    metadata = {"id": theme_id, "zed_theme": zed_name}
    write_json(root, "theme.json", metadata)


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--themes", type=Path, required=True)
    parser.add_argument("--dotfiles", type=Path, required=True)
    parser.add_argument("--out", type=Path, required=True)
    args = parser.parse_args()
    files = sorted(args.themes.glob("*.jsonc")) + sorted(args.themes.glob("*.json"))
    if not files:
        fail(f"no .json or .jsonc theme profiles found in {args.themes}")
    args.out.mkdir(parents=True, exist_ok=True)
    for path in files:
        theme_id, theme = validate_profile(path)
        render_profile(theme_id, theme, args)


if __name__ == "__main__":
    main()
