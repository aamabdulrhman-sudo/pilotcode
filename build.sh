#!/bin/bash
# Build opencode for openpilot (ARM64 cross-compilation)
# Usage: ./pilotcode/build.sh [path-to-opencode-source]
#
# إذا ما حددت مسار، يفترض أن opencode في sibling directory:
#   ../opencode/

set -e
DIR="$(cd "$(dirname "$0")/.." && pwd)"
OPENCODE_SRC="${1:-$(cd "$DIR/../opencode" 2>/dev/null && pwd)}"
GO_VERSION="1.24.0"
BIN_DIR="$DIR/pilotcode/bin"

if [ ! -d "$OPENCODE_SRC" ] || [ ! -f "$OPENCODE_SRC/main.go" ]; then
  echo "❌ لا يمكن إيجاد مصدر Opencode في: $OPENCODE_SRC"
  echo ""
  echo "الاستخدام: $0 <path-to-opencode-source>"
  echo "مثال: $0 /home/user/opencode"
  exit 1
fi

TARGET_OS="linux"
TARGET_ARCH="arm64"

mkdir -p "$BIN_DIR"

echo "=== Building opencode for $TARGET_OS/$TARGET_ARCH ==="
echo "  المصدر: $OPENCODE_SRC"
echo ""

GO_ROOT="/tmp/go-$TARGET_ARCH"
if [ ! -f "$GO_ROOT/bin/go" ]; then
    echo "Downloading Go $GO_VERSION for $TARGET_ARCH..."
    curl -sL "https://go.dev/dl/go$GO_VERSION.linux-amd64.tar.gz" -o /tmp/go-amd64.tar.gz
    tar -C /tmp -xzf /tmp/go-amd64.tar.gz
    mv /tmp/go "$GO_ROOT"
fi

cd "$OPENCODE_SRC"
GOOS=$TARGET_OS GOARCH=$TARGET_ARCH \
    GOROOT="$GO_ROOT" \
    GOPATH="/tmp/gopath" \
    GOMODCACHE="/tmp/gopath/pkg/mod" \
    CGO_ENABLED=0 \
    "$GO_ROOT/bin/go" build \
    -ldflags="-s -w" \
    -o "$BIN_DIR/opencode" .

echo "✅ Built: $BIN_DIR/opencode"
ls -lh "$BIN_DIR/opencode"

LOCAL_ARCH=$(uname -m)
if [ "$LOCAL_ARCH" = "x86_64" ]; then
    echo ""
    echo "=== Building opencode for $TARGET_OS/amd64 (local test) ==="
    GOOS=$TARGET_OS GOARCH=amd64 \
        GOROOT="$GO_ROOT" \
        GOPATH="/tmp/gopath" \
        GOMODCACHE="/tmp/gopath/pkg/mod" \
        CGO_ENABLED=0 \
        "$GO_ROOT/bin/go" build \
        -ldflags="-s -w" \
        -o "$BIN_DIR/opencode-local" .
    ls -lh "$BIN_DIR/opencode-local"
fi

echo ""
echo "=== Build complete ==="
