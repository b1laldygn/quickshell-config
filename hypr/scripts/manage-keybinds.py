#!/usr/bin/env python3
"""Read, update, add, and delete top-level hl.bind() entries in hyprland-quickshell.lua."""

import json
import os
import re
import subprocess
import sys

LUA_PATH = os.path.expanduser("~/.config/hypr/hyprland-quickshell.lua")


def split_top_level_args(s: str):
    """Split comma-separated Lua arguments respecting quotes, parens, and braces."""
    args = []
    cur = []
    depth_paren = 0
    depth_brace = 0
    in_str = None
    escaped = False

    for ch in s:
        if escaped:
            cur.append(ch)
            escaped = False
            continue
        if in_str:
            cur.append(ch)
            if ch == "\\":
                escaped = True
            elif ch == in_str:
                in_str = None
            continue

        if ch in ('"', "'"):
            in_str = ch
            cur.append(ch)
        elif ch == "(":
            depth_paren += 1
            cur.append(ch)
        elif ch == ")":
            depth_paren -= 1
            cur.append(ch)
        elif ch == "{":
            depth_brace += 1
            cur.append(ch)
        elif ch == "}":
            depth_brace -= 1
            cur.append(ch)
        elif ch == "," and depth_paren == 0 and depth_brace == 0:
            args.append("".join(cur).strip())
            cur = []
        else:
            cur.append(ch)

    tail = "".join(cur).strip()
    if tail:
        args.append(tail)
    return args


def eval_combo_expr(expr: str, main_mod: str) -> str:
    """Evaluate simple Lua string concatenation like 'mainMod .. \" + T\"'."""
    parts = re.split(r"\.\.", expr)
    out = []
    for p in parts:
        p = p.strip()
        if p == "mainMod":
            out.append(main_mod)
        elif (p.startswith('"') and p.endswith('"')) or (p.startswith("'") and p.endswith("'")):
            out.append(p[1:-1])
        else:
            out.append(p)
    return "".join(out).strip()


def format_combo_expr(combo: str, main_mod: str) -> str:
    """Format combo back to Lua expression, using mainMod .. when appropriate."""
    combo = combo.strip()
    prefix = f"{main_mod} + "
    if combo.startswith(prefix):
        rest = combo[len(prefix):]
        escaped = rest.replace("\\", "\\\\").replace('"', '\\"')
        return f'mainMod .. " + {escaped}"'
    escaped = combo.replace("\\", "\\\\").replace('"', '\\"')
    return f'"{escaped}"'


def extract_exec_cmd(action_expr: str):
    expr = action_expr.strip()
    m = re.match(r'^hl\.dsp\.exec_cmd\(\s*"((?:[^"\\]|\\.)*)"\s*\)$', expr)
    if m:
        return m.group(1).replace('\\"', '"').replace("\\\\", "\\")
    m = re.match(r'^hl\.dsp\.exec_cmd\(\s*homeDir\s*\.\.\s*"((?:[^"\\]|\\.)*)"\s*\)$', expr)
    if m:
        suffix = m.group(1).replace('\\"', '"').replace("\\\\", "\\")
        return "~" + suffix
    return None


def format_exec_cmd(cmd: str) -> str:
    home = os.path.expanduser("~")
    if cmd.startswith("~/"):
        suffix = cmd[1:].replace("\\", "\\\\").replace('"', '\\"')
        return f'hl.dsp.exec_cmd(homeDir .. "{suffix}")'
    if home and cmd.startswith(home + "/"):
        suffix = cmd[len(home):].replace("\\", "\\\\").replace('"', '\\"')
        return f'hl.dsp.exec_cmd(homeDir .. "{suffix}")'
    esc_cmd = cmd.replace("\\", "\\\\").replace('"', '\\"')
    return f'hl.dsp.exec_cmd("{esc_cmd}")'


def extract_description(opts_expr: str) -> str:
    if not opts_expr:
        return ""
    m = re.search(r'description\s*=\s*"((?:[^"\\]|\\.)*)"', opts_expr)
    return m.group(1) if m else ""


def friendly_label(action_expr: str, exec_cmd, desc: str) -> str:
    if desc:
        return desc
    if exec_cmd is not None:
        ipc = re.search(r"ipc\s+call\s+(\S+)\s+(\S+)", exec_cmd)
        if ipc:
            mod, fn = ipc.group(1), ipc.group(2)
            return f"{mod.capitalize()}: {fn}"
        base = os.path.basename(exec_cmd.split()[0]) if exec_cmd.split() else exec_cmd
        return exec_cmd if len(exec_cmd) <= 36 else base
    m = re.match(r"^hl\.dsp\.([a-zA-Z0-9_.]+)\((.*)\)$", action_expr.strip())
    if m:
        name = m.group(1)
        arg = m.group(2).strip()
        nice = {
            "window.close": "Close Window",
            "window.fullscreen": "Toggle Fullscreen",
            "window.drag": "Drag Window",
            "window.resize": "Resize Window",
            "window.move": f"Move Window ({arg})" if arg else "Move Window",
        }.get(name, name)
        return nice
    return action_expr


def detect_main_mod(lines) -> str:
    for line in lines:
        m = re.match(r'^\s*local\s+mainMod\s*=\s*"([^"]+)"', line)
        if m:
            return m.group(1)
    return "SUPER"


def parse_bind_line(line: str, line_num: int, main_mod: str):
    stripped = line.strip()
    if not stripped.startswith("hl.bind(") or not stripped.endswith(")"):
        return None
    inner = stripped[len("hl.bind("):-1]
    args = split_top_level_args(inner)
    if len(args) < 2:
        return None

    combo = eval_combo_expr(args[0], main_mod)
    action = args[1]
    opts = args[2] if len(args) >= 3 else ""
    exec_cmd = extract_exec_cmd(action)
    desc = extract_description(opts)
    is_mouse = ("mouse:" in combo) or ("mouse = true" in opts)

    return {
        "line": line_num,
        "combo": combo,
        "action": action,
        "execCmd": exec_cmd if exec_cmd is not None else "",
        "isExec": exec_cmd is not None,
        "description": desc,
        "label": friendly_label(action, exec_cmd, desc),
        "opts": opts,
        "isMouse": is_mouse,
    }


def read_lines():
    with open(LUA_PATH, "r", encoding="utf-8") as f:
        return f.readlines()


def write_lines_and_reload(lines):
    tmp = LUA_PATH + ".tmp"
    with open(tmp, "w", encoding="utf-8") as f:
        f.writelines(lines)
    os.replace(tmp, LUA_PATH)
    subprocess.run(["hyprctl", "reload"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def cmd_list():
    if not os.path.exists(LUA_PATH):
        print("[]")
        return
    lines = read_lines()
    main_mod = detect_main_mod(lines)
    items = []
    for idx, line in enumerate(lines, start=1):
        # Only top-level hl.bind lines (skip indented loop binds)
        if not line.startswith("hl.bind("):
            continue
        parsed = parse_bind_line(line, idx, main_mod)
        if parsed and not parsed["isMouse"]:
            items.append(parsed)
    print(json.dumps(items, ensure_ascii=False))


def cmd_update(line_num_str: str, new_combo: str, new_exec_cmd: str = None):
    line_num = int(line_num_str)
    lines = read_lines()
    if line_num < 1 or line_num > len(lines):
        print(json.dumps({"ok": False, "error": "Invalid line number"}))
        return

    main_mod = detect_main_mod(lines)
    orig = lines[line_num - 1]
    stripped = orig.strip()
    if not stripped.startswith("hl.bind(") or not stripped.endswith(")"):
        print(json.dumps({"ok": False, "error": "Target line is not hl.bind"}))
        return

    inner = stripped[len("hl.bind("):-1]
    args = split_top_level_args(inner)
    if len(args) < 2:
        print(json.dumps({"ok": False, "error": "Malformed hl.bind"}))
        return

    args[0] = format_combo_expr(new_combo, main_mod)
    if new_exec_cmd is not None and extract_exec_cmd(args[1]) is not None:
        args[1] = format_exec_cmd(new_exec_cmd)

    lines[line_num - 1] = f"hl.bind({', '.join(args)})\n"
    write_lines_and_reload(lines)
    print(json.dumps({"ok": True}))


def cmd_add(combo: str, exec_cmd: str, desc: str = ""):
    lines = read_lines()
    main_mod = detect_main_mod(lines)
    combo_expr = format_combo_expr(combo, main_mod)
    action_expr = format_exec_cmd(exec_cmd)

    if desc.strip():
        esc_desc = desc.strip().replace("\\", "\\\\").replace('"', '\\"')
        new_line = f'hl.bind({combo_expr}, {action_expr}, {{ description = "{esc_desc}" }})\n'
    else:
        new_line = f"hl.bind({combo_expr}, {action_expr})\n"

    insert_idx = len(lines)
    for i, line in enumerate(lines):
        if "WINDOW RULES" in line:
            insert_idx = max(0, i - 1)
            break

    lines.insert(insert_idx, new_line)
    write_lines_and_reload(lines)
    print(json.dumps({"ok": True}))


def cmd_delete(line_num_str: str):
    line_num = int(line_num_str)
    lines = read_lines()
    if line_num < 1 or line_num > len(lines) or not lines[line_num - 1].startswith("hl.bind("):
        print(json.dumps({"ok": False, "error": "Invalid bind line"}))
        return
    del lines[line_num - 1]
    write_lines_and_reload(lines)
    print(json.dumps({"ok": True}))


def main():
    if len(sys.argv) < 2:
        sys.exit(1)
    op = sys.argv[1]
    if op == "list":
        cmd_list()
    elif op == "update" and len(sys.argv) >= 4:
        cmd_update(sys.argv[2], sys.argv[3], sys.argv[4] if len(sys.argv) >= 5 else None)
    elif op == "add" and len(sys.argv) >= 4:
        cmd_add(sys.argv[2], sys.argv[3], sys.argv[4] if len(sys.argv) >= 5 else "")
    elif op == "delete" and len(sys.argv) >= 3:
        cmd_delete(sys.argv[2])
    else:
        print(json.dumps({"ok": False, "error": "Invalid arguments"}))
        sys.exit(1)


if __name__ == "__main__":
    main()
