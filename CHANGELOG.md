# Changelog

## Unreleased

- `--credential-file` may be Claude Code's login file: its `claudeAiOauth`
  access token is used while unexpired, re-read per request (account switches
  and refreshes by the host's `claude` apply at once). vgateway never refreshes
  it; an expired login is refused with a 502 that says so, nothing forwarded.
  `check-config` says which kind of credential it found and how long a login is
  still valid, never its value. A bare token works as before.

## 0.1.0

- `vgateway serve`: the host-side LLM gateway of one agent slot. The guest's
  per-session bearer is checked against the slot's token file and swapped for
  the host's credential; JSON request bodies are redacted (GitHub tokens,
  Anthropic keys, AWS access keys, PEM and OpenSSH private keys); responses
  stream through unbuffered; each session has a request and an output-token
  budget (`429` past it); one JSON audit line per request.
- `vgateway check-config`: the options and files, checked.
- The flake has `packages.<system>.default`, `overlays.default`
  (`pkgs.id_vgateway`) and `checks.package` (the package with its tests).
