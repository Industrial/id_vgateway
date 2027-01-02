# Changelog

## 0.2.7

### Fixes and other changes

- chore(deps): bump 3 dependencies to their latest releases (#25) (db05473)

## 0.2.6

### Fixes and other changes

- chore(deps): bump 3 dependencies to their latest releases (#22) (a40e543)

## 0.2.5

### Fixes and other changes

- chore(deps): bump 5 dependencies to their latest releases (#19) (54fd666)

## 0.2.4

### Fixes and other changes

- chore(deps): bump id_vcov to v0.2.1 (#16) (3cac384)

## 0.2.3

### Fixes and other changes

- fix(deps): back to id_effect 0.13.0 (#13) (04dcc81)

## 0.2.2

### Fixes and other changes

- chore(deps): bump id_vcov to v0.2.0 (#11) (a07e694)

## 0.2.1

### Fixes and other changes

- chore(deps): bump 5 dependencies to their latest releases (#8) (920c1f9)
- test: cover serve, check-config, the broken upstream and the binary; raise the coverage gate to 95 (#6) (f719d42)
- ci: gate .vlt line coverage with id_vcov at the 84% baseline (#5) (ed5abb6)
- docs: what check-config says about each credential (#4) (1a00b9d)

## 0.2.0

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
