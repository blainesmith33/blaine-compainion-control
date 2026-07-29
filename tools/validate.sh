#!/usr/bin/env sh

set -eu

REPO_ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
ADDON_NAME="BlaineCompAInionControl"
ADDON_DIR="$REPO_ROOT/$ADDON_NAME"
TOC_FILE="$ADDON_DIR/$ADDON_NAME.toc"
LUA_FILE="$ADDON_DIR/$ADDON_NAME.lua"

fail() {
    echo "ERROR: $*" >&2
    exit 1
}

[ -d "$ADDON_DIR" ] || fail "Missing addon directory: $ADDON_NAME"
[ -f "$TOC_FILE" ] || fail "Missing TOC file: $TOC_FILE"
[ -f "$LUA_FILE" ] || fail "Missing Lua file: $LUA_FILE"

grep -Fqx "## Interface: 30300" "$TOC_FILE" ||
    fail "TOC must declare Interface 30300"
grep -Fqx "## SavedVariables: BlaineCompAInionControlDB" "$TOC_FILE" ||
    fail "TOC SavedVariables declaration is missing or incorrect"

TOC_ENTRIES=$(mktemp)
trap 'rm -f "$TOC_ENTRIES"' EXIT HUP INT TERM
sed -e '/^[[:space:]]*$/d' -e '/^##/d' "$TOC_FILE" > "$TOC_ENTRIES"

while IFS= read -r addon_file; do
    [ -f "$ADDON_DIR/$addon_file" ] ||
        fail "TOC load-order entry does not exist: $addon_file"
done < "$TOC_ENTRIES"

if command -v luajit >/dev/null 2>&1; then
    luajit -bl "$LUA_FILE" >/dev/null
    echo "Lua 5.1-compatible syntax: PASS ($(luajit -v 2>&1))"
elif command -v luac >/dev/null 2>&1; then
    luac -p "$LUA_FILE"
    echo "Lua syntax: PASS ($(luac -v 2>&1))"
else
    echo "Lua syntax: SKIP (luajit/luac not installed)"
fi

if grep -En 'BackdropTemplate|Settings\.|C_[A-Z][A-Za-z]+\.|Enum\.|RegisterCallback' "$LUA_FILE"; then
    fail "Possible post-Wrath API usage found"
fi

echo "TOC metadata and load order: PASS"
echo "Modern API denylist scan: PASS"
echo "Installable addon layout: PASS ($ADDON_NAME/)"
