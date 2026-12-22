#!/usr/bin/env bash
# Installs the NobodyWho Godot addon binaries and (optionally) the local LLM used by the talking NPCs.
#
#   scripts/setup_nobodywho.sh            # addon libraries only
#   scripts/setup_nobodywho.sh --model    # + the default model (qwen2.5-1.5b-instruct, ~1.1 GB, Apache-2.0)
#
# Why a script: the addon's native libraries are 110-150 MB each, over GitHub's 100 MB per-file limit,
# so they are gitignored. The small files (nobodywho.gdextension, icon, LICENSE) ARE committed.
set -euo pipefail
cd "$(dirname "$0")/.."

NW_VERSION="14.0.0"
NW_URL="https://github.com/nobodywho-ooo/nobodywho/releases/download/nobodywho-godot-v${NW_VERSION}/nobodywho-godot-nobodywho-godot-v${NW_VERSION}.zip"
NW_SHA256="d41a140c9294a0ee2b1cfb108f64e8ffce890c9ac89b6df63fe3b767af6e984e"
MODEL_FILE="qwen2.5-1.5b-instruct-q4_k_m.gguf"
MODEL_URL="https://huggingface.co/Qwen/Qwen2.5-1.5B-Instruct-GGUF/resolve/main/${MODEL_FILE}"
DEST="game/addons/nobodywho"

sha256() { if command -v sha256sum >/dev/null; then sha256sum "$1" | cut -d' ' -f1; else shasum -a 256 "$1" | cut -d' ' -f1; fi; }

if ls "$DEST"/libnobodywho-godot-*.{so,dll,dylib} >/dev/null 2>&1; then
  echo "NobodyWho libraries already installed in $DEST"
else
  tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT
  echo "Downloading NobodyWho $NW_VERSION (~350 MB)…"
  curl -fL --progress-bar -o "$tmp/nw.zip" "$NW_URL"
  [ "$(sha256 "$tmp/nw.zip")" = "$NW_SHA256" ] || { echo "checksum mismatch for the NobodyWho download" >&2; exit 1; }
  unzip -q "$tmp/nw.zip" -d "$tmp/x"
  mkdir -p "$DEST"
  cp "$tmp"/x/bin/addons/nobodywho/libnobodywho-godot-* "$DEST"/
  echo "Installed NobodyWho libraries into $DEST"
fi

if [ "${1:-}" = "--model" ]; then
  mkdir -p models
  if [ -f "models/$MODEL_FILE" ]; then
    echo "Model already present: models/$MODEL_FILE"
  else
    echo "Downloading $MODEL_FILE (~1.1 GB)…"
    curl -fL --progress-bar -C - -o "models/$MODEL_FILE" "$MODEL_URL"
  fi
  echo "Model ready. The game finds it in ./models, next to the executable, or in user://models."
fi
