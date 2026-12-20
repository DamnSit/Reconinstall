#!/data/data/com.termux/files/usr/bin/bash
# Reconinstall bootstrap.
#   curl -fsSL https://raw.githubusercontent.com/DamnSit/Reconinstall/main/install.sh | bash
# Installs the `recon` command into $PREFIX/bin. Nothing else is touched;
# run `recon doctor` afterwards, then `recon install claude` (or all).
set -euo pipefail

PREFIX="${PREFIX:-/data/data/com.termux/files/usr}"
RAW="https://raw.githubusercontent.com/DamnSit/Reconinstall/main"
DEST="$PREFIX/bin/recon"

case "$PREFIX" in
  *com.termux*) ;;
  *) echo "✗ This does not look like Termux (PREFIX=$PREFIX)." >&2
     echo "  Reconinstall is for native Termux on Android." >&2
     exit 1 ;;
esac

mkdir -p "$PREFIX/bin" "$PREFIX/tmp"
export TMPDIR="${TMPDIR:-$PREFIX/tmp}"

# Prefer a local copy when run from a clone; otherwise download.
SRC="$(cd "$(dirname "${BASH_SOURCE[0]:-.}")" 2>/dev/null && pwd)/bin/recon"
TMP="$(mktemp "$PREFIX/tmp/recon.XXXXXX")"
trap 'rm -f "$TMP"' EXIT

if [ -f "$SRC" ] && [ "$SRC" != "$DEST" ]; then
  cp "$SRC" "$TMP"
  echo "→ installing recon from local clone"
else
  echo "→ downloading recon from $RAW/bin/recon"
  # Cache-bust: raw.githubusercontent caches for minutes after a push,
  # which once served a stale recon right after a fix landed.
  curl --proto '=https' --tlsv1.2 -fsSL "$RAW/bin/recon?t=$(date +%s)" -o "$TMP"
fi

# Sanity: must be our script, must parse.
grep -q "Reconinstall" "$TMP" || { echo "✗ downloaded file is not Reconinstall" >&2; exit 1; }
bash -n "$TMP" || { echo "✗ downloaded script does not parse" >&2; exit 1; }

# Never write through a symlink.
rm -f "$DEST"
install -m 0755 "$TMP" "$DEST"

echo "✓ recon installed: $DEST"
"$DEST" version
echo
echo "Next:"
echo "  recon doctor          # reconnaissance first"
echo "  recon install all     # claude + codex + gemini + qwen"
echo "  recon install claude  # or just one"
