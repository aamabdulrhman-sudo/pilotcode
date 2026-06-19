# PilotCode — Opencode 🤝 Openpilot

يدمج **PilotCode** وكيل الذكاء الاصطناعي [Opencode](https://github.com/opencode-ai/opencode) داخل [openpilot](https://github.com/commaai/openpilot) عشان تقدر تعطي توجيهات لنظام القيادة الذاتية على **comma four** عبر SSH.

## التثبيت بسطر واحد

ارفع مجلد `pilotcode/` كمستودع على GitHub، وشغّل على comma four:

```bash
bash -c "$(curl -fsSL https://raw.githubusercontent.com/<USER>/pilotcode/main/install.sh)"
```

السكريبت يسألك عن اسم المستخدم GitHub و مفتاح API.

أو مع متغيرات:

```bash
REPO_OWNER=<USER> ANTHROPIC_API_KEY=sk-ant-... bash -c "$(curl -fsSL https://raw.githubusercontent.com/<USER>/pilotcode/main/install.sh)"
```

## التشغيل

```bash
cd /data/openpilot && ./pilotcode/opencode.sh
```

أو بأمر مباشر:

```bash
cd /data/openpilot && ./pilotcode/opencode.sh -p "أعطني حالة النظام كاملة"
```

عبر SSH من أي جهاز:

```bash
ssh comma@<ip> "cd /data/openpilot && ./pilotcode/opencode.sh -p 'system status'"
```

## الأدوات (MCP)

| الأمر | الوظيفة |
|-------|---------|
| `list_services` | عرض خدمات openpilot وحالتها |
| `service_status` | عرض العمليات الجارية |
| `get_param` | قراءة بارامتر |
| `set_param` | تغيير بارامتر |
| `list_params` | عرض كل البارامترات |
| `restart_service` | إعادة تشغيل خدمة |
| `recent_logs` | آخر السجلات |
| `system_info` | معلومات النظام |
| `network_info` | معلومات الشبكة |

## الهندسة

```
SSH → Opencode → MCP Server → openpilot
               → Bash/Edit tools
```

## رفع المستودع على GitHub

```bash
cd /tmp/pilotcode-standalone  # أو المجلد اللي عنده الملفات
git init
git add -A
git commit -m "PilotCode — opencode for openpilot"
gh repo create pilotcode --public --source=. --push
# أو:
# git remote add origin https://github.com/<USER>/pilotcode.git
# git push -u origin main
```
