#!/usr/bin/env bash
# Reconinstall tests: fake Termux prefix + stubbed pkg/npm/grun/proot.
# No network, no real installs. Run: bash tests/run.sh
set -uo pipefail
cd "$(dirname "$0")/.."
RECON="$PWD/bin/recon"
PASS=0; FAIL=0
t() { # t <name> <condition...>
  local name="$1"; shift
  if "$@" >/dev/null 2>&1; then echo "ok   $name"; PASS=$((PASS+1));
  else echo "FAIL $name"; FAIL=$((FAIL+1)); fi
}
contains() { grep -qF "$2" <<<"$1"; }

bash -n "$RECON" || { echo "syntax error"; exit 1; }
bash -n install.sh || { echo "install.sh syntax error"; exit 1; }
echo "ok   syntax"

# --- fake Termux -----------------------------------------------------------
FAKE="$(mktemp -d)"
trap 'rm -rf "$FAKE"' EXIT
export PREFIX="$FAKE/data/data/com.termux/files/usr"
export HOME="$FAKE/home"
export RECON_HOME="$HOME/.reconinstall"
mkdir -p "$PREFIX/bin" "$PREFIX/lib/node_modules" "$PREFIX/etc/tls" "$HOME"
touch "$PREFIX/etc/tls/cert.pem"
mkdir -p "$PREFIX/etc/termux/mirrors"
echo 'MAIN="https://packages-cf.termux.dev/apt/termux-main"' > "$PREFIX/etc/termux/mirrors/default"
ln -sf "$(command -v bash)" "$PREFIX/bin/bash"  # shebang target
ln -sf "$(command -v node)" "$PREFIX/bin/node"  # shebang target
STUB="$FAKE/stubs"; mkdir -p "$STUB"
export PATH="$STUB:$PATH"

# Stub pkg: succeeds, creates grun/proot when asked.
cat > "$STUB/pkg" <<'EOS'
#!/usr/bin/env bash
for a in "$@"; do
  case "$a" in
    glibc-runner|grun) printf '#!/usr/bin/env bash\nRECON_TEST_GRUN=1 exec "$@"\n' > "$PREFIX/bin/grun"; chmod +x "$PREFIX/bin/grun" ;;
    proot) printf '#!/usr/bin/env bash\nwhile [ "${1:-}" = -b ]; do shift 2; done\nexec "$@"\n' > "$PREFIX/bin/proot"; chmod +x "$PREFIX/bin/proot" ;;
  esac
done
exit 0
EOS
# Stub npm: "installs" fake packages incl. platform binaries that print a version.
cat > "$STUB/npm" <<'EOS'
#!/usr/bin/env bash
NM="$PREFIX/lib/node_modules"
mkpkg() { mkdir -p "$NM/$1"; printf '{"name":"%s","version":"%s","bin":%s}\n' "$1" "$2" "$3" > "$NM/$1/package.json"; }
case "$1" in
  -v) echo 10.0.0 ;;
  uninstall) rm -rf "$NM/${@: -1}" ;;
  install)
    spec="${@: -1}"; pkg="${spec%@*}"; ver="${spec##*@}"
    [ -n "${RECON_TEST_FAIL_PKG:-}" ] && [ "$pkg" = "$RECON_TEST_FAIL_PKG" ] && exit 1
    [ "$ver" = latest ] && ver="9.9.9"
    case "$pkg" in
      @anthropic-ai/claude-code)
        mkpkg "$pkg" "$ver" '{"claude":"bin/claude.exe"}'
        # Simulate npm honoring --os=linux: platform package arrives.
        if [[ " $* " == *" --os=linux "* ]]; then
          d="$NM/@anthropic-ai/claude-code-linux-arm64"; mkdir -p "$d"
          printf '#!/usr/bin/env bash\necho "2.1.0 (Claude Code)"\n' > "$d/claude"; chmod +x "$d/claude"
          mkpkg "@anthropic-ai/claude-code-linux-arm64" "$ver" '{}'
          # x64 hosts (CI) need the x64 dir too
          d2="$NM/@anthropic-ai/claude-code-linux-x64"; mkdir -p "$d2"
          cp "$d/claude" "$d2/claude"; mkpkg "@anthropic-ai/claude-code-linux-x64" "$ver" '{}'
        fi
        mkdir -p "$NM/$pkg/bin"; echo placeholder > "$NM/$pkg/bin/claude.exe"
        ln -sf "$NM/$pkg/bin/claude.exe" "$PREFIX/bin/claude" ;;
      @openai/codex)
        mkpkg "$pkg" "$ver" '{"codex":"bin/codex.js"}'
        for triple in aarch64-unknown-linux-musl x86_64-unknown-linux-musl; do
          cpu=arm64; [ "$triple" = x86_64-unknown-linux-musl ] && cpu=x64
          d="$NM/@openai/codex-linux-$cpu/vendor/$triple/bin"; mkdir -p "$d"
          printf '#!/usr/bin/env bash\n# /etc/resolv.conf\n[ "$1" = app-server ] && exec sleep 30\necho "codex-cli 0.0.0"\n' > "$d/codex"; chmod +x "$d/codex"
          mkpkg "@openai/codex-linux-$cpu" "$ver" '{}'
        done ;;
      @google/gemini-cli)
        mkpkg "$pkg" "$ver" '{"gemini":"bundle/gemini.js"}'
        mkdir -p "$NM/$pkg/bundle"
        printf '#!/usr/bin/env node\nconsole.log("0.0.0");\n' > "$NM/$pkg/bundle/gemini.js" ;;
      opencode-ai)
        mkpkg "$pkg" "$ver" '{"opencode":"bin/opencode.exe"}'
        for cpu in arm64 x64; do
          d="$NM/opencode-linux-$cpu/bin"; mkdir -p "$d"
          printf '#!/usr/bin/env bash\necho "1.0.0"\n' > "$d/opencode"; chmod +x "$d/opencode"
          mkpkg "opencode-linux-$cpu" "$ver" '{}'
        done
        mkdir -p "$NM/$pkg/bin"; echo placeholder > "$NM/$pkg/bin/opencode.exe" ;;
      @qwen-code/qwen-code)
        mkpkg "$pkg" "$ver" '{"qwen":"cli-entry.js"}'
        printf '#!/usr/bin/env node\nconsole.log("0.0.0");\n' > "$NM/$pkg/cli-entry.js" ;;
      droid)
        mkpkg "$pkg" "$ver" '{"droid":"bin/droid"}'
        for cpu in arm64 x64; do
          d="$NM/@factory/cli-linux-$cpu/bin"; mkdir -p "$d"
          printf '#!/usr/bin/env bash\necho "droid 1.0.0"\n' > "$d/droid"; chmod +x "$d/droid"
          mkpkg "@factory/cli-linux-$cpu" "$ver" '{}'
        done ;;
      *) mkpkg "$pkg" "$ver" "{\"${pkg##*/}\":\"index.js\"}"
         printf 'console.log("0.0.0");\n' > "$NM/$pkg/index.js" ;;
    esac ;;
  *) exit 0 ;;
esac
EOS
cat > "$STUB/curl" <<'EOS'
#!/usr/bin/env bash
# Stub curl: antigravity installer download -> fake installer script.
out=""; prev=""
for a in "$@"; do [ "$prev" = "-o" ] && out="$a"; prev="$a"; done
case " $* " in
  *manifests/android*)
    # Build a fake payload tarball and report its real sha512.
    d="$(mktemp -d)"; printf '#!/usr/bin/env bash\necho "1.5.0"\n' > "$d/antigravity"; chmod +x "$d/antigravity"
    tar -czf "$HOME/agy-fake.tar.gz" -C "$d" antigravity
    sha="$(sha512sum "$HOME/agy-fake.tar.gz" | cut -d' ' -f1)"
    printf '{"version":"1.5.0","url":"https://example.invalid/agy.tar.gz","sha512":"%s"}\n' "$sha"
    ;;
  *example.invalid/agy.tar.gz*)
    cp "$HOME/agy-fake.tar.gz" "$out" ;;
  *api.github.com/repos/anomalyco/opencode/releases/latest*)
    d="$(mktemp -d)"; printf '#!/usr/bin/env bash\necho "2.0.0"\n' > "$d/opencode"; chmod +x "$d/opencode"
    tar -czf "$HOME/opencode-fake.tar.gz" -C "$d" opencode
    printf '{"tag_name":"v2.0.0"}\n' ;;
  *SHA256SUMS*)
    printf '%s  opencode-linux-arm64.tar.gz\n%s  opencode-linux-x64.tar.gz\n' \
      "$(sha256sum "$HOME/opencode-fake.tar.gz" | cut -d' ' -f1)" \
      "$(sha256sum "$HOME/opencode-fake.tar.gz" | cut -d' ' -f1)" ;;
  *opencode-linux-*.tar.gz*)
    cp "$HOME/opencode-fake.tar.gz" "$out" ;;
  *registry.npmjs.org/@charmland/crush/latest*)
    d="$(mktemp -d)"; mkdir -p "$d/crush_1.0.0_Linux_arm64"
    printf '#!/usr/bin/env bash\necho "crush 1.0.0"\n' > "$d/crush_1.0.0_Linux_arm64/crush"; chmod +x "$d/crush_1.0.0_Linux_arm64/crush"
    tar -czf "$HOME/crush-fake.tar.gz" -C "$d" crush_1.0.0_Linux_arm64
    printf '{"version":"1.0.0"}\n' ;;
  *x.ai/cli/unified/latest*)
    printf '#!/usr/bin/env bash\necho "grok 2.0.0"\n' > "$HOME/grok-fake-bin"; chmod +x "$HOME/grok-fake-bin"
    gzip -c "$HOME/grok-fake-bin" > "$HOME/grok-fake.gz"
    echo "2.0.0" ;;
  *agent-host-*.sha256*)
    sha256sum "$HOME/grok-fake-bin" ;;
  *static.ampcode.com/cli/cli-version.txt*)
    printf '#!/usr/bin/env bash\necho "amp 1.0.0"\n' > "$HOME/amp-fake-bin"; chmod +x "$HOME/amp-fake-bin"
    gzip -c "$HOME/amp-fake-bin" > "$HOME/amp-fake.gz"
    echo "1.0.0" ;;
  *amp.sha256*)
    sha256sum "$HOME/amp-fake-bin" | cut -d' ' -f1 ;;
  *static.devin.ai/cli/current/manifest.json*)
    d="$(mktemp -d)"; mkdir -p "$d/bin"; printf '#!/usr/bin/env bash\necho "devin 3000.0.0"\n' > "$d/bin/devin"; chmod +x "$d/bin/devin"
    tar -czf "$HOME/devin-fake.tar.gz" -C "$d" bin
    sha="$(sha256sum "$HOME/devin-fake.tar.gz" | cut -d' ' -f1)"
    printf '{"version":"3000.0.0","platforms":{"aarch64-unknown-linux":{"url":"https://example.invalid/devin.tar.gz","sha256":"%s"},"x86_64-unknown-linux":{"url":"https://example.invalid/devin.tar.gz","sha256":"%s"}}}\n' "$sha" "$sha"
    ;;
  *) [ -n "$out" ] && : > "$out" ;;
esac
exit 0
EOS
chmod +x "$STUB/pkg" "$STUB/npm" "$STUB/curl"
mkdir -p "$PREFIX/glibc/lib" "$PREFIX/glibc/etc"
touch "$PREFIX/glibc/lib/ld-linux-aarch64.so.1" "$PREFIX/glibc/lib/ld-linux-x86-64.so.2"
printf '#!/usr/bin/env bash\nexit 0\n' > "$STUB/patchelf"; chmod +x "$STUB/patchelf"
cat > "$STUB/aria2c" <<'EOS'
#!/usr/bin/env bash
dir=""; out=""; prev=""
for a in "$@"; do
  [ "$prev" = "-d" ] && dir="$a"
  [ "$prev" = "-o" ] && out="$a"
  prev="$a"
done
case "$out" in
  devin.tar.gz) cp "$HOME/devin-fake.tar.gz" "$dir/$out" ;;
  crush.tar.gz) cp "$HOME/crush-fake.tar.gz" "$dir/$out" ;;
  amp.gz) cp "$HOME/amp-fake.gz" "$dir/$out" ;;
  opencode-linux-*.tar.gz) cp "$HOME/opencode-fake.tar.gz" "$dir/$out" ;;
  grok.gz) cp "$HOME/grok-fake.gz" "$dir/$out" ;;
  *) cp "$HOME/agy-fake.tar.gz" "$dir/$out" ;;
esac
EOS
chmod +x "$STUB/aria2c"
# grun/proot stubs also on PATH once "installed" into $PREFIX/bin
export PATH="$PREFIX/bin:$PATH"
# rg/git/curl may exist on host; node must exist for js wrappers.
command -v node >/dev/null || { echo "node required to run tests"; exit 1; }

# --- list / version ---------------------------------------------------------
OUT="$(bash "$RECON" list)"
t "list shows claude" contains "$OUT" "claude"
t "list shows codex"  contains "$OUT" "@openai/codex"
t "list shows gemini" contains "$OUT" "@google/gemini-cli"
t "list shows qwen"   contains "$OUT" "@qwen-code/qwen-code"
t "list shows opencode" contains "$OUT" "anomalyco/opencode"
t "list shows antigravity" contains "$OUT" "antigravity"
t "list shows devin" contains "$OUT" "devin"
OUT="$(bash "$RECON" version)"
t "version" contains "$OUT" "reconinstall"

# --- doctor (offline) -------------------------------------------------------
OUT="$(bash "$RECON" doctor --offline 2>&1)"
t "doctor detects termux" contains "$OUT" "Termux detected"
t "doctor lists tools"    contains "$OUT" "not installed"

# --- install claude (glibc path) -------------------------------------------
OUT="$(bash "$RECON" install claude 2>&1)"; RC=$?
t "install claude rc=0" test "$RC" = 0
t "claude native symlink launcher" test -L "$PREFIX/bin/claude"
t "env block disables autoupdater" grep -q "DISABLE_AUTOUPDATER=1" "$HOME/.bashrc"
t "env block sets TERMUX_VERSION" grep -q "TERMUX_VERSION" "$HOME/.bashrc"
t "claude placeholder NOT overwritten through symlink" \
  grep -qx "placeholder" "$PREFIX/lib/node_modules/@anthropic-ai/claude-code/bin/claude.exe"
t "claude --version runs" bash -c '"$1" --version' _ "$PREFIX/bin/claude"
t "state recorded" test -f "$RECON_HOME/state/claude"
t "default mirror preselected" test -L "$PREFIX/etc/termux/chosen_mirrors"

# --- install codex (musl path) ---------------------------------------------
OUT="$(bash "$RECON" install codex 2>&1)"; RC=$?
t "install codex rc=0" test "$RC" = 0
t "codex native symlink launcher" test -L "$PREFIX/bin/codex"
t "codex launcher is not proot" bash -c '! grep -q proot "$1" 2>/dev/null' _ "$PREFIX/bin/codex"
t "codex --version runs" bash -c '"$1" --version' _ "$PREFIX/bin/codex"
t "codex shell fn installed" grep -q "reconinstall-codex-fn" "$HOME/.bashrc"
t "codex daemon_auto_start disabled" grep -q "daemon_auto_start = false" "$HOME/.codex/config.toml"
t "codex dns path patched" bash -c 'grep -aq "/sdcard/dns.conf" "$1"/lib/node_modules/@openai/codex-linux-*/vendor/*/bin/codex' _ "$PREFIX"

# --- install gemini + qwen (js path) ---------------------------------------
OUT="$(bash "$RECON" install gemini qwen 2>&1)"; RC=$?
t "install gemini+qwen rc=0" test "$RC" = 0
t "gemini native symlink launcher" test -L "$PREFIX/bin/gemini"
t "gemini shebang fixed to termux node" grep -q "^#!$PREFIX/bin/node" "$PREFIX/lib/node_modules/@google/gemini-cli/bundle/gemini.js"
t "qwen native symlink launcher" test -L "$PREFIX/bin/qwen"
t "gemini --version runs" bash -c '"$1" --version' _ "$PREFIX/bin/gemini"
t "qwen --version runs" bash -c '"$1" --version' _ "$PREFIX/bin/qwen"

# --- opencode ---------------------------------------------------------------
OUT="$(bash "$RECON" install opencode 2>&1)"; RC=$?
t "install opencode rc=0" test "$RC" = 0
t "opencode native symlink launcher" test -L "$PREFIX/bin/opencode"
t "opencode --version runs" bash -c '"$1" --version' _ "$PREFIX/bin/opencode"

# --- antigravity --------------------------------------------------------------
OUT="$(bash "$RECON" install antigravity 2>&1)"; RC=$?
t "install antigravity rc=0" test "$RC" = 0; [ "$RC" = 0 ] || echo "$OUT"
t "agy native symlink launcher" test -L "$PREFIX/bin/agy"
t "agy --version runs" bash -c '"$1" --version' _ "$PREFIX/bin/agy"

# --- devin ------------------------------------------------------------------
OUT="$(bash "$RECON" install devin 2>&1)"; RC=$?
t "install devin rc=0" test "$RC" = 0; [ "$RC" = 0 ] || echo "$OUT"
t "devin native symlink launcher" test -L "$PREFIX/bin/devin"
t "devin --version runs" bash -c '"$1" --version' _ "$PREFIX/bin/devin"

# --- crush / amp / droid ------------------------------------------------------
for tool in crush amp droid grok; do
  OUT="$(bash "$RECON" install $tool 2>&1)"; RC=$?
  t "install $tool rc=0" test "$RC" = 0; [ "$RC" = 0 ] || echo "$OUT"
  t "$tool native symlink launcher" test -L "$PREFIX/bin/$tool"
  t "$tool --version runs" bash -c '"$1" --version' _ "$PREFIX/bin/$tool"
done

# --- generic future CLI ------------------------------------------------------
OUT="$(bash "$RECON" install npm:@acme/future-cli 2>&1)"; RC=$?
t "generic npm install rc=0" test "$RC" = 0
t "generic launcher exists" test -x "$PREFIX/bin/future-cli"

# --- fix / verify / uninstall ----------------------------------------------
OUT="$(bash "$RECON" verify all 2>&1)"; RC=$?
t "verify all rc=0" test "$RC" = 0; [ "$RC" = 0 ] || echo "$OUT"
rm -f "$PREFIX/bin/claude"
OUT="$(bash "$RECON" fix claude 2>&1)"; RC=$?
t "fix claude rc=0" test "$RC" = 0
t "fix rewrote launcher" test -L "$PREFIX/bin/claude"
# fix on a glibc CLI whose native binary cannot run must restore the
# grun fallback, never leave a broken symlink behind.
for d in "$PREFIX/lib/node_modules/@anthropic-ai/claude-code-linux-arm64" \
         "$PREFIX/lib/node_modules/@anthropic-ai/claude-code-linux-x64"; do
  printf '#!/usr/bin/env bash\n[ -n "${RECON_TEST_GRUN:-}" ] && echo "2.1.0 (Claude Code)" || exit 1\n' > "$d/claude"; chmod +x "$d/claude"
  rm -f "$d/claude.recon-orig"
done
OUT="$(bash "$RECON" fix claude 2>&1)"; RC=$?
t "fix broken-native claude rc=0 via fallback" test "$RC" = 0
t "fix restored grun wrapper" grep -q "reconinstall-wrapper" "$PREFIX/bin/claude"
OUT="$(bash "$RECON" uninstall gemini 2>&1)"; RC=$?
t "uninstall gemini rc=0" test "$RC" = 0
t "uninstall removed launcher" test ! -e "$PREFIX/bin/gemini"

# --- regression: kind deps after first tool in same run -------------------
rm -f "$PREFIX/bin/proot"
OUT="$(bash "$RECON" install claude codex 2>&1)"; RC=$?
t "install claude+codex same run rc=0" test "$RC" = 0
t "codex runs without proot" test ! -e "$PREFIX/bin/proot"

# --- codex daemon over websocket ------------------------------------------
OUT="$(bash "$RECON" codex-daemon start 2>&1)"; RC=$?
t "codex-daemon start rc=0" test "$RC" = 0
t "codex-daemon status running" bash "$RECON" codex-daemon status
bash "$RECON" codex-daemon stop >/dev/null 2>&1
OUT="$(bash "$RECON" codex-daemon status 2>&1)"; RC=$?
t "codex-daemon status stopped rc!=0" test "$RC" != 0

OUT="$(bash "$RECON" codex --yolo 2>&1)"; RC=$?
t "recon codex connects via remote" bash -c 'grep -q "codex-cli" <<<"$1"' _ "$OUT"
bash "$RECON" codex-daemon stop >/dev/null 2>&1

OUT="$(bash "$RECON" status 2>&1)"; RC=$?
t "status shows antigravity" contains "$OUT" "antigravity"
t "status shows summary" contains "$OUT" "CLIs installed"

OUT="$(printf 'jq' | bash "$RECON" tui 2>&1)"; RC=$?
t "tui opens and quits rc=0" test "$RC" = 0
t "tui shows tools" contains "$OUT" "antigravity"
t "tui shows keys" contains "$OUT" "install all"

# --- one tool failing must not abort the rest (fresh-Termux install all) -----
OUT="$(RECON_TEST_FAIL_PKG=@google/gemini-cli bash "$RECON" install gemini qwen 2>&1)"; RC=$?
t "install gemini(fail)+qwen rc!=0" test "$RC" != 0
t "qwen still installed after gemini died" contains "$OUT" "qwen 9.9.9 installed and verified"
t "install summary names the failure" contains "$OUT" "failed: gemini"

# --- dry run touches nothing -------------------------------------------------
OUT="$(bash "$RECON" install claude --dry-run 2>&1)"
t "dry-run prints plan" contains "$OUT" "[dry-run]"

# --- unknown tool fails cleanly ----------------------------------------------
bash "$RECON" install nosuchtool >/dev/null 2>&1
t "unknown tool rc!=0" test "$?" != 0

echo
echo "passed: $PASS  failed: $FAIL"
[ "$FAIL" = 0 ]
