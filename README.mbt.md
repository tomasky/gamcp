# gamcp

Google Analytics MCP server written in MoonBit. It provides the read and write
tools of
[googleanalytics/google-analytics-mcp](https://github.com/googleanalytics/google-analytics-mcp)
over stdio or Streamable HTTP.

## Install and run

### npm

```sh
npx -y @tomasko/gamcp --allow-write
```

The first run downloads the prebuilt binary for the current platform into the
user cache directory.

### Prebuilt binaries

GitHub Releases provides:

- `gamcp-linux-x86_64` (statically linked, musl, runs on any distribution)
- `gamcp-linux-aarch64` (statically linked, musl)
- `gamcp-darwin-aarch64`
- A `.sha256` file for each binary

### Build from source

Requires the MoonBit toolchain:

```sh
moon update
moon build --target native --release
./_build/native/release/build/cmd/gamcp/gamcp.exe --help
```

Linux static build script (requires `musl-tools`, `perl`, `curl`):

```sh
GAMCP_OPENSSL_SHA256=967311f84955316969bdb1d8d4b983718ef42338639c621ec4c34fddef355e99 \
  ./scripts/build-linux-static.sh dist/gamcp-linux-x86_64
```

The script builds OpenSSL for musl, links it statically, and points
`dlopen`/`dlsym` at the OpenSSL symbols inside the binary. The CI
`static-linux` job and the `Release` workflow use this script.

## Command line

```text
gamcp [--allow-write] [--transport stdio|http] [--host HOST] [--port PORT]
```

- `--allow-write`: enable the write tools (create annotations, custom
  dimensions, key events). Off by default. Can also be set with the
  `ANALYTICS_MCP_ALLOW_WRITE` environment variable.
- `--transport`: `stdio` (default) or `http` (Streamable HTTP).
- `--host`: host to bind with `--transport http` (default: `127.0.0.1`).
- `--port`: port to bind with `--transport http` (default: `PORT` or `8000`).
- `--stateless-http`: accepted for compatibility; HTTP mode is always
  stateless.
- `--help`: show help.

### Streamable HTTP

Start the server with:

```sh
gamcp --transport http --host 127.0.0.1 --port 8000
```

The MCP endpoint is `http://127.0.0.1:8000/mcp`.

- `POST /mcp` accepts one JSON-RPC message or a batch. Requests get a JSON-RPC
  response with `Content-Type: application/json`. Notifications get HTTP 202.
- The server is stateless. It does not issue session ids and does not open
  server-to-client SSE streams. `GET /mcp` returns HTTP 405.
- The server uses the credentials configured on the host (see below). It has no
  built-in authentication. Keep the default loopback bind, or put your own
  authentication in front of it before exposing it to a network.

## Credentials

Access tokens are resolved in this order:

1. `GOOGLE_ACCESS_TOKEN`: a Google OAuth access token.
2. `GOOGLE_APPLICATION_CREDENTIALS`: path to a credentials JSON file. If unset,
   the server uses the default ADC file
   `~/.config/gcloud/application_default_credentials.json`.
   - `"type": "authorized_user"` (created by
     `gcloud auth application-default login`): the refresh token is exchanged
     for an access token.
   - `"type": "service_account"`: a signed RS256 JWT assertion is exchanged for
     an access token. Read-only mode requests
     `https://www.googleapis.com/auth/analytics.readonly`; `--allow-write` also
     requests `https://www.googleapis.com/auth/analytics.edit`.
3. Optional `GOOGLE_CLOUD_PROJECT`: sent as the `x-goog-user-project` header.

Access tokens from credentials files are cached and refreshed before expiry.
Network calls time out after 10 seconds for the token endpoint and 20 seconds
for the Analytics API. Error messages include the host name and the underlying
network or TLS error.

To reach Google through a proxy, set `HTTPS_PROXY` (or `ALL_PROXY`) to an
`http://` or `https://` proxy URL, with optional `user:pass@` credentials.
`NO_PROXY` takes a comma-separated list of host names to bypass.

## MCP client configuration

Stdio:

```json
{
  "mcpServers": {
    "analytics-mcp": {
      "command": "npx",
      "args": ["-y", "@tomasko/gamcp"],
      "env": {
        "GOOGLE_APPLICATION_CREDENTIALS": "PATH_TO_CREDENTIALS_JSON"
      }
    }
  }
}
```

You can use `GOOGLE_ACCESS_TOKEN` instead of a credentials file. Add
`--allow-write` to `args` to enable write tools.

Streamable HTTP:

```json
{
  "mcpServers": {
    "analytics-mcp": {
      "url": "http://127.0.0.1:8000/mcp"
    }
  }
}
```

## Tools

Read-only tools (enabled by default, 10):

- `get_account_summaries`
- `list_google_ads_links`
- `get_property_details`
- `list_property_annotations`
- `list_key_events`
- `get_custom_dimensions_and_metrics`
- `run_report`
- `run_realtime_report`
- `run_funnel_report`
- `run_conversions_report`

Write tools (require `--allow-write`, 3):

- `create_property_annotation`
- `create_custom_dimension`
- `create_key_event`

## Differences from the original

- Streamable HTTP mode is stateless only. Multi-tenant per-request OAuth and
  the built-in MCP OAuth 2.1 authorization server are not implemented.
- Tool names, arguments, and results match the original. JSON whitespace
  formatting is not byte-for-byte identical.

## Development

```sh
moon check --target native --deny-warn
moon test --target native
moon info && moon fmt
cd npmjs && node --test
```
