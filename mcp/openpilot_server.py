#!/usr/bin/env python3
"""
Openpilot MCP Server — يربط Opencode بنظام openpilot.

يوفر أدوات لـ:
  - الاطلاع على حالة النظام والعمليات
  - قراءة/تعديل البارامترات (Params)
  - قراءة السجلات
  - إعادة تشغيل الخدمات
  - تشغيل التحليل والتشخيص

بروتوكول: MCP (Model Context Protocol) عبر stdio
"""
from __future__ import annotations

import json
import os
import subprocess
import sys
from typing import Any

# --- تكامل openpilot ---
OPENPILOT_DIR = os.environ.get("OPENPILOT_DIR", "/data/openpilot")
PARAMS_PATH = os.environ.get("OPENPILOT_PARAMS", "/data/params")


def _import_openpilot():
    """يضيف openpilot للمسار ويستورد الوحدات المطلوبة."""
    sys.path.insert(0, OPENPILOT_DIR)
    try:
        from openpilot.common.params import Params
        return Params()
    except ImportError:
        return None


def _run(cmd: list[str], timeout: int = 30) -> str:
    try:
        r = subprocess.run(cmd, capture_output=True, text=True, timeout=timeout)
        return r.stdout or r.stderr
    except Exception as e:
        return f"Error: {e}"


# --- الأدوات (Tools) ---

def tool_list_services() -> list[dict]:
    """يعرض كل الخدمات المدارة وحالتها."""
    out = _run(["python3", "-c", """
import sys
sys.path.insert(0, '/data/openpilot')
from openpilot.system.manager.process_config import managed_processes
for name, p in sorted(managed_processes.items()):
    print(f"{name}|{p.py_module or ''}|{p.exec_path or ''}|{p.should_run.__name__ if hasattr(p, 'should_run') else 'always_run'}|{getattr(p, 'enabled', True)}")
"""])
    services = []
    for line in out.strip().split("\n"):
        if "|" in line:
            parts = line.split("|")
            services.append({
                "name": parts[0],
                "module": parts[1],
                "exec": parts[2],
                "condition": parts[3],
                "enabled": parts[4] == "True",
            })
    return services


def tool_service_status() -> list[dict]:
    """حالة العمليات الجارية."""
    out = _run(["python3", "-c", """
import os, subprocess
r = subprocess.run(['ps', 'aux', '--sort=-%mem'], capture_output=True, text=True)
lines = r.stdout.strip().split('\\n')
for l in lines[:30]:
    print(l)
"""])
    processes = []
    for line in out.strip().split("\n")[1:]:
        parts = line.split(None, 10)
        if len(parts) >= 11:
            processes.append({
                "user": parts[0],
                "pid": parts[1],
                "cpu": parts[2],
                "mem": parts[3],
                "command": parts[10][:80],
            })
    return processes


def tool_get_param(key: str) -> dict:
    """يقرأ قيمة بارامتر."""
    params = _import_openpilot()
    if params is None:
        # Fallback: قراءة من ملف
        path = os.path.join(PARAMS_PATH, key)
        if os.path.exists(path):
            with open(path) as f:
                return {"key": key, "value": f.read().strip()}
        return {"key": key, "value": None, "error": "not found"}
    try:
        val = params.get(key)
        return {"key": key, "value": val.decode() if val else None}
    except Exception as e:
        return {"key": key, "error": str(e)}


def tool_set_param(key: str, value: str) -> dict:
    """يضبط قيمة بارامتر."""
    params = _import_openpilot()
    if params is None:
        path = os.path.join(PARAMS_PATH, key)
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, "w") as f:
            f.write(value)
        return {"key": key, "value": value, "saved": True}
    try:
        params.put(key, value.encode())
        return {"key": key, "value": value, "saved": True}
    except Exception as e:
        return {"key": key, "error": str(e)}


def tool_list_params() -> list[str]:
    """يرجع قائمة بكل المفاتيح."""
    params = _import_openpilot()
    if params is None:
        keys = []
        if os.path.exists(PARAMS_PATH):
            keys = os.listdir(PARAMS_PATH)
        return keys
    try:
        return params.all_keys()
    except Exception:
        path = os.path.join(PARAMS_PATH)
        if os.path.exists(path):
            return os.listdir(path)
        return []


def tool_restart_service(service: str) -> dict:
    """يعيد تشغيل خدمة معينة."""
    pid = _run(["pgrep", "-f", service]).strip()
    if pid:
        _run(["kill", "-SIGINT", pid])
        return {"service": service, "action": "restart", "pid": pid}
    return {"service": service, "error": "not running"}


def tool_recent_logs(lines: int = 20) -> str:
    """يقرأ آخر أسطر من سجل النظام."""
    logs = []
    log_files = [
        "/data/logs/service.log",
        "/data/logs/controlsd.log",
        "/data/logs/camerad.log",
    ]
    for f in log_files:
        if os.path.exists(f):
            out = _run(["tail", f"-{lines}", f])
            logs.append(f"=== {f} ===\n{out}")
    # systemd
    out = _run(["journalctl", "-u", "openpilot", "-n", str(lines), "--no-pager"])
    if out:
        logs.append(f"=== journalctl ===\n{out}")
    return "\n\n".join(logs)


def tool_system_info() -> dict:
    """معلومات النظام."""
    return {
        "hostname": _run(["hostname"]).strip(),
        "kernel": _run(["uname", "-a"]).strip(),
        "disk": _run(["df", "-h", "/data"]).strip(),
        "memory": _run(["free", "-h"]).strip(),
        "uptime": _run(["uptime"]).strip(),
        "temperature": _run(["cat", "/sys/class/thermal/thermal_zone0/temp"]).strip(),
    }


def tool_get_network_info() -> dict:
    """معلومات الشبكة."""
    return {
        "ip": _run(["hostname", "-I"]).strip(),
        "wifi": _run(["iwconfig", "wlan0"]).strip() if os.path.exists("/sys/class/net/wlan0") else "N/A",
        "modem": _run(["mmcli", "-L"]).strip() if os.path.exists("/usr/bin/mmcli") else "N/A",
    }


# --- MCP Protocol ---

TOOLS = {
    "list_services": {
        "fn": tool_list_services,
        "description": "List all managed openpilot services and their status",
        "parameters": {},
    },
    "service_status": {
        "fn": tool_service_status,
        "description": "Show running process status on the device",
        "parameters": {},
    },
    "get_param": {
        "fn": tool_get_param,
        "description": "Get an openpilot parameter value by key",
        "parameters": {
            "key": {"type": "string", "description": "Parameter key name"},
        },
    },
    "set_param": {
        "fn": tool_set_param,
        "description": "Set an openpilot parameter value",
        "parameters": {
            "key": {"type": "string", "description": "Parameter key name"},
            "value": {"type": "string", "description": "Value to set"},
        },
    },
    "list_params": {
        "fn": tool_list_params,
        "description": "List all available parameter keys",
        "parameters": {},
    },
    "restart_service": {
        "fn": tool_restart_service,
        "description": "Restart an openpilot service by name",
        "parameters": {
            "service": {"type": "string", "description": "Service name to restart"},
        },
    },
    "recent_logs": {
        "fn": tool_recent_logs,
        "description": "Read recent system and service logs",
        "parameters": {
            "lines": {"type": "number", "description": "Number of lines to read", "default": 20},
        },
    },
    "system_info": {
        "fn": tool_system_info,
        "description": "Get system information (disk, memory, temp, uptime)",
        "parameters": {},
    },
    "network_info": {
        "fn": tool_get_network_info,
        "description": "Get network connectivity information",
        "parameters": {},
    },
}


def handle_request(request: dict) -> dict:
    req_id = request.get("id", 0)
    method = request.get("method", "")

    if method == "initialize":
        return {
            "id": req_id,
            "result": {
                "protocolVersion": "2025-03-26",
                "capabilities": {
                    "tools": {
                        "listChanged": False,
                    },
                },
                "serverInfo": {
                    "name": "openpilot-mcp",
                    "version": "1.0.0",
                },
            },
        }

    elif method == "tools/list":
        tool_list = []
        for name, info in TOOLS.items():
            tool_list.append({
                "name": name,
                "description": info["description"],
                "inputSchema": {
                    "type": "object",
                    "properties": info["parameters"],
                },
            })
        return {"id": req_id, "result": {"tools": tool_list}}

    elif method == "tools/call":
        name = request.get("params", {}).get("name", "")
        args = request.get("params", {}).get("arguments", {})
        tool = TOOLS.get(name)
        if not tool:
            return {
                "id": req_id,
                "error": {"code": -32601, "message": f"Tool not found: {name}"},
            }
        try:
            result = tool["fn"](**args)
            return {
                "id": req_id,
                "result": {
                    "content": [
                        {"type": "text", "text": json.dumps(result, indent=2, ensure_ascii=False)}
                    ],
                },
            }
        except Exception as e:
            return {
                "id": req_id,
                "error": {"code": -32603, "message": str(e)},
            }

    elif method == "notifications/initialized":
        return {}

    return {"id": req_id, "error": {"code": -32601, "message": f"Method not found: {method}"}}


def main():
    """MCP server loop — stdin/stdout JSON-RPC."""
    for line in sys.stdin:
        line = line.strip()
        if not line:
            continue
        try:
            request = json.loads(line)
            response = handle_request(request)
            sys.stdout.write(json.dumps(response, ensure_ascii=False) + "\n")
            sys.stdout.flush()
        except json.JSONDecodeError:
            continue


if __name__ == "__main__":
    main()
