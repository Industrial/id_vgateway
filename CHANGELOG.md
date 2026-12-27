# Changelog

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
