#!/usr/bin/env python3
"""
PilotCode Process — يدمج Opencode داخل openpilot.

يعمل كعملية مدارة ضمن system/manager/manager.py.
يمكن تشغيله في وضع:
  - service: خلفية يستقبل تعليمات عبر MCP
  - interactive: واجهة تفاعلية (يتطلب terminal)
"""
from __future__ import annotations

import os
import subprocess
import sys
import time

OPENPILOT_DIR = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
PILOTCODE_DIR = os.path.join(OPENPILOT_DIR, "pilotcode")
OPencode_BIN = os.path.join(PILOTCODE_DIR, "bin", "opencode")


def check_config() -> bool:
    """يتأكد من وجود ملف الإعدادات والمكتبات."""
    config = os.path.join(PILOTCODE_DIR, ".opencode.json")
    if not os.path.exists(config):
        print(f"[pilotcode] ❌ الإعدادات مفقودة: {config}")
        return False
    if not os.path.exists(OPencode_BIN):
        print(f"[pilotcode] ❌ opencode غير موجود: {OPencode_BIN}")
        return False
    return True


def get_api_key() -> str | None:
    """يقرأ مفتاح API من البيئة."""
    for key in ("ANTHROPIC_API_KEY", "OPENAI_API_KEY", "GEMINI_API_KEY"):
        val = os.environ.get(key)
        if val:
            return val
    # محاولة من ملف
    env_file = os.path.join(os.path.expanduser("~"), ".pilotcode_env")
    if os.path.exists(env_file):
        with open(env_file) as f:
            for line in f:
                if "=" in line:
                    k, v = line.strip().split("=", 1)
                    os.environ[k] = v
    for key in ("ANTHROPIC_API_KEY", "OPENAI_API_KEY", "GEMINI_API_KEY"):
        val = os.environ.get(key)
        if val:
            return val
    return None


def wait_for_api_key(timeout: int = 30) -> str | None:
    """ينتظر مفتاح API لمدة محددة."""
    for _ in range(timeout):
        key = get_api_key()
        if key:
            return key
        time.sleep(1)
    return None


def run_service():
    """تشغيل opencode في وضع الخدمة (غير تفاعلي)."""
    if not check_config():
        return

    api_key = get_api_key() or wait_for_api_key()
    if not api_key:
        print("[pilotcode] ❌ لم يتم توفير مفتاح API. أخرج.")
        return

    print(f"[pilotcode] ✅ Opencode جاهز (مفتاح API: موجود)")
    print(f"[pilotcode] 📁 المسار: {OPENPILOT_DIR}")
    print(f"[pilotcode] 🔌 MCP server: /data/openpilot/pilotcode/mcp/openpilot_server.py")

    # تشغيل opencode في وضع non-interactive مع استماع لـ MCP
    # في الإصدارات المستقبلية: نستخدم واجهة MCP مباشرة
    cmd = [
        OPencode_BIN,
        "-c", OPENPILOT_DIR,
        "-p",
        "أنت مساعد PilotCode المدمج في openpilot على جهاز comma four.\n"
        "مهمتك: مراقبة النظام، تحليل المشاكل، تنفيذ التعديلات.\n"
        "المستخدم سيعطيك توجيهات عبر SSH. استعد.\n"
        f"المسار الحالي: {OPENPILOT_DIR}\n"
        "أرسل لي تأكيد أنك جاهز."
    ]

    try:
        subprocess.run(cmd, cwd=OPENPILOT_DIR)
    except Exception as e:
        print(f"[pilotcode] ❌ خطأ: {e}")


def run_interactive():
    """تشغيل opencode في الوضع التفاعلي (عبر SSH)."""
    if not check_config():
        sys.exit(1)

    cmd = [OPencode_BIN, "-c", OPENPILOT_DIR]
    os.execvp(cmd[0], cmd)


def main():
    mode = sys.argv[1] if len(sys.argv) > 1 else "service"
    if mode == "interactive":
        run_interactive()
    else:
        run_service()


if __name__ == "__main__":
    main()
