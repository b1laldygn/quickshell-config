#!/usr/bin/env python3
"""Read and update hypridle.conf (screen lock, screen off / DPMS, and suspend timeouts)."""

import json
import os
import re
import subprocess
import sys

IDLE_PATH = os.path.expanduser("~/.config/hypr/hypridle.conf")

DEFAULT_STATE = {
    "idleEnabled": True,
    "lockBeforeSleep": True,
    "lockEnabled": True,
    "lockTimeout": 300,
    "dpmsEnabled": True,
    "dpmsTimeout": 330,
    "suspendEnabled": True,
    "suspendTimeout": 900,
}


def is_hypridle_running() -> bool:
    res = subprocess.run(["pgrep", "-x", "hypridle"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    return res.returncode == 0


def parse_idle_conf():
    state = dict(DEFAULT_STATE)
    state["hypridleRunning"] = is_hypridle_running()

    if not os.path.exists(IDLE_PATH):
        return state

    with open(IDLE_PATH, "r", encoding="utf-8") as f:
        text = f.read()

    # Check general block for before_sleep_cmd
    gen_m = re.search(r"general\s*\{(.*?)\}", text, re.DOTALL)
    if gen_m:
        gen_body = gen_m.group(1)
        has_before_sleep = any(
            ln.strip().startswith("before_sleep_cmd") and "lock" in ln
            for ln in gen_body.splitlines()
            if not ln.strip().startswith("#")
        )
        state["lockBeforeSleep"] = has_before_sleep

    # Parse listener blocks
    found_lock = False
    found_dpms = False
    found_suspend = False

    for lm in re.finditer(r"listener\s*\{(.*?)\}", text, re.DOTALL):
        body = lm.group(1)
        active_lines = [ln.strip() for ln in body.splitlines() if ln.strip() and not ln.strip().startswith("#")]
        joined = "\n".join(active_lines)

        t_m = re.search(r"timeout\s*=\s*(\d+)", joined)
        if not t_m:
            continue
        timeout_val = int(t_m.group(1))

        if "lock" in joined and "dpms" not in joined and "suspend" not in joined:
            found_lock = True
            state["lockEnabled"] = True
            state["lockTimeout"] = timeout_val
        elif "dpms" in joined:
            found_dpms = True
            state["dpmsEnabled"] = True
            state["dpmsTimeout"] = timeout_val
        elif "suspend" in joined:
            found_suspend = True
            state["suspendEnabled"] = True
            state["suspendTimeout"] = timeout_val

    state["lockEnabled"] = found_lock
    state["dpmsEnabled"] = found_dpms
    state["suspendEnabled"] = found_suspend
    state["idleEnabled"] = state["hypridleRunning"] or found_lock or found_dpms or found_suspend

    return state


def fmt_duration_tr(sec: int) -> str:
    if sec % 60 == 0:
        return f"{sec // 60} dakika"
    mins = sec // 60
    rem = sec % 60
    if mins == 0:
        return f"{rem} saniye"
    return f"{mins} dakika {rem} saniye"


def build_idle_conf(cfg: dict) -> str:
    lock_before = bool(cfg.get("lockBeforeSleep", True))
    lock_enabled = bool(cfg.get("lockEnabled", True))
    lock_timeout = max(30, int(cfg.get("lockTimeout", 300)))
    dpms_enabled = bool(cfg.get("dpmsEnabled", True))
    dpms_timeout = max(30, int(cfg.get("dpmsTimeout", 330)))
    suspend_enabled = bool(cfg.get("suspendEnabled", True))
    suspend_timeout = max(60, int(cfg.get("suspendTimeout", 900)))

    lines = [
        "general {",
        "    lock_cmd = quickshell -c myconfig ipc call lock lock",
    ]
    if lock_before:
        lines.append("    before_sleep_cmd = quickshell -c myconfig ipc call lock lock")
    lines.append(
        "    after_sleep_cmd = hyprctl dispatch \"hl.dsp.dpms({ action = 'on' })\" 2>/dev/null || hyprctl dispatch dpms on"
    )
    lines.append("}")
    lines.append("")

    if lock_enabled:
        lines.extend([
            f"# {fmt_duration_tr(lock_timeout)}: ekranı kilitle",
            "listener {",
            f"    timeout = {lock_timeout}",
            "    on-timeout = quickshell -c myconfig ipc call lock lock",
            "}",
            "",
        ])

    if dpms_enabled:
        lines.extend([
            f"# {fmt_duration_tr(dpms_timeout)}: ekranı kapat (DPMS off)",
            "listener {",
            f"    timeout = {dpms_timeout}",
            "    on-timeout = hyprctl dispatch \"hl.dsp.dpms({ action = 'off' })\" 2>/dev/null || hyprctl dispatch dpms off",
            "    on-resume = hyprctl dispatch \"hl.dsp.dpms({ action = 'on' })\" 2>/dev/null || hyprctl dispatch dpms on",
            "}",
            "",
        ])

    if suspend_enabled:
        lines.extend([
            f"# {fmt_duration_tr(suspend_timeout)}: sistemi uyku moduna al (suspend)",
            "listener {",
            f"    timeout = {suspend_timeout}",
            "    on-timeout = systemctl suspend",
            "}",
            "",
        ])

    return "\n".join(lines)


def restart_hypridle(should_run: bool):
    subprocess.run(["pkill", "-x", "hypridle"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    if should_run:
        try:
            subprocess.Popen(
                ["hypridle"],
                stdin=subprocess.DEVNULL,
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
                start_new_session=True,
            )
        except Exception:
            pass


def cmd_get():
    print(json.dumps(parse_idle_conf(), ensure_ascii=False))


def cmd_set(payload_str: str):
    try:
        cfg = json.loads(payload_str)
        if not isinstance(cfg, dict):
            raise ValueError("Expected object")
    except Exception as e:
        print(json.dumps({"ok": False, "error": str(e)}))
        sys.exit(1)

    content = build_idle_conf(cfg)
    tmp = IDLE_PATH + ".tmp"
    with open(tmp, "w", encoding="utf-8") as f:
        f.write(content)
    os.replace(tmp, IDLE_PATH)

    idle_enabled = bool(cfg.get("idleEnabled", True))
    any_listener = bool(cfg.get("lockEnabled", False)) or bool(cfg.get("dpmsEnabled", False)) or bool(cfg.get("suspendEnabled", False)) or bool(cfg.get("lockBeforeSleep", False))
    restart_hypridle(idle_enabled and any_listener)

    print(json.dumps({"ok": True, "hypridleRunning": is_hypridle_running()}))


def main():
    if len(sys.argv) < 2:
        sys.exit(1)
    op = sys.argv[1]
    if op == "get":
        cmd_get()
    elif op == "set" and len(sys.argv) >= 3:
        cmd_set(sys.argv[2])
    else:
        print(json.dumps({"ok": False, "error": "Invalid arguments"}))
        sys.exit(1)


if __name__ == "__main__":
    main()
