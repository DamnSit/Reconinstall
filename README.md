# Reconinstall

**Official AI CLIs on native Termux — without the installation errors.**

Claude Code, Muse, Gemini CLI, Qwen Code, and the next ones: their
official installers assume desktop Linux. Termux is Android/Bionic with its
own prefix, so the official path breaks in predictable ways — npm silently
skips the native binary, glibc binaries refuse to exec, DNS config lives
where musl binaries never look, and `#!/usr/bin/env` points at a path that
does not exist.

Reconinstall fixes the *environment*, then installs the **official,
unmodified package**, forces the correct platform binary in, links it natively into `$PREFIX/bin`, and verifies `--version` actually runs before it
calls anything installed. If verification fails after an update, it rolls
back to the previous working version.

No proot-distro. No root. No forked binaries. Native Termux only.

## Quickstart

```bash
curl -fsSL https://raw.githubusercontent.com/DamnSit/Reconinstall/main/install.sh | bash
recon doctor          # reconnaissance first: what is broken, what is missing
recon install all     # claude + codex + gemini + qwen + opencode
```

Or one at a time:

```bash
recon install claude
recon install codex
recon install gemini
recon install qwen
```

Then just run `claude`, `codex`, `gemini`, `qwen` as usual.

## Commands

| Command | What it does |
|---|---|
| `recon doctor` | Check Termux, arch, Node, grun, proot, DNS, CA certs, registry reachability, and every tool's state |
| `recon list` | Supported CLIs and how each one is bridged |
| `recon install <tool...>` | Install official package + platform binary + wrapper, then verify |
| `recon install all` | All supported CLIs |
| `recon install claude@2.1.353` | Pin an exact version |
| `recon install npm:@scope/name` | Any future npm CLI, same treatment (`--bin`, `--kind` options) |
| `recon update <tool...>` | Update to the latest official release (with rollback) |
| `recon fix <tool...>` | Rewrite the wrapper and re-verify — use after `pkg upgrade` |
| `recon verify <tool...>` | Run `--version` on installed tools |
| `recon uninstall <tool...>` | Remove package + wrapper; your config (`~/.claude` etc.) is kept |

Flags: `--dry-run`, `--no-pkg-update`, `--offline` (doctor), `--force`.

## Supported CLIs

| Tool | Official package | Kind | The Termux problem | The bridge |
|---|---|---|---|---|
| `claude` | `@anthropic-ai/claude-code` | glibc | npm skips `claude-code-linux-arm64` (os mismatch), binary needs glibc, postinstall doesn't know `android`, auto-updater would replace it with a binary that can't exec | `--os=linux` install (tarball fallback), patchelf to Termux glibc, `DISABLE_AUTOUPDATER=1` — update via `recon update claude` |
| `codex` | `@openai/codex` | musl | npm skips the `codex-linux-arm64` alias package; musl resolver/TLS look in `/etc`, which doesn't exist | `--os=linux` install (tarball fallback), native exec, DNS path byte-patched to `/sdcard/dns.conf` |
| `gemini` | `@google/gemini-cli` | js | `#!/usr/bin/env node` shebang is a dead path; native optional deps (node-pty, keytar) are glibc `.node` files that can't load under Bionic | install *without* `--os` override so native optionals are skipped, shebang rewritten to Termux node, symlinked natively |
| `qwen` | `@qwen-code/qwen-code` | js | same as Gemini, plus Node ≥ 22 requirement | same as Gemini, Node version enforced before install |
| `opencode` | anomalyco/opencode releases | glibc | OpenCode 2 ships via GitHub releases while npm `opencode-ai` latest stays on 1.x; glibc binary cannot exec under Bionic | official linux-arm64 tarball, SHA256SUMS-verified, aria2 resumable, patchelfed to Termux glibc, symlink launcher |
| `agy` | Antigravity CLI (Google) | bionic | no npm package; official installer download gets killed / crawls single-connection on device | official manifest + SHA512 flow with aria2c parallel resumable download, native Bionic build linked into `$PREFIX/bin` |
| `devin` | Devin CLI (Cognition) | musl | official installer drops a static Linux bundle; DNS path points at /etc/resolv.conf which Android lacks | manifest + SHA256-verified bundle from static.devin.ai, aria2 resumable download, bundle kept whole in ~/.reconinstall/devin, DNS literal byte-patched, symlink launcher |
| `crush` | Crush (Charm) | musl | npm installer keys archives by platform-arch; android-arm64 does not exist, so npm install fails on Termux | official Linux_arm64 release tarball from GitHub, aria2 resumable, static Go binary, symlink launcher |
| `amp` | Amp | glibc | official installer drops a glibc binary in ~/.amp/bin, off Termux PATH and unable to exec under Bionic | version + SHA256 flow from static.ampcode.com, aria2 resumable, patchelfed to Termux glibc, symlink launcher |
| `grok` | x.ai/cli/unified | glibc | official installer links ~/.local/bin (off Termux PATH); binary is glibc | unified feed latest + .gz download, SHA256-verified, aria2 resumable, patchelfed to Termux glibc, symlink launcher |
| `droid` | Droid (Factory) | glibc | npm optionalDependency @factory/cli-linux-arm64 is skipped on android; binary is glibc | --os=linux install + tarball fallback like claude, patchelfed to Termux glibc, symlink launcher |

Full failure catalogue: [docs/PROBLEMS.md](docs/PROBLEMS.md).
Adding the next CLI: [docs/ADDING-A-TOOL.md](docs/ADDING-A-TOOL.md).

## How it works

1. **Recon** — detect Termux, arch (aarch64/x86_64), Node version, missing
   base packages (`nodejs git ripgrep curl ca-certificates`, plus `grun`
   for glibc tools, `proot` for musl tools), DNS/CA state.
2. **Fix the environment** — `pkg install` only what's missing; generate a
   fallback `resolv.conf` if Termux has none; ensure `$PREFIX/tmp` exists
   and `TMPDIR` points at it (Android has no `/tmp`).
3. **Install the official package** — straight from npm, with
   `--os=linux --cpu=arm64 --libc=glibc` for native tools so npm stops
   skipping the platform binary. Retried up to 3× with cache verification.
4. **Guarantee the platform binary** — if npm still skipped it, fetch the
   official platform tarball directly (`npm pack`, path-traversal checked)
   and unpack it where npm would have put it.
5. **Native launcher** — `$PREFIX/bin/<tool>` is a symlink to the real
   official binary/entry (patchelfed to Termux glibc, DNS-patched musl,
   or shebang-fixed JS). No wrapper scripts, no proot. For glibc CLIs a
   marked `~/.bashrc` shell function drops Termux's Bionic `LD_PRELOAD`
   for that exec — the glibc loader cannot load it
   ([docs/PROBLEMS.md](docs/PROBLEMS.md) #12).
6. **Verify or roll back** — `<tool> --version` must run. On update
   failure, the previous version is reinstalled and re-verified.

State lives in `~/.reconinstall/` (per-tool version records, fallback DNS).
Launchers are regenerated any time with `recon fix <tool>`. All ten
registry CLIs are device-verified native on an unrooted Infinix GT 30 Pro
(2026-12-21): claude, codex, gemini, qwen, opencode, agy, devin, crush,
amp, droid — `recon status` 10/10 native symlink.

## Honest limits

- **Install ≠ account.** Reconinstall makes the official CLI install and
  run. Whether your account/tier is served is upstream's call — e.g. since
  2026-06-18 Gemini CLI no longer serves free/Pro/Ultra personal accounts
  (Google moved those to Antigravity CLI `agy`); an API key or enterprise
  licence still works.
- **Codex sandbox:** Codex's Linux sandbox uses bubblewrap/user namespaces,
  which stock Android generally doesn't allow. If sandbox startup fails,
  that's the kernel, not the install — see `codex --help` for
  `--sandbox` options and choose consciously.
- **Claude auto-update is disabled in the wrapper** on purpose: the native
  updater would install a directly-exec'd glibc binary that cannot start
  on Bionic. `recon update claude` is the update path.
- **Upstream can change packaging.** A weekly CI job checks that the
  registry entries and platform-package names still match npm reality
  (`tools/check-upstream.sh`). If a vendor renames things, `recon doctor`
  output is what to paste into an issue.
- v0.1.0: logic is CI-tested against a fake Termux prefix with stubbed
  `pkg`/`npm`; device reports from real phones are what harden it next.

## Requirements

- Termux (F-Droid / GitHub build, not the outdated Play Store one), aarch64
  or x86_64, no root needed
- Internet for `pkg` + npm registry
- Everything else (`nodejs`, `grun`, `proot`, …) is installed for you

## Bahasa Indonesia

Reconinstall menyelesaikan masalah instalasi AI CLI resmi (Claude Code,
Codex CLI, Gemini CLI, Qwen Code, dan yang akan datang) di Termux native:
npm yang melewatkan binary platform karena mengira ini "android", binary
glibc yang tidak bisa jalan di Bionic, `resolv.conf` yang tidak ditemukan
binary musl, shebang `/usr/bin/env` yang mati, sampai auto-updater yang
merusak instalasinya sendiri. Paket resminya tetap yang diinstal, tanpa
modifikasi — yang diperbaiki lingkungannya, lalu hasilnya diverifikasi
benar-benar jalan, dan di-rollback kalau gagal.

```bash
curl -fsSL https://raw.githubusercontent.com/DamnSit/Reconinstall/main/install.sh | bash
recon doctor
recon install all
```

## License

MIT — see [LICENSE](LICENSE). Not affiliated with Anthropic, OpenAI,
Google, or Alibaba. All CLI names belong to their owners; Reconinstall only
installs their official packages.
