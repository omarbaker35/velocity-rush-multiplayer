#!/usr/bin/env bash
# Builds the player downloads and publishes their metadata to the landing page.
#   1. exports macOS (universal .app, ad-hoc signed) and Windows x86_64 from game/export_presets.cfg
#   2. runs the macOS build's content check (proves the exported pack is complete)
#   3. packages: VelocityRush-<ver>-macOS.zip, VelocityRush-<ver>-Windows-x64.zip
#   4. copies them to landing/public/downloads/ and writes landing/src/data/release.json
#      (version, file names, byte sizes, SHA-256). RELEASE_BASE_URL switches the download links to
#      e.g. a GitHub Release: RELEASE_BASE_URL=https://github.com/<org>/<repo>/releases/download/v1.0.0
# Needs Godot 4.8 + export templates (Editor → Manage Export Templates, or the .tpz from godotengine.org).
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
GODOT="${GODOT:-godot}"
VER="$(sed -n 's/^config\/version="\(.*\)"/\1/p' "$ROOT/game/project.godot")"
OUT="$ROOT/build/release"
WEB="$ROOT/landing/public/downloads"
rm -rf "$OUT" && mkdir -p "$OUT" "$ROOT/build/macos" "$ROOT/build/windows" "$WEB"

echo "▶ export v$VER"
"$GODOT" --headless --path "$ROOT/game" --import >/dev/null 2>&1 || true
"$GODOT" --headless --path "$ROOT/game" --export-release "macOS" "$ROOT/build/macos/VelocityRush-macOS.zip"
"$GODOT" --headless --path "$ROOT/game" --export-release "Windows Desktop" "$ROOT/build/windows/VelocityRush.exe"

echo "▶ verify macOS build"
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
ditto -x -k "$ROOT/build/macos/VelocityRush-macOS.zip" "$TMP"
"$TMP/Velocity Rush.app/Contents/MacOS/Velocity Rush" --headless -- --check-content | tail -1
file "$ROOT/build/windows/VelocityRush.exe" | grep -q "PE32+ executable" || { echo "Windows exe is not a PE32+ binary"; exit 1; }

echo "▶ package"
MAC="VelocityRush-$VER-macOS.zip"; WIN="VelocityRush-$VER-Windows-x64.zip"
cp "$ROOT/build/macos/VelocityRush-macOS.zip" "$OUT/$MAC"
(cd "$ROOT/build/windows" && rm -f "$OUT/$WIN" && zip -q -9 "$OUT/$WIN" VelocityRush.exe)
rm -f "$WEB"/VelocityRush-*.zip
cp "$OUT/$MAC" "$OUT/$WIN" "$WEB/"
size() { stat -f%z "$1" 2>/dev/null || stat -c%s "$1"; }
sha() { shasum -a 256 "$1" | cut -d' ' -f1; }
BASE="${RELEASE_BASE_URL:-/downloads}"
cat > "$ROOT/landing/src/data/release.json" <<JSON
{
  "version": "$VER",
  "builtAt": "$(date -u +%Y-%m-%dT%H:%M:%SZ)",
  "engine": "Godot 4.8 (GL Compatibility)",
  "windows": { "file": "$WIN", "url": "$BASE/$WIN", "bytes": $(size "$OUT/$WIN"), "sha256": "$(sha "$OUT/$WIN")", "arch": "x86_64", "minOs": "Windows 10" },
  "macos": { "file": "$MAC", "url": "$BASE/$MAC", "bytes": $(size "$OUT/$MAC"), "sha256": "$(sha "$OUT/$MAC")", "arch": "Universal (Apple Silicon + Intel)", "minOs": "macOS 11 (Apple Silicon) / 10.13 (Intel)" }
}
JSON
ls -la "$OUT"
echo "✔ release v$VER → $OUT, landing/public/downloads, landing/src/data/release.json"
