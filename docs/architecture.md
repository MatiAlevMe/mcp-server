# MCP Server Architecture

This repository keeps one reference implementation, in Ruby, on `main`. It uses the official
[Ruby SDK](https://ruby.sdk.modelcontextprotocol.io/) (`mcp`, 1.x) and speaks the stdio transport.

## Scope

- One language only. A second implementation is added only when a real requirement proves it, and
  never as a branch per language: `main` must always contain working code.
- stdio only. `StreamableHTTPTransport` exists in the SDK but is not shipped here; exposing an HTTP
  endpoint needs its own design for authorization, host/origin checks and deployment.
- Read-only tools. Nothing in this server writes to disk, Git history or the database.

## Layers

| Layer | Responsibility | Location |
|---|---|---|
| Entry point | Load configuration, log to stderr, open stdio | `bin/mcp_server.rb` |
| Server assembly | Choose tools from environment flags | `lib/mcp_server/server.rb` |
| Guards | Root allowlist, SQL validation, truncation | `lib/mcp_server/safety.rb` |
| Tools | One `MCP::Tool` subclass per capability | `lib/mcp_server/tools/` |

## Tool contract (SDK 1.x)

Each tool subclasses `MCP::Tool`, declares `tool_name`, `description`, `annotations` and
`input_schema`, and implements `self.call(**arguments, server_context:)`. Results are built with
`MCP::Tool::Response.new([{ type: "text", text: ... }])`; tool execution errors use
`error: true`, which becomes `isError` in the response so the model can correct itself.

Argument keys arrive as symbols at every level. Nested objects must be read with symbol keys.

## Security rules

1. Resolve every path with `Safety.resolve_path` before use; it compares against `MCP_FILE_ROOTS`
   with a separator boundary so `/data/app` does not authorize `/data/app-evil`.
2. Never build a shell string. Git runs with `Open3.capture3("git", *args)`; file search and listing
   are plain Ruby.
3. Reject Git refs that start with `-`; pass `--` before paths.
4. Accept one read-only SQL statement. Strip comments, reject `;` inside the body, require a read
   verb and reject write keywords.
5. Interpolate identifiers only after `Safety.identifier?`.
6. Connect to MySQL only when `ENABLE_MYSQL=true`.
7. Write logs to `stderr`; `stdout` carries JSON-RPC.
8. Truncate output and bound result counts.

These guards reduce accidental damage; they are not a sandbox. Use a dedicated read-only database
user and the smallest possible file roots.

## Configuration

| Variable | Default | Meaning |
|---|---|---|
| `MCP_SERVER_NAME` | `personal-mcp` | Server name |
| `MCP_SERVER_VERSION` | `1.0.0` | Server version |
| `MCP_FILE_ROOTS` | working directory | Allowed read roots, separated by the OS path separator |
| `ENABLE_GIT` | `false` | Load Git tools |
| `ENABLE_MYSQL` | `false` | Load database tools |
| `DB_HOST`, `DB_PORT`, `DB_USER`, `DB_PASSWORD`, `DB_NAME` | see `.env.example` | MySQL connection |

## Testing

`bundle exec rake test` runs Minitest against temporary directories and a local Git repository.
Coverage: root allowlisting, sibling-prefix rejection, SQL guards (including comments and stacked
statements), invalid regexps, Git option injection, tool assembly and the two database guards that
run before any connection.

Manual smoke test over stdio:

```bash
printf '%s\n' \
  '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-11-25","capabilities":{},"clientInfo":{"name":"smoke","version":"0"}}}' \
  '{"jsonrpc":"2.0","id":2,"method":"tools/list"}' |
  MCP_FILE_ROOTS="$PWD" bundle exec ruby bin/mcp_server.rb
```

## What is deliberately absent

- No HTTP transport, authentication layer or multi-tenant handling.
- No write tools (no file edit, no SQL writes, no Git mutations).
- No language variants or generated scaffolding.
- No custom event store or session management.
