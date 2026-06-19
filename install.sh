#!/bin/bash
# PilotCode Installer — تثبيت Opencode داخل Openpilot
#
# الاستخدام (على comma four):
#
#   1. ارفع مجلد pilotcode/ كمستودع منفصل على GitHub
#   2. شغّل على comma four:
#
#      bash -c "$(curl -fsSL https://raw.githubusercontent.com/<USER>/pilotcode/main/install.sh)"
#

set -e

# ─── ألوان ───────────────────────────────────────────────────
RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'; CYAN='\033[0;36m'; NC='\033[0m'
info()  { echo -e "${GREEN}✓${NC} $1"; }
warn()  { echo -e "${YELLOW}⚠${NC} $1"; }
err()   { echo -e "${RED}✗${NC} $1"; }
prompt() { echo -ne "${CYAN}$1${NC} "; }

# ─── استقبال الإعدادات من البيئة ──────────────────────────────
REPO_BRANCH="${REPO_BRANCH:-main}"

# ─── هل نحن داخل نسخة محلية؟ ─────────────────────────────────
LOCAL=false
SCRIPT_DIR="$(cd "$(dirname "$0")" 2>/dev/null && pwd)"
if [ -f "$SCRIPT_DIR/.opencode.json" ] && [ -f "$SCRIPT_DIR/opencode.sh" ]; then
    LOCAL=true
fi

echo ""
echo "============================================"
echo "  PilotCode Installer"
echo "  Opencode داخل Openpilot"
echo "============================================"
echo ""

# ─── معرفة اسم المستخدم GitHub ────────────────────────────────
detect_owner_from_git() {
    local url
    url=$(git config --get remote.origin.url 2>/dev/null) || return 1
    echo "$url" | sed 's|.*github.com[/:]||;s|/.*||'
}

REPO_OWNER="${REPO_OWNER:-$(detect_owner_from_git)}"

if [ -z "$REPO_OWNER" ] || [ "$REPO_OWNER" = "your-username" ]; then
    echo "لم يتم التعرف على اسم مستخدم GitHub."
    echo ""
    prompt "📦 ما اسم مستخدم GitHub اللي رفعت عليه المستودع؟"
    read -r input_owner
    REPO_OWNER="${input_owner:-$REPO_OWNER}"
fi

if [ -z "$REPO_OWNER" ] || [ "$REPO_OWNER" = "your-username" ]; then
    err "ما أدخلت اسم مستخدم. الطريقتين:"
    echo "  1. REPO_OWNER=username bash -c \"\$(curl -fsSL ...)\""
    echo "  2. ارفع المستودع أولاً ثم ارجع شغّل السكريبت"
    exit 1
fi

REPO_NAME="${REPO_NAME:-pilotcode}"

if $LOCAL; then
    RAW_BASE=""  # لا نحتاج URLs
    info "وضع محلي: نقرأ الملفات من $SCRIPT_DIR"
else
    RAW_BASE="https://raw.githubusercontent.com/$REPO_OWNER/$REPO_NAME/$REPO_BRANCH"
    info "سيتم التحميل من: $REPO_OWNER/$REPO_NAME ($REPO_BRANCH)"
fi

# ─── اكتشاف المعمارية ─────────────────────────────────────────
detect_arch() {
    case "$(uname -m)" in
        aarch64|arm64) echo "arm64" ;;
        x86_64|amd64)  echo "amd64" ;;
        *)             echo "$(uname -m)" ;;
    esac
}
ARCH=$(detect_arch)
IS_TICI=$([ -f /TICI ] && echo "true" || echo "false")

echo "  🖥  المعمارية: $ARCH"
echo "  📟 الجهاز:    $([ "$IS_TICI" = "true" ] && echo 'comma four' || echo 'PC')"
echo ""

OPENPILOT_DIR="/data/openpilot"
PILOTCODE_DIR="$OPENPILOT_DIR/pilotcode"

# ─── إنشاء المجلدات ──────────────────────────────────────────
mkdir -p "$PILOTCODE_DIR/bin" "$PILOTCODE_DIR/mcp" "$PILOTCODE_DIR/context"

# ─── تحميل أو نسخ الملفات ─────────────────────────────────────
download_file() {
    local url="$1" out="$2" desc="$3"
    echo -n "  تحميل $desc... "
    if curl -fsSL "$url" -o "$out" 2>/dev/null; then
        echo -e "${GREEN}تم${NC}"
    else
        echo -e "${RED}فشل${NC}"
        return 1
    fi
}

copy_file() {
    local src="$1" out="$2" desc="$3"
    echo -n "  نسخ $desc... "
    cp "$src" "$out" 2>/dev/null && echo -e "${GREEN}تم${NC}" || { echo -e "${RED}فشل${NC}"; return 1; }
}

put_file() {
    if $LOCAL; then
        copy_file "$SCRIPT_DIR/$1" "$2" "$3"
    else
        download_file "$RAW_BASE/$1" "$2" "$3"
    fi
}

echo ""
echo "1. تثبيت ملفات PilotCode..."

put_file ".opencode.json"           "$PILOTCODE_DIR/.opencode.json"           "الإعدادات"
put_file "opencode.sh"              "$PILOTCODE_DIR/opencode.sh"              "المشغّل"
put_file "pilotcode_process.py"     "$PILOTCODE_DIR/pilotcode_process.py"     "العملية المدارة"
put_file "__init__.py"              "$PILOTCODE_DIR/__init__.py"              "package init"
put_file "README.md"                "$PILOTCODE_DIR/README.md"                "الشرح"
put_file "context/openpilot.md"     "$PILOTCODE_DIR/context/openpilot.md"     "سياق النظام"
put_file "mcp/openpilot_server.py"  "$PILOTCODE_DIR/mcp/openpilot_server.py"  "MCP server"

chmod +x "$PILOTCODE_DIR/opencode.sh" 2>/dev/null || true

echo ""
echo "2. تثبيت ثنائي Opencode..."

# اختر الثنائي المناسب
BINARY_SRC="bin/opencode"
DEST_BIN="$PILOTCODE_DIR/bin/opencode"
if [ "$ARCH" = "amd64" ]; then
    BINARY_SRC="bin/opencode-local"
    DEST_BIN="$PILOTCODE_DIR/bin/opencode-local"
fi

if $LOCAL; then
    copy_file "$SCRIPT_DIR/$BINARY_SRC" "$DEST_BIN" "Opencode ($ARCH)"
else
    download_file "$RAW_BASE/$BINARY_SRC" "$DEST_BIN" "Opencode ($ARCH)"
fi
chmod +x "$DEST_BIN" 2>/dev/null || true
ln -sf "$DEST_BIN" "$PILOTCODE_DIR/bin/opencode" 2>/dev/null || true

if [ -f "$DEST_BIN" ]; then
    info "✅ ثنائي Opencode جاهز"
else
    warn "لم يتم تحميل Opencode. شغّل لاحقًا: ./pilotcode/build.sh <المسار>"
fi

# ─── إعداد مفتاح API ─────────────────────────────────────────
API_KEY="${ANTHROPIC_API_KEY:-${OPENAI_API_KEY:-}}"

echo ""
echo "3. إعداد مفتاح API..."

if [ -n "$API_KEY" ]; then
    cat > "$HOME/.pilotcode_env" << EOF
ANTHROPIC_API_KEY=$API_KEY
EOF
    chmod 600 "$HOME/.pilotcode_env"
    info "تم حفظ مفتاح API في ~/.pilotcode_env"

    if ! grep -q "pilotcode_env" "$HOME/.bashrc" 2>/dev/null; then
        echo "source ~/.pilotcode_env 2>/dev/null" >> "$HOME/.bashrc"
    fi
else
    prompt "🔑 أدخل مفتاح API (Anthropic Claude) أو اضغط Enter للتخطّي:"
    read -r user_key
    if [ -n "$user_key" ]; then
        API_KEY="$user_key"
        cat > "$HOME/.pilotcode_env" << EOF
ANTHROPIC_API_KEY=$API_KEY
EOF
        chmod 600 "$HOME/.pilotcode_env"
        info "تم حفظ المفتاح"
    else
        warn "تذكّر تضبط المفتاح لاحقًا: echo 'export ANTHROPIC_API_KEY=sk-...' >> ~/.pilotcode_env"
    fi
fi

# ─── تكامل مع openpilot ──────────────────────────────────────
if [ "$IS_TICI" = "true" ]; then
    echo ""
    echo "4. تكامل مع openpilot..."

    CONFIG_FILE="$OPENPILOT_DIR/system/manager/process_config.py"
    if [ -f "$CONFIG_FILE" ]; then
        if grep -q "pilotcode" "$CONFIG_FILE" 2>/dev/null; then
            sed -i '/pilotcode/s/enabled=False/enabled=True/' "$CONFIG_FILE"
            info "تم تفعيل pilotcode في process_config.py"
        else
            warn "pilotcode غير موجود في process_config.py — أضفه يدويًا"
        fi
    fi

    if command -v systemctl &>/dev/null; then
        echo ""
        echo "5. تثبيت systemd service..."
        sudo tee /etc/systemd/system/pilotcode.service > /dev/null << EOF
[Unit]
Description=PilotCode Agent (opencode for openpilot)
After=network.target

[Service]
Type=simple
User=$USER
WorkingDirectory=$OPENPILOT_DIR
EnvironmentFile=$HOME/.pilotcode_env
ExecStart=$PILOTCODE_DIR/opencode.sh -p 'PilotCode ready.'
Restart=on-failure
RestartSec=5

[Install]
WantedBy=multi-user.target
EOF
        sudo systemctl daemon-reload
        info "systemd service installed: pilotcode.service"
    fi
fi

# ─── الخلاصة ──────────────────────────────────────────────────
echo ""
echo "============================================"
echo -e "${GREEN}✓ تم تثبيت PilotCode بنجاح${NC}"
echo "============================================"
echo ""
echo "للتشغيل:"
echo "  cd /data/openpilot && ./pilotcode/opencode.sh"
echo ""

# ─── تشغيل مباشر (فقط إذا كان الوضع تفاعلي) ─────────────────────
if [ -t 0 ] && [ "$1" != "--no-run" ]; then
    prompt "هل تريد تشغيل Opencode الآن؟ (y/n)"
    read -r answer
    if [ "$answer" = "y" ] || [ "$answer" = "Y" ]; then
        cd "$OPENPILOT_DIR" 2>/dev/null && exec ./pilotcode/opencode.sh
    fi
fi
