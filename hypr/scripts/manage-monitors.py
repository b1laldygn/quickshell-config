#!/usr/bin/env python3
"""Read and update monitor configuration in hyprland-quickshell.lua and hyprland-quickshell.conf."""

import json
import os
import re
import subprocess
import sys

LUA_PATH = os.path.expanduser("~/.config/hypr/hyprland-quickshell.lua")
CONF_PATH = os.path.expanduser("~/.config/hypr/hyprland-quickshell.conf")


def get_live_monitors():
    try:
        res = subprocess.run(
            ["hyprctl", "monitors", "all", "-j"],
            capture_output=True,
            text=True,
            timeout=5,
        )
        if res.returncode == 0 and res.stdout.strip():
            data = json.loads(res.stdout)
            if isinstance(data, list):
                return data
    except Exception:
        pass
    return []


def parse_lua_monitors():
    """Parse hl.monitor({ ... }) blocks from hyprland-quickshell.lua."""
    configs = {}
    if not os.path.exists(LUA_PATH):
        return configs

    with open(LUA_PATH, "r", encoding="utf-8") as f:
        text = f.read()

    for m in re.finditer(r"hl\.monitor\(\s*\{(.*?)\}\s*\)", text, re.DOTALL):
        body = m.group(1)
        out_m = re.search(r'output\s*=\s*"([^"]*)"', body)
        if not out_m:
            continue
        output = out_m.group(1).strip()
        if not output:
            continue

        mode_m = re.search(r'mode\s*=\s*"([^"]*)"', body)
        pos_m = re.search(r'position\s*=\s*"([^"]*)"', body)
        scale_m = re.search(r"scale\s*=\s*([0-9]+(?:\.[0-9]+)?)", body)
        trans_m = re.search(r"transform\s*=\s*([0-7])", body)
        dis_m = re.search(r"disabled\s*=\s*(true|false)", body)

        configs[output] = {
            "mode": mode_m.group(1) if mode_m else "preferred",
            "position": pos_m.group(1) if pos_m else "auto",
            "scale": float(scale_m.group(1)) if scale_m else 1.0,
            "transform": int(trans_m.group(1)) if trans_m else 0,
            "disabled": (dis_m.group(1) == "true") if dis_m else False,
        }

    return configs


def clean_mode_str(raw: str) -> str:
    """Convert '1920x1080@120.03Hz' -> '1920x1080@120.03'."""
    s = raw.strip()
    if s.endswith("Hz"):
        s = s[:-2]
    return s


def cmd_list():
    live = get_live_monitors()
    saved = parse_lua_monitors()

    result = []
    seen = set()

    for mon in live:
        name = mon.get("name", "")
        if not name:
            continue
        seen.add(name)
        cfg = saved.get(name, {})

        raw_modes = mon.get("availableModes") or []
        modes = ["preferred"]
        for rm in raw_modes:
            cm = clean_mode_str(rm)
            if cm and cm not in modes:
                modes.append(cm)

        saved_mode = cfg.get("mode", "preferred")
        if saved_mode and saved_mode not in modes:
            modes.insert(1, saved_mode)

        live_scale = mon.get("scale", 1)
        try:
            live_scale = round(float(live_scale), 2)
        except Exception:
            live_scale = 1.0

        saved_scale = cfg.get("scale", live_scale)
        saved_pos = cfg.get("position", f"{mon.get('x', 0)}x{mon.get('y', 0)}")
        saved_transform = cfg.get("transform", int(mon.get("transform", 0)))
        saved_disabled = cfg.get("disabled", bool(mon.get("disabled", False)))

        result.append({
            "name": name,
            "description": mon.get("description") or f"{mon.get('make', '')} {mon.get('model', '')}".strip(),
            "width": int(mon.get("width", 0)),
            "height": int(mon.get("height", 0)),
            "refreshRate": round(float(mon.get("refreshRate", 60.0)), 2),
            "x": int(mon.get("x", 0)),
            "y": int(mon.get("y", 0)),
            "liveScale": live_scale,
            "liveTransform": int(mon.get("transform", 0)),
            "liveDisabled": bool(mon.get("disabled", False)),
            "focused": bool(mon.get("focused", False)),
            "connected": True,
            "availableModes": modes,
            "mode": saved_mode,
            "position": saved_pos,
            "scale": saved_scale,
            "transform": saved_transform,
            "disabled": saved_disabled,
        })

    # Include any saved monitor that is currently disconnected
    for name, cfg in saved.items():
        if name in seen:
            continue
        modes = ["preferred"]
        if cfg.get("mode") and cfg["mode"] not in modes:
            modes.append(cfg["mode"])
        result.append({
            "name": name,
            "description": "",
            "width": 0,
            "height": 0,
            "refreshRate": 0,
            "x": 0,
            "y": 0,
            "liveScale": cfg.get("scale", 1.0),
            "liveTransform": cfg.get("transform", 0),
            "liveDisabled": cfg.get("disabled", False),
            "focused": False,
            "connected": False,
            "availableModes": modes,
            "mode": cfg.get("mode", "preferred"),
            "position": cfg.get("position", "auto"),
            "scale": cfg.get("scale", 1.0),
            "transform": cfg.get("transform", 0),
            "disabled": cfg.get("disabled", False),
        })

    print(json.dumps(result, ensure_ascii=False))


def fmt_scale(val) -> str:
    try:
        f = float(val)
    except Exception:
        return "1"
    if abs(f - round(f)) < 1e-6:
        return str(int(round(f)))
    return f"{f:g}"


def build_lua_monitor_section(monitors):
    blocks = []
    for m in monitors:
        name = str(m.get("name", "")).strip()
        if not name:
            continue
        disabled = bool(m.get("disabled", False))
        mode = str(m.get("mode", "preferred")).strip() or "preferred"
        pos = str(m.get("position", "auto")).strip() or "auto"
        scale_str = fmt_scale(m.get("scale", 1))
        transform = int(m.get("transform", 0))

        lines = [
            "hl.monitor({",
            f'    output   = "{name}",',
        ]
        if disabled:
            lines.append("    disabled = true,")
        else:
            lines.append(f'    mode     = "{mode}",')
            lines.append(f'    position = "{pos}",')
            lines.append(f"    scale    = {scale_str},")
            if transform != 0:
                lines.append(f"    transform = {transform},")
        lines.append("})")
        blocks.append("\n".join(lines))

    # Fallback rule for any newly plugged monitor
    blocks.append(
        'hl.monitor({\n'
        '    output   = "",\n'
        '    mode     = "preferred",\n'
        '    position = "auto",\n'
        '    scale    = 1,\n'
        '})'
    )
    return "\n\n".join(blocks) + "\n"


def update_lua_file(monitors):
    if not os.path.exists(LUA_PATH):
        return
    with open(LUA_PATH, "r", encoding="utf-8") as f:
        text = f.read()

    new_section = build_lua_monitor_section(monitors)

    # Replace everything between the MONITORS header and the next section header (e.g. ENVIRONMENT VARIABLES)
    pattern = re.compile(
        r"(------------------\n---- MONITORS ----\n------------------\n\n)(.*?)(\n\n-------------------------------\n---- ENVIRONMENT VARIABLES ----)",
        re.DOTALL,
    )
    if pattern.search(text):
        updated = pattern.sub(lambda m: m.group(1) + new_section.rstrip("\n") + m.group(3), text, count=1)
    else:
        # Fallback: replace contiguous hl.monitor({...}) blocks from first to last
        all_matches = list(re.finditer(r"hl\.monitor\(\s*\{.*?\}\s*\)", text, re.DOTALL))
        if all_matches:
            start = all_matches[0].start()
            end = all_matches[-1].end()
            updated = text[:start] + new_section.rstrip("\n") + text[end:]
        else:
            updated = new_section + "\n" + text

    tmp = LUA_PATH + ".tmp"
    with open(tmp, "w", encoding="utf-8") as f:
        f.write(updated)
    os.replace(tmp, LUA_PATH)


def update_conf_file(monitors):
    if not os.path.exists(CONF_PATH):
        return
    with open(CONF_PATH, "r", encoding="utf-8") as f:
        lines = f.readlines()

    new_mon_lines = []
    for m in monitors:
        name = str(m.get("name", "")).strip()
        if not name:
            continue
        disabled = bool(m.get("disabled", False))
        mode = str(m.get("mode", "preferred")).strip() or "preferred"
        pos = str(m.get("position", "auto")).strip() or "auto"
        scale_str = fmt_scale(m.get("scale", 1))
        transform = int(m.get("transform", 0))
        if disabled:
            new_mon_lines.append(f"monitor={name},disable\n")
        else:
            line = f"monitor={name},{mode},{pos},{scale_str}"
            if transform != 0:
                line += f",transform,{transform}"
            new_mon_lines.append(line + "\n")
    new_mon_lines.append("monitor=,preferred,auto,1\n")

    # Strip existing top-level monitor= lines and insert new ones at the top
    rest = [ln for ln in lines if not re.match(r"^\s*monitor\s*=", ln)]
    updated = new_mon_lines + rest

    tmp = CONF_PATH + ".tmp"
    with open(tmp, "w", encoding="utf-8") as f:
        f.writelines(updated)
    os.replace(tmp, CONF_PATH)


def cmd_apply(payload_str: str):
    try:
        monitors = json.loads(payload_str)
        if not isinstance(monitors, list):
            raise ValueError("Expected list")
    except Exception as e:
        print(json.dumps({"ok": False, "error": str(e)}))
        sys.exit(1)

    # Safety check: at least one connected monitor must remain enabled
    connected = [m for m in monitors if m.get("connected", True)]
    if connected and all(bool(m.get("disabled", False)) for m in connected):
        print(json.dumps({"ok": False, "error": "Cannot disable all monitors"}))
        sys.exit(1)

    update_lua_file(monitors)
    update_conf_file(monitors)

    subprocess.run(["hyprctl", "reload"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    print(json.dumps({"ok": True}))


def main():
    if len(sys.argv) < 2:
        sys.exit(1)
    op = sys.argv[1]
    if op == "list":
        cmd_list()
    elif op == "apply" and len(sys.argv) >= 3:
        cmd_apply(sys.argv[2])
    else:
        print(json.dumps({"ok": False, "error": "Invalid arguments"}))
        sys.exit(1)


if __name__ == "__main__":
    main()
