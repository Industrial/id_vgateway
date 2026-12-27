# id_vgateway

The host-side LLM gateway for agent microVMs. Each slot's guest runs Claude
Code with

```sh
ANTHROPIC_BASE_URL=http://10.233.N.1:3129
CLAUDE_CODE_OAUTH_TOKEN=<a random bearer made for this session>
```

and `vgateway serve` on the host, listening on that address only:

1. checks the request's `Authorization: Bearer …` against the slot's session
   token file (re-read per request, compared in constant time; a missing or
   empty file refuses everyone), else answers `401`;
2. checks the session's budget (requests, and output tokens from the
   responses' `usage`), else answers `429` without contacting the upstream;
3. redacts known secret shapes in the JSON request body's string values
   (GitHub tokens, Anthropic keys, AWS access keys, PEM and OpenSSH private
   key blocks) to `[REDACTED]`;
4. forwards the method, path and query to the upstream with the bearer
   replaced by the host's credential (re-read per request, so rotation works),
   hop-by-hop headers removed and everything else (`anthropic-beta`,
   `anthropic-version`, …) untouched;
5. streams the response back as it arrives (SSE for `"stream": true`), status
   and headers passed through, counting output tokens on the way;
6. appends one JSON line per request to the slot's audit log.

The guest never holds the Anthropic credential: it holds a bearer that is only
good at its own slot's gateway, for one session.

### The credential file

`--credential-file` is either:

- **a bare token**, e.g. from `claude setup-token` (one account, long-lived); or
- **Claude Code's own login file** on the host (JSON with
  `claudeAiOauth.accessToken` and `expiresAt`). Its access token is used while it
  is valid. The file is read for every request, so when the operator logs in
  again, switches accounts or the host's `claude` refreshes it, the next request
  uses the new one. vgateway **never refreshes** the login: a refresh rotates the
  refresh token and would log the operator's own `claude` out. Once it has
  expired, requests get a `502` saying so (nothing is forwarded) until `claude` is
  used on the host again. The gateway then has to run as the login's owner, with
  read access to that file only (see the consumer's unit).

`vgateway check-config` says which kind it found, never the value (the path
here is an example):

```text
ok    --credential-file /run/creds/anthropic: a bare token
ok    --credential-file /run/creds/anthropic: a Claude login, valid for 412 more minutes
fail  --credential-file /run/creds/anthropic: the operator's Claude login expired; use `claude` on the host once to refresh it
```

Written in [Voltaic](https://github.com/Industrial/voltaic) on
[id_effect](https://github.com/Industrial/id_effect): axum under
`id_effect_axum` (every request a fiber; a client that goes away interrupts
it), the upstream through `id_effect_platform`'s reqwest/rustls client.

## Usage

```sh
vgateway serve --listen 10.233.N.1:3129 --slot N \
  --session-token-file /var/lib/microvm-host/agent-N/session/llm.token \
  --credential-file "$CREDENTIALS_DIRECTORY/anthropic-oauth-token" \
  --upstream https://api.anthropic.com \
  --audit-log /var/log/vgateway/agent-N.jsonl \
  [--budget-requests 2000] [--budget-output-tokens 2000000]

vgateway check-config …the same options…   # checks, prints, exits 0 or 1
```

- A session is one value of the token file. The budget counters start at zero
  whenever the value changes. `0` turns a budget off. The defaults are 2000
  requests and 2000000 output tokens.
- Output tokens: `usage.output_tokens` of a JSON response body, or the largest
  `usage.output_tokens` of a stream's `message_delta` events (the API reports a
  cumulative count). Counted as the body streams through, never held back. A
  response's tokens are charged when its body ends, so the request that crosses
  the limit completes and the next one gets the `429`.
- `GET /vgateway/health` answers `200 ok` without a token and forwards nothing.
- Errors are in the Messages API's shape:
  `{"type":"error","error":{"type":"authentication_error","message":"…"}}` (401),
  `rate_limit_error` (429), `invalid_request_error` (400: an unreadable body
  over 64 MiB, or a method other than GET, POST, PUT, DELETE or PATCH),
  `api_error` (502: the upstream unreachable or no credential).
- The client asks the upstream for gzip only (the guest's `accept-encoding` is
  not forwarded) and decodes it, so the guest gets a plain body and the meter
  reads plain events. No retries, no redirects followed, a 15 s connect timeout
  and a one-hour limit per response.
- SIGTERM or SIGINT: stop accepting, drain the requests in flight (30 s), exit 0.

## The audit log

One line per request (the health check excepted), appended whole:

```json
{"ts":"2026-12-27T10:00:00.123Z","slot":2,"session":"ba7816bf","method":"POST","path":"/v1/messages","status":200,"upstream_ms":812,"bytes_in":5120,"bytes_out":2301,"output_tokens":42,"redactions":0,"outcome":"forwarded"}
```

`session` is the first 8 hex digits of the token's SHA-256, never the token.
`path` has no query string. `redactions` is a count. `outcome` is `forwarded`,
`unauthorized`, `over_budget` or `upstream_error`. A forwarded request's line is
written when its response body ends, however it ends (done, the upstream
breaking off, the client going away), and `upstream_ms` runs until then. A new
file is made mode 0640; rotation is the consumer's (the file is opened per line).

## A systemd unit

One per slot. vgateway needs no root and no capability: it binds the slot's
host address (a port above 1024) and reads two files.

```ini
[Unit]
Description=vgateway for agent slot 2
# After (and BindsTo) whatever brings up 10.233.2.1, the slot's host address.
After=network-online.target
Wants=network-online.target

[Service]
ExecStart=/run/current-system/sw/bin/vgateway serve \
  --listen 10.233.2.1:3129 --slot 2 \
  --session-token-file /var/lib/microvm-host/agent-2/session/llm.token \
  --credential-file %d/anthropic-oauth-token \
  --upstream https://api.anthropic.com \
  --audit-log /var/log/vgateway/agent-2.jsonl
LoadCredential=anthropic-oauth-token:/run/secrets/anthropic-oauth-token
# A user of its own that may read the slot's session dir (group agent-vm,
# the dir is 2770 agent-vm-2:agent-vm); or DynamicUser=yes with
# SupplementaryGroups=agent-vm.
User=vgateway
Group=vgateway
SupplementaryGroups=agent-vm
LogsDirectory=vgateway
LogsDirectoryMode=0750
Restart=on-failure
# The guest's side only, and the upstream.
IPAddressDeny=any
IPAddressAllow=10.233.2.0/30
# Anthropic's published API range (check it), or leave egress to the host firewall:
IPAddressAllow=160.79.104.0/23
RestrictAddressFamilies=AF_INET AF_INET6 AF_UNIX
ProtectSystem=strict
ReadWritePaths=/var/log/vgateway
ReadOnlyPaths=/var/lib/microvm-host/agent-2/session
ProtectHome=yes
PrivateTmp=yes
PrivateDevices=yes
ProtectKernelTunables=yes
ProtectKernelModules=yes
ProtectKernelLogs=yes
ProtectControlGroups=yes
ProtectClock=yes
ProtectHostname=yes
ProtectProc=invisible
ProcSubset=pid
NoNewPrivileges=yes
CapabilityBoundingSet=
AmbientCapabilities=
LockPersonality=yes
MemoryDenyWriteExecute=yes
RestrictNamespaces=yes
RestrictRealtime=yes
RestrictSUIDSGID=yes
SystemCallArchitectures=native
SystemCallFilter=@system-service
SystemCallFilter=~@privileged @resources
UMask=0027

[Install]
WantedBy=multi-user.target
```

DNS needs the resolver reachable too (`IPAddressAllow=` its address, or
`127.0.0.53` for systemd-resolved), and the CA bundle at `/etc/ssl/certs`.

## NixOS

```nix
{
  inputs.id_vgateway = {
    url = "github:Industrial/id_vgateway/v0.1.0";
    inputs.nixpkgs.follows = "nixpkgs";
  };
}
```

Then `id_vgateway.packages.${system}.default`, or `overlays.default`
(`pkgs.id_vgateway`). The repository has no NixOS module: the consumer
declares the units, as
[nixos-dotfiles](https://github.com/Industrial/nixos-dotfiles)'
`features/ai/agent-vm` does.

## Cargo

```sh
cargo install id_vgateway
vgateway --help
```

## Development

[devenv](https://devenv.sh): `devenv shell`, then `check` (fmt, clippy, tests,
packaging) and `check-nix` (the flake's checks). `devenv test` runs both, as CI
does. The tests run the gateway end to end against a mock upstream on loopback
with fake credentials; nothing talks to Anthropic. See [AGENTS.md](AGENTS.md).

## License

MIT
