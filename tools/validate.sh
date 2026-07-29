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
grep -Fqx "## Version: 0.2.0" "$TOC_FILE" ||
    fail "TOC version must be 0.2.0"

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
    luajit "$REPO_ROOT/tools/wow_api_smoke.lua" "$LUA_FILE"
elif command -v luac >/dev/null 2>&1; then
    luac -p "$LUA_FILE"
    echo "Lua syntax: PASS ($(luac -v 2>&1))"
else
    echo "Lua syntax: SKIP (luajit/luac not installed)"
fi

if grep -En 'BackdropTemplate|Settings\.|C_[A-Z][A-Za-z]+\.|Enum\.|RegisterCallback' "$LUA_FILE"; then
    fail "Possible post-Wrath API usage found"
fi

for server_command in \
    ".cs" \
    ".cd" \
    ".compainion attack" \
    ".compainion follow" \
    ".compainion stance passive" \
    ".compainion stance defensive" \
    ".compainion stance aggressive"
do
    grep -Fq "$server_command" "$LUA_FILE" ||
        fail "Missing audited action command: $server_command"
done

ACTION_COUNT=$(grep -c '^        id = "' "$LUA_FILE")
[ "$ACTION_COUNT" -eq 7 ] ||
    fail "Expected 7 audited action definitions, found $ACTION_COUNT"

if grep -Eq 'command = "\.compainion (role|profile)"' "$LUA_FILE"; then
    fail "Query-only role/profile commands must not be action buttons"
fi

grep -Fq "CreateMacro" "$LUA_FILE" ||
    fail "Macro creation support is missing"
grep -Fq "PickupMacro" "$LUA_FILE" ||
    fail "Macro cursor pickup support is missing"
grep -Fq "InCombatLockdown()" "$LUA_FILE" ||
    fail "Combat-lockdown protection is missing"

if grep -Fq "EditMacro" "$LUA_FILE"; then
    fail "Addon must not edit or overwrite existing macros"
fi

echo "TOC metadata and load order: PASS"
echo "Audited action command set: PASS"
echo "Macro safety API scan: PASS"
echo "Modern API denylist scan: PASS"
echo "Installable addon layout: PASS ($ADDON_NAME/)"
