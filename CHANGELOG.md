# Changelog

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
