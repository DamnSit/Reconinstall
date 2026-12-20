# Adding the next AI CLI

New AI CLIs ship constantly. Reconinstall is built so supporting one is a
registry entry, not a rewrite.

## First: classify it

Install the official package on desktop Linux and look at what it ships:

```bash
npm pack <package> && tar -tzf *.tgz | head -30
npm view <package> bin engines optionalDependencies os cpu libc
```

Three kinds cover everything seen so far:

| Kind | Signs | Strategy |
|---|---|---|
| `js` | bin is a `.js` bundle; native bits only in optionalDependencies | install without `--os` override (native optionals skipped), wrapper execs bundle with Node |
| `glibc` | optionalDependency `<pkg>-linux-arm64` with `libc:["glibc"]`, or a native binary needing `/lib/ld-linux-*` | `--os=linux --cpu=arm64 --libc=glibc` install, `grun` wrapper |
| `musl` | Rust/Go static binary, `*-unknown-linux-musl` paths | `--os=linux` install, `proot` wrapper with `/etc` binds |

## Try it without code

```bash
recon install npm:@scope/new-cli                 # js kind (default)
recon install npm:@scope/new-cli --bin newcli    # if bin name differs
recon install npm:@scope/new-cli --kind musl     # native kinds
```

If that installs and `--version` runs, it's already supported. A registry
entry just makes it a first-class name.

## Add the registry entry

In `bin/recon`, add the name to `TOOL_NAMES` and one case in `load_tool`:

```bash
newcli)
  T_PKG="@scope/new-cli"; T_BIN="newcli"; T_KIND="js"; T_NODE=22
  T_DESC="New CLI (Vendor) — Node bundle" ;;
```

For native kinds, also add the platform package mapping in
`platform_pkg` — check the real spec first; vendors differ:

- Claude style: `@anthropic-ai/claude-code-linux-arm64@<version>`,
  binary at package root.
- Codex style: alias spec
  `@openai/codex-linux-arm64@npm:@openai/codex@<version>-linux-arm64`,
  binary at `vendor/aarch64-unknown-linux-musl/bin/codex`.

Verify the spec actually packs before committing to it:

```bash
npm pack "<spec>" --dry-run
```

## Check the traps

Run through [PROBLEMS.md](PROBLEMS.md) for the new tool:

- Postinstall script that doesn't know `android`? (Claude needed
  `--ignore-scripts`.) Check `npm view <pkg> scripts`.
- Auto-updater that would replace the wrapper/binary? Disable it in the
  wrapper, route updates through `recon update`.
- Node floor higher than 22? Set `T_NODE`.
- Extra `/etc` paths, config dirs, or env vars the binary expects?
  Add binds/exports to its wrapper branch.
- Account/tier restrictions that look like install failures? Document
  them in README's honest-limits section, not in code.

## Test it

```bash
bash tests/run.sh                 # stubbed suite must stay green
recon doctor                      # on a real phone
recon install newcli && newcli --version
recon update newcli               # rollback path
recon fix newcli                  # wrapper regeneration
```

Add a stub case for the new package in `tests/run.sh` mirroring its real
layout (bin entry, platform package shape), so CI catches registry rot.
`tools/check-upstream.sh` picks the new entry up automatically if you add
it there too.
