# The Termux installation failure catalogue

Every way official AI CLI installs break on native Termux, why, and what
Reconinstall does about it. If you hit a new one, this is the file to extend.

## 1. npm silently skips the native binary

**Symptom:** `npm install -g @anthropic-ai/claude-code` "succeeds", but
`claude` does nothing, prints a placeholder message, or the platform
package is simply absent. Same for `@openai/codex`.

**Cause:** Termux Node reports `process.platform === "android"`. The
platform packages declare `"os": ["linux"]`, `"cpu": ["arm64"]` (Claude
also `"libc": ["glibc"]`), so npm treats them as incompatible
optionalDependencies and skips them without an error.

**Fix:** install with `--os=linux --cpu=arm64 --libc=glibc` so npm selects
the binary we actually intend to run. If npm still skips it, Reconinstall
fetches the official platform tarball directly (`npm pack` the platform
spec, validate tar entries, unpack into `node_modules`).

Note Codex's platform package is an alias, not a real package name:
`@openai/codex-linux-arm64@npm:@openai/codex@<version>-linux-arm64`.
`npm view @openai/codex-linux-arm64` 404s; the alias spec is the only way.

## 2. glibc binary cannot exec on Bionic

**Symptom:** `exec format error`, `No such file or directory` on a file
that clearly exists, or `cannot execute: required file not found`.

**Cause:** Claude Code's `linux-arm64` binary is linked against glibc and
its ELF interpreter is `/lib/ld-linux-aarch64.so.1`, which does not exist
on Android. The "file not found" is the interpreter, not the binary.

**Fix:** run it through `grun` (glibc-runner from Termux's glibc repo):
`pkg install glibc-repo && pkg update && pkg install glibc-runner`.
The wrapper does `exec grun <binary> "$@"`.

## 3. Postinstall doesn't know "android"

**Symptom:** Claude's postinstall leaves a placeholder stub in
`bin/claude.exe`, or warns the native package is missing even though it
was installed.

**Cause:** `install.cjs` maps `linux-arm64`, `darwin-arm64`, … — there is
no `android-arm64` entry, so it never copies the real binary over the
placeholder.

**Fix:** install Claude with `--ignore-scripts`; the wrapper execs the
platform binary directly, so the placeholder dance is unnecessary.

## 4. musl binary can't resolve DNS or verify TLS

**Symptom:** Codex starts, then every network call fails: DNS resolution
errors, TLS handshake failures.

**Cause:** the musl binary reads `/etc/resolv.conf` and
`/etc/ssl/certs/ca-certificates.crt`. Android has neither; Termux keeps
its copies under `$PREFIX/etc/`. Android's own DNS goes through netd,
which a static musl resolver knows nothing about.

**Fix:** `proot` wrapper binding Termux's `resolv.conf`, `hosts`, CA
bundle, and `$PREFIX/tmp` onto the `/etc/...` and `/tmp` paths the binary
expects. If Termux has no `resolv.conf`, Reconinstall generates a fallback
in `~/.reconinstall/etc/resolv.conf` (edit it for VPN/custom DNS) and
binds that; Termux's own file wins if it appears later. `SSL_CERT_FILE`
is also exported as a second path to the CA bundle.

## 5. `#!/usr/bin/env node` is a dead path

**Symptom:** `gemini: /usr/bin/env: bad interpreter: No such file or directory`

**Cause:** Android has no `/usr`. Termux's env is `$PREFIX/bin/env`.
npm sometimes rewrites shebangs, sometimes doesn't, depending on version
and package layout.

**Fix:** don't rely on the shebang at all. The wrapper execs the bundle
with Node directly: `exec node <entry> "$@"`, where `<entry>` is resolved
from the package's own `bin` field.

## 6. Native optional deps poison JS bundles

**Symptom:** Gemini/Qwen crash on startup with `dlopen failed`,
`cannot locate symbol`, or `ERR_DLOPEN_FAILED` from node-pty/keytar/sharp.

**Cause:** forcing `--os=linux` (fix #1) also pulls glibc `.node`
prebuilds, which cannot load into Bionic-linked Node.

**Fix:** for JS-bundle tools, do the opposite: install *without* the
`--os` override so native optionalDependencies are skipped and the bundle
uses its built-in fallbacks. The kind field in the registry
(`glibc|musl|js`) exists precisely to keep these two strategies apart.

## 7. Writing through npm's bin symlink corrupts the package

**Symptom:** `claude` exits silently with code 0 and prints nothing,
forever.

**Cause:** `$PREFIX/bin/claude` is a symlink into the package. Writing a
wrapper with `> $PREFIX/bin/claude` follows the symlink and overwrites
the package's own entry point — in the worst case with a file that
`require()`s itself.

**Fix:** `rm -f` the symlink first, always, then write a real file.
Reconinstall's test suite has a regression test for exactly this.

## 8. Auto-updaters break their own install

**Symptom:** Claude worked yesterday; today it won't start.

**Cause:** the native auto-updater replaces the install with a
directly-exec'd glibc binary (problem #2) outside the wrapper.

**Fix:** wrapper exports `DISABLE_AUTOUPDATER=1`; updates go through
`recon update claude`, which re-applies every fix and verifies.

## 9. Node too old / missing base tools

**Symptom:** `EBADENGINE`, syntax errors on startup, `rg: command not found`
fallbacks, git-context features dead.

**Cause:** Qwen needs Node ≥ 22, Gemini ≥ 20, Claude's npm path ≥ 22 per
docs. Fresh Termux has none of node/git/ripgrep/CA certs.

**Fix:** recon checks versions before installing and `pkg install`s only
what's missing (`nodejs git ripgrep curl ca-certificates`, plus `grun` /
`proot` per kind). Node below the tool's floor triggers an upgrade first,
not a failed install after.

## 10. No /tmp

**Symptom:** npm cache/extraction errors, native binaries failing to
create temp files.

**Cause:** Android has no `/tmp`; Termux uses `$PREFIX/tmp`, but not
everything honors `TMPDIR` unless it's set.

**Fix:** ensure `$PREFIX/tmp` exists, export `TMPDIR` in recon and in
every wrapper, and bind it to `/tmp` for musl binaries.

## 11. Half-failed installs and bad updates

**Symptom:** network drop mid-install leaves a broken half-package; a new
upstream version breaks on Termux and there's no way back.

**Cause:** npm installs are not transactional, and nobody verifies the
result actually runs.

**Fix:** up to 3 install attempts with `npm cache verify` between them;
`<tool> --version` verification after every install; on update failure,
automatic rollback to the previous version with re-verification.

## 12. Termux's Bionic LD_PRELOAD kills native glibc binaries

**Symptom:** a glibc binary patchelfed to Termux glibc still dies:
`error while loading shared libraries: .../glibc/lib/libc.so: invalid ELF
header`. Replacing that script with a symlink to libc.so.6 only moves the
failure to `version 'LIBC' not found`.

**Cause:** Termux exports
`LD_PRELOAD=$PREFIX/lib/libtermux-exec-ld-preload.so` for shebang/path
rewriting. It is a Bionic library needing plain `libc.so`; the glibc
loader tries to load it into every native glibc process and chokes.
This silently kept every glibc CLI on the grun fallback until traced
with `LD_DEBUG=libs` (2026-12-21).

**Fix:** drop `LD_PRELOAD` for the glibc exec only. The launcher stays a
native symlink to the real binary; a marked `~/.bashrc` shell function
per glibc CLI (`claude`, `opencode`, `amp`, `droid`) execs it via
`env -u LD_PRELOAD`. Verify/status probes do the same.

## 13. Android seccomp SIGSYS on newer syscalls (faccessat2, openat2)

**Symptom:** `--version` works, interactive startup dies instantly:
`SIGSYS: bad system call` with a Go stack through
`syscall.faccessat2` / `os/exec.LookPath` (crush), or a static binary
dying in `openat2` before any UI (Muse Code).

**Cause:** Android's seccomp filter blocks syscalls newer than its
allowlist (faccessat2 = 439, openat2 = 437 on arm64) and kills the
process instead of returning ENOSYS, so library fallbacks never run.

**Fix:** when an older syscall has the identical signature, byte-patch
the number: crush's single `mov x0, #439` becomes `mov x0, #48`
(faccessat) — device-verified, crush runs interactively. Muse Code's
openat2 has no drop-in equivalent and it was removed from the registry
(v0.8.2) rather than shipped broken.

## Not installation problems (but people report them as such)

- **Gemini account tiers:** since 2026-06-18, Gemini CLI doesn't serve
  free / Google AI Pro / Ultra personal accounts (moved to Antigravity
  CLI `agy`). The install is fine; use an API key or enterprise licence.
- **Codex sandbox:** bubblewrap/user-namespaces are generally unavailable
  on stock Android kernels. Sandbox startup failure ≠ install failure.
- **Auth flows** opening a browser: use each CLI's device-code / API-key
  login on a phone.
