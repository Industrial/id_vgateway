# Agent instructions

id_vgateway is one small tool in its own repository: a crate (`id_vgateway`,
binary `vgateway`) and a flake (package, overlay, checks). It is part of a set of
`id_v*` tools kept on each other's latest releases by
[equilibrium](https://github.com/Industrial/equilibrium).

`vgateway serve` is the host-side LLM gateway of one agent slot
(nixos-dotfiles ADR-0009 decision 7, issue #402): it swaps the guest's
per-session bearer for the host's Anthropic credential, redacts secrets from
request bodies, enforces the session's budget, streams responses through and
writes an audit line per request. The units are declared by the consumer, for
now nixos-dotfiles' `features/ai/agent-vm`. This repository has no NixOS module.

## Layout

| Path | What |
|------|------|
| `src/common.vlt` | The error type |
| `src/cli.vlt` | Options, defaults and `USAGE` |
| `src/redact.vlt` | The secret patterns and the JSON body redaction (pure) |
| `src/meter.vlt` | Output tokens from a response body, chunk by chunk (pure) |
| `src/session.vlt` | Token check (constant time), session id, the budget ledger |
| `src/audit.vlt` | The audit entry, its line and the append |
| `src/proxy.vlt` | The handler, header rules, upstream client, streaming, `router` |
| `src/app.vlt` | `serve` and `check-config`; `main_code` |
| `src/itest.vlt` | The gateway end to end against a mock upstream (tests only) |
| `src/lib.rs`, `src/main.rs` | `include!`s of the generated Rust, and the entry point |
| `tests/vlt/binary.vlt` | The binary: `--help`, usage errors, `serve` on `127.0.0.1:0` until its SIGTERM |
| `tests/suite.rs` | `include!`s of the compiled `tests/vlt` |
| `build.rs` | Compiles `src/*.vlt` into `OUT_DIR` and `tests/vlt/*.vlt` into `OUT_DIR/tests` |
| `coverage.toml` | `min = N`, the coverage gate's minimum; nothing else is allowed in it |
| `nix/package.nix` | The package, from `Cargo.lock` alone (no generated Cargo.nix) |
| `devenv.nix` | The development environment; `flake.nix` never imports it |

## Commands

Run everything through devenv; nothing else is assumed on PATH.

```sh
devenv shell -- check       # fmt, clippy -D warnings, tests, cargo package
devenv shell -- check-nix   # alejandra, nix flake check (the package with its tests)
devenv shell -- coverage    # cargo llvm-cov, then id_vcov check against coverage.toml
devenv test                 # both: the CI gate
```

## Coverage

Line coverage of the `.vlt` source is gated in CI (the `coverage` job, run by
[id_vcov](https://github.com/Industrial/id_vcov) at the pin of flake.nix's
`id_vcov` input) at the ratchet value in `coverage.toml` (`min = N`, nothing else).
There are no exclusions and none may be added: no ignore comments, no exclude list,
no path filter. A path without a test seam gets a capability with a live and an
in-memory implementation, not an exception. The value may only rise.

## Rules

- Source is Voltaic (`.vlt`) on id_effect. Do not add hand-written Rust beyond
  the `include!`s, and no hand-rolled threads, loops or retries: use id_effect's
  effects and streams.
- Voltaic and id_effect are pinned exactly (`=x.y.z`). Bump them deliberately and
  run the full gate.
- `Cargo.lock` is committed and is what Nix builds from. After any dependency
  change, `cargo metadata` (or a build) updates it; never hand-edit it.
- Behaviour changes need a test in the `.vlt` file they touch. Tests use fake
  tokens and credentials and a loopback mock; nothing may contact Anthropic.
  Ports are ephemeral (`127.0.0.1:0`), never fixed, and a signal goes only to
  a child the test started.
- Never log, store or echo a token, the credential or a body. The audit line
  has a hash prefix for the session and a count for redactions.
- The CLI flags are a contract with the consumer's units: keep them.
- Commits are conventional (`feat:`, `fix:`, `chore:` …): equilibrium picks the
  next release version from them.

## Releases

A tag `vX.Y.Z` is a release. equilibrium cuts them: after its own work merges, it
opens a release pull request (`chore(release): vX.Y.Z`: Cargo.toml's version,
Cargo.lock, CHANGELOG.md), and once that merges it pushes the tag. `publish.yml`
then checks the tag against Cargo.toml's version, creates the GitHub Release,
attaches the binary, .crate and SBOM, and publishes to crates.io. Tags are not
signed. Flake consumers pin the tag (`github:Industrial/id_vgateway/vX.Y.Z`), and
equilibrium moves that pin.
