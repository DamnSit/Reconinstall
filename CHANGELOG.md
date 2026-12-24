# Changelog

## 0.14.6

- Fix TUI self-update restart loop: drain buffered keypresses, drop stale RECON_VERSION from the child env, and mark RECON_JUST_UPDATED so the restarted TUI cannot immediately re-trigger the same update.

## 0.14.5

- codex() shell function forwards --cd "$PWD" to the daemon session (remote sessions otherwise inherit the daemon's startup directory, device 2026-12-24). Existing ~/.bashrc block upgraded in place on `recon fix codex`.

## 0.14.4

- Self-update removes a plain-file $PREFIX/bin/recon first (npm EEXIST otherwise), in both TUI [u] and `recon self-update`.

## 0.14.3

- Patch Codex 0.180+ openat2 SIGSYS: it opens the TUI log dir with openat2(RESOLVE_BENEATH), which Android seccomp kills. Every `mov w8,#437` becomes `mov w8,#56` (openat); openat rejects the how-pointer as flags with EINVAL and the caller falls back. Applied on install/`recon fix codex`.

## 0.14.2

- Self-update in place: TUI shows `reconinstall X available — press [u] to update`, updates via npm and restarts itself. CLI: `recon self-update`.

## 0.14.1

- Fix stale platform binary after upgrade: npm can update the main package while skipping the new platform package, leaving the old binary (codex main 0.180.0 + binary 0.179.0 on device). `ensure_platform_binary` now compares platform vs main version and fetches the matching tarball on mismatch. TUI probes the binary's own --version instead of trusting package.json.

## 0.14.0

- `recon self-uninstall`: clean removal of all 10 CLIs, ~/.reconinstall, ~/.bashrc blocks, the npm package, and any plain-file $PREFIX/bin/recon (the EEXIST blocker), so reinstalling is one command. Configs in ~/ kept. `recon uninstall all` added too.
- Self update check via npm: `recon --version`, `status`, `doctor`, and the TUI notice when a newer reconinstall is published (cached 24h, silent offline).

## 0.13.4

- TUI actions run on the normal screen with inherited stdio instead of piping through the log panel: a long pkg/dpkg install inside the panel got the TUI killed mid-unpack on device, leaving dpkg interrupted. Press enter to return to the TUI.

## 0.13.3

- README quickstart installs `reconinstall@latest`; npm page refresh.

## 0.13.2

- Self-heal interrupted dpkg: `pkg_install` runs `dpkg --audit` first and finishes half-configured packages with `dpkg --configure -a`, plus one heal-and-retry on install failure. A killed pkg run no longer cascades into every later install failing.

## 0.13.1 — 2026-12-21

- Grok removed from the registry at the user's order (he already has
  the app); glibc shell-function block bumped to v4 without grok.

## 0.13.0 — 2026-12-21

- Grok Build CLI added (11th registry tool): unified feed
  x.ai/cli/unified, latest 2.0.25 at add time, agent-host glibc binary
  via .gz + SHA256 of plain binary, aria2 resumable, patchelfed native
  symlink; official installer links ~/.local/bin off Termux PATH.
  glibc shell-function block bumped to v3 to include grok.

## 0.12.0 — 2026-12-21

- OpenCode moves to the 2.x line: npm opencode-ai latest is still
  1.19.6, so recon now installs the official GitHub release tarball
  (v2.6.6 at switch time, glibc arm64, SHA256SUMS-verified, aria2
  resumable), patchelfed native like amp; old npm 1.x packages are
  removed. TUI latest-check follows GitHub releases for opencode.
  Crush faccessat2 patch device-verified interactive ("nice jalan").

## 0.11.5 — 2026-12-21

- Crush interactive startup died SIGSYS: Go os/exec.LookPath calls
  faccessat2 (439), blocked by Android seccomp. Byte-patch the single
  `mov x0, #439` in the arm64 binary to faccessat (48, same signature)
  on install and on `recon fix crush`. --version alone never hit it.

## 0.11.4 — 2026-12-21

- TUI toolState version probe drops LD_PRELOAD for glibc tools; amp
  showed [ MISSING ] in the TUI while `recon status` said installed.

## 0.11.3 — 2026-12-21

- Status/list/TUI version probes drop LD_PRELOAD like verify does, so
  amp shows its version and the count reaches 10/10. All ten registry
  CLIs device-verified native on the Infinix GT 30 Pro.

## 0.11.2 — 2026-12-21

- `recon fix amp|crush` reuses the already-downloaded binary instead of
  re-downloading it; verify retries once when a tool exits with empty
  output (amp's first native run did, manual rerun works).
- Device-verified native: claude 2.1.353, opencode 1.19.6, droid
  1.38.0, crush 1.1.0 (9/10 native; amp pending fix rerun).

## 0.11.1 — 2026-12-21

- Fix glibc shell functions: `env -u LD_PRELOAD command <tool>` cannot
  work, command is a shell builtin. Functions now exec the launcher by
  absolute path; older blocks are replaced in place.

## 0.11.0 — 2026-12-21

- Root cause found for every glibc CLI landing on grun fallback:
  Termux exports LD_PRELOAD=libtermux-exec-ld-preload.so (Bionic), and
  the glibc loader dies loading it ("libc.so: invalid ELF header", then
  "version LIBC not found" with a symlink shim). Native glibc exec works
  with LD_PRELOAD dropped (device-verified with amp). recon now adds a
  marked ~/.bashrc block with one shell function per glibc CLI
  (claude/opencode/amp/droid) that unsets LD_PRELOAD for that exec —
  launcher stays a native symlink, same pattern as codex(). Verify runs
  glibc tools the same way. Crush verified native on device (1.1.0).

## 0.10.2 — 2026-12-21

- Move the ld-linux DT_NEEDED removal into write_wrapper: `recon fix`
  re-patchelfes in place and never ran the install_amp copy, so amp
  kept falling back to grun on device.

## 0.10.1 — 2026-12-21

- Amp device fix: binary lists ld-linux-aarch64.so.1 as DT_NEEDED, so
  with rpath at Termux glibc the loader died on glibc's libc.so linker
  script ("invalid ELF header") and fell back to grun. Drop the
  redundant NEEDED entry before patchelfing the interpreter.

## 0.10.0 — 2026-12-21

- Added Crush, Amp, and Droid — only the ones whose official install
  actually breaks on Termux. Crush: npm installer has no android-arm64
  archive target; recon fetches the official static Go release
  tarball. Amp: official installer drops a glibc binary off PATH;
  recon runs its version/SHA256 flow and patchelfes. Droid: npm skips
  @factory/cli-linux-arm64 on android; generic --os=linux + tarball
  fallback + patchelf. Goose (installer already detects Termux and
  picks the musl build) and Kimi Code (plain JS bundle) install fine
  directly and are deliberately not in the registry. Device tests
  pending.

## 0.9.0 — 2026-12-21

- Added Devin CLI (Cognition) as seventh registry CLI: official
  manifest + tarball flow from static.devin.ai (version 3000.17.27 at
  add time), SHA256 verified, aria2 resumable download, bundle kept
  whole (bin/ + libexec/ + share/) under ~/.reconinstall/devin,
  static musl binary with DNS literal byte-patched like codex,
  symlink launcher, TUI row + upstream badge. Device-verified same day
  on the unrooted Infinix GT 30 Pro: download 4.0 MiB/s, SHA256 ok,
  devin 3000.17.27 runs and reaches the login screen.

## 0.8.2 — 2026-12-21

- Removed Muse Code from the registry. Device-verified on an
  unrooted Infinix GT 30 Pro: the official static binary dies with
  SIGSYS (openat2 blocked by Android seccomp) in interactive mode,
  with --disable-sandbox, and in headless exec after login transport
  failure. It does not run native on Android today; recon will not
  pretend otherwise. Six verified CLIs remain.

## 0.8.1 — 2026-12-21

- Device-report fix: muse interactive mode dies with SIGSYS (its
  bubblewrap/seccomp sandbox vs Android seccomp); --version works.
  A marked muse() shell function now injects the official
  --disable-sandbox flag for interactive/headless runs, passing
  login/version/help through untouched.

## 0.8.0 — 2026-12-21

- Added Muse Code (Meta) as seventh registry CLI: official
  installer (dev.meta.ai/install.sh, no npm package) run into
  ~/.reconinstall/muse, binary patchelfed to Termux glibc with grun
  fallback, MUSE_NO_AUTO_UPDATE=1 in the env block, TUI row + detail.

## 0.7.5 — 2026-12-21

- Compact (zoomed) TUI no longer hides the detail panel or footer
  keys; layout stacks instead of dropping information.

## 0.7.4 — 2026-12-21

- `recon fix` on a glibc CLI whose native launcher still fails
  verification now restores the grun fallback instead of leaving a
  broken symlink behind. patchelf failures report their actual error,
  and a missing glibc loader or patchelf is named instead of silent.
- TUI latest-version badge only fires for a strictly newer upstream
  (a pinned/newer install no longer reads as an update), the detail
  panel says "(not installed)" instead of "up to date" for missing
  CLIs, and [r] refresh / finished actions recheck upstream.

## 0.7.3 — 2026-12-21

- TUI checks upstream versions on open (npm registry per package,
  Antigravity manifest), shows `↑ <version>` on rows with an update
  and a latest/up-to-date line in the detail panel. Async, silent
  when offline.

## 0.7.2 — 2026-12-21

- TUI actions (install/verify/fix/all/doctor) now run inside the
  TUI: output streams into a LOG panel, exit code shown, any key
  returns to the manifest. Removed the header tagline.

## 0.7.1 — 2026-12-21

- TUI progress counts fallback-wrapper installs as installed (they
  run; ⚠ only flags the launcher kind), footer split over two lines
  so it no longer clips at phone widths.

## 0.7.0 — 2026-12-21

- TUI rewritten in Node with the Whatsapp-HD renderer architecture:
  alternate screen, autowrap off, every line clipped to the tty
  width, full-height truecolor background, diff repaint, resize
  handling, numbered cargo rows and a detail panel for the selected
  CLI. Actions leave the TUI, run the recon subcommand, and return.
  The bash menu remains as fallback before node is installed.

## 0.6.1 — 2026-12-21

- Device-report fix (ZeroTermux): alternate screen alone left old
  terminal content bleeding through the TUI. Now paints the full
  terminal height with the base background every frame, diffed per
  line, exactly like Whatsapp-HD's renderer.

## 0.6.0 — 2026-12-21

- TUI renderer ported from DamnSit/Whatsapp-HD's approach: alternate
  screen buffer, autowrap disabled (overflow clips instead of
  wrapping into a mess at any zoom), truecolor palette (mint/blue/
  muted on deep navy), diff-rendered lines. Restores terminal state
  on exit and around actions.

## 0.5.2 — 2026-12-21

- TUI width from `stty size` (tty ioctl) first, tput as fallback —
  tput can report a stale 80 under Termux pinch zoom.

## 0.5.1 — 2026-12-21

- Device-report fix: TUI width now comes from the tty (tput cols),
  not the COLUMNS env var, which goes stale under Termux pinch zoom
  and made the wide manifest layout wrap into a mess. Detail card
  only at 72+ columns; below that the compact list.

## 0.5.0 — 2026-12-21

- TUI redesign as a cargo manifest: per-CLI glyphs, manifest header,
  and a detail card beside the list showing the selected CLI's stamp
  ([ INSTALLED ] / [ MISSING ] / [ FALLBACK ]), command, official
  package, kind and bridge route, and version. Moving the selection
  repaints only the list rows and card. Compact mode keeps the list.

## 0.4.2 — 2026-12-21

- Device-report fix: TUI scrolling felt heavy. Selection moves now
  take a fast path repainting only the two affected rows; terminal
  width and daemon state are cached (width re-read on SIGWINCH, so
  pinch zoom still adapts), no forks per keypress.

## 0.4.1 — 2026-12-21

- Device-report fix: TUI no longer full-clears and repaints on every
  keypress (looked like constant loading/refreshing). Frames are
  diff-rendered — only changed lines repaint, cursor-addressed.

## 0.4.0 — 2026-12-21

- TUI redesign: framed panel with rounded borders, 256-color palette,
  highlighted selection bar, colored state marks, installed-progress
  bar, codex-daemon indicator, and key chips. Width-adaptive (compact
  under 64 columns), state cached between keypresses, `r` refreshes.
  Still pure bash + ANSI, no dependencies.

## 0.3.2 — 2026-12-20

- Failure isolation: each tool in `recon install all` (and each TUI
  action) now runs in a subshell, so one tool dying mid-install — npm
  failure, missing deps on a fresh Termux — no longer aborts the
  remaining tools or kicks you out of the interactive menu. Multi-tool
  installs end with a summary naming any failures and the retry
  command. `pkg update` still runs only once per session (marker file
  shared across the subshells).

## 0.3.1 — 2026-12-20

- Device-report fixes: TUI layout now adapts to terminal width
  (compact columns under 64 cols, so pinch zoom no longer wraps rows
  into a mess), and installed-state detection gained fallbacks
  (sed version parse when node yields nothing, PATH lookup for the
  launcher) after the TUI showed installed CLIs as missing.

## 0.3.0 — 2026-12-20

- Interactive terminal UI: plain `recon` in a terminal (or
  `recon tui`) opens a pure-bash ANSI menu — arrow/j/k navigation,
  per-CLI install state and version, enter to install/update the
  selected CLI, v verify, f fix, a install all, d doctor, q quit.
  Non-tty invocations still print usage.

## 0.2.13 — 2026-12-20

- `recon status`: installation status dashboard — per-CLI version,
  launcher state (native symlink / fallback / missing), codex daemon
  state, shell env/function blocks, and an installed/total summary.
  Exit code 0 only when every CLI is installed.

## 0.2.12 — 2026-12-20

- Tidied the package list: `recon list` now shows tool, command,
  official package, kind, installed version, and description in
  aligned columns; README supported-CLIs table gained the missing
  OpenCode and Antigravity rows.

## 0.2.11 — 2026-12-20

- Device-report fix: single-connection curl downloaded the 83 MB
  Antigravity tarball at ~22 KB/s (~1 hour). Now uses aria2c with 16
  parallel range connections (installed via pkg if missing), curl
  resume as fallback.

## 0.2.10 — 2026-12-20

- Device-report fix: Google's installer curl was Killed mid-download
  of the large Antigravity tarball. Recon now performs the same
  official manifest + SHA512 flow itself with a resumable, retrying
  download (curl -C -), then extracts and links agy.

## 0.2.9 — 2026-12-20

- Antigravity CLI (`agy`) added: no npm package exists, so recon runs
  Google's official installer (antigravity.google/cli/install.sh),
  which detects Termux and downloads the native Bionic build with
  SHA512 verification, into ~/.reconinstall/antigravity/bin and links
  agy into $PREFIX/bin. Included in `install all`.

## 0.2.8 — 2026-12-20

- Device-report fix: OpenCode's musl binary is dynamically linked
  (interpreter /lib/ld-musl-aarch64.so.1, absent on Android) and died
  with "required file not found". Switched to the glibc platform
  package, patchelfed to Termux glibc like Claude.

## 0.2.7 — 2026-12-20

- Device-report fix: OpenCode install died with EBADPLATFORM — its main
  package declares os/cpu, unlike Claude/Codex, so the --os override
  alone is not enough. npm now gets --force for opencode.

## 0.2.6 — 2026-12-20

- OpenCode added to the registry (`recon install opencode`, included
  in `all`): official `opencode-ai` package, musl platform binary
  (`opencode-linux-<cpu>-musl`) forced in with --os/--cpu/--libc=musl,
  postinstall placeholder copy skipped, native symlink launcher.

## 0.2.5 — 2026-12-20

- Plain `codex` now behaves like upstream: a marked shell function in
  ~/.bashrc (installed on codex install/fix) starts the WebSocket
  app-server on demand and connects interactive/resume/fork sessions
  to it; `codex --no-daemon` and subcommands pass through untouched.
  Remove with `recon codex-daemon shell-off`.

## 0.2.4 — 2026-12-20

- `recon codex [args...]`: one command — starts the WebSocket
  app-server if needed, then opens the Codex TUI connected to it
  (default `--yolo`). No more start/status/connect sequence.

## 0.2.3 — 2026-12-20

- Device-report fix: codex app-server started by `recon codex-daemon`
  was Killed as soon as recon exited (same command from an interactive
  shell survived). Now launched via setsid with stdin from /dev/null
  so it fully detaches from the short-lived parent.

## 0.2.2 — 2026-12-20

- `recon codex-daemon start|stop|status|restart`: manages Codex's
  app-server over loopback WebSocket (ws://127.0.0.1:4500), verified
  working on device with `codex --yolo --remote ws://127.0.0.1:4500`.
  The managed daemon cannot work on Android (socket hardcoded under
  shell-owned /tmp; custom unix socket also Permission denied), so
  this gives the shared-session daemon benefits without it.

## 0.2.1 — 2026-12-20

- Device-report fix: interactive `codex --yolo` died with "app server
  did not become ready" — Codex's app-server daemon puts its control
  socket under /tmp, which Android does not have. Recon now writes
  `daemon_auto_start = false` (and `check_for_update_on_startup =
  false`) into ~/.codex/config.toml, merging with existing config.

## 0.2.0 — 2026-12-20

- Native-first redesign from device feedback ("kok wrapper sih, kan
  kubilang package native; ini juga kok masuk proot"): no proot, no
  wrapper scripts. Launchers are symlinks to the real binary/entry.
  Claude is patchelfed to Termux's glibc interpreter (grun only as
  automatic fallback), Codex's static musl binary runs directly with
  its /etc/resolv.conf literal byte-patched to /sdcard/dns.conf and
  bundled rg swapped for Termux ripgrep, JS entries get their shebang
  rewritten to Termux node. Expected env (TERMUX_VERSION — fixes
  Gemini's clipboardy false "install Termux" error — SSL_CERT_FILE,
  TMPDIR, DISABLE_AUTOUPDATER) goes in a marked ~/.bashrc block.
  Qwen 0.30.8 verified on device in this round; Codex under proot had
  hung (signal 15 on verify timeout).

## 0.1.4 — 2026-12-20

- Device-report fix: environment readiness was cached after the first
  tool, so `install all` skipped proot for codex after claude succeeded
  (`exec: proot: not found`). Kind-specific deps are now checked per
  tool, and one tool failing verification no longer aborts the rest.
  Claude Code 2.1.353 verified running on a real device in this round.

## 0.1.3 — 2026-12-20

- Device-report fix: node that exists but cannot start
  (`CANNOT LINK EXECUTABLE "node": library "libcrypto.so.4" not found` —
  half-updated rolling Termux) is detected and healed with `pkg upgrade`
  before installing; `recon doctor` reports broken node distinctly.

## 0.1.2 — 2026-12-20

- Device-report fix: `pkg update` retries 3x instead of failing once and
  continuing on stale lists; `glibc-repo` install failures are no longer
  swallowed (they surfaced as misleading "Unable to locate package
  glibc-runner"); glibc-runner install retries after a list refresh;
  mirror preselection also replaces the "all mirrors" pseudo-group;
  Google Play Termux build is detected (glibc/grun cannot work there).

## 0.1.1 — 2026-12-20

- Fresh-Termux fix from first device report: when no mirror is selected,
  preselect the default Cloudflare mirror instead of letting the first
  `pkg update` test every mirror worldwide (looks like a hang/error).
  `recon doctor` now reports mirror selection state.

## 0.1.0 — 2026-12-20

First release.

- `recon doctor` — environment reconnaissance (Termux, arch, Node, grun,
  proot, DNS, CA certs, registry, per-tool state).
- `recon install|update|fix|verify|uninstall` for Claude Code, Muse,
  Gemini CLI, and Qwen Code, plus any future npm CLI via
  `recon install npm:@scope/name`.
- Core fixes: `--os=linux --cpu --libc` platform-package selection with
  direct-tarball fallback, `grun` wrapper for glibc binaries, `proot`
  `/etc` binds for musl binaries, Node-exec wrappers for JS bundles
  (shebang-proof, native optionals skipped), symlink-safe wrapper writes,
  Claude auto-updater disabled in favor of verified updates.
- Verification after every install; automatic rollback on failed update;
  3-attempt npm installs with cache verification.
- Stubbed-Termux test suite (33 checks) + weekly upstream-packaging watch.
