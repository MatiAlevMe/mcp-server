# MCP Server Template (Ruby)

A small, read-only MCP server built on the official Ruby SDK (`mcp`, 1.x). It exposes local
filesystem, Git and optional read-only MySQL tools to any MCP client, including OpenCode.

The implementation lives on `main`. The old `ruby` branch was removed; its history remains reachable
through commit `a82392e` and is no longer
maintained.

## Tools

| Tool | Enabled by | Purpose |
|---|---|---|
| `file_read` | always | Read a text file inside the allowed roots |
| `file_search` | always | Search a regular expression across allowed files |
| `file_list` | always | List a directory, optionally recursive |
| `git_log` | `ENABLE_GIT=true` | Recent commits |
| `git_diff` | `ENABLE_GIT=true` | Working tree or staged diff |
| `git_show` | `ENABLE_GIT=true` | Show a commit |
| `git_branches` | `ENABLE_GIT=true` | Local branches |
| `git_files` | `ENABLE_GIT=true` | Tracked files |
| `git_search` | `ENABLE_GIT=true` | `git grep` over tracked files |
| `git_blame` | `ENABLE_GIT=true` | Line authorship |
| `db_query` | `ENABLE_MYSQL=true` | Single read-only SQL statement |
| `db_list_tables` | `ENABLE_MYSQL=true` | List tables |
| `db_describe_table` | `ENABLE_MYSQL=true` | Describe a table |
| `db_schema_info` | `ENABLE_MYSQL=true` | Columns of every table |

## Safety model

- **Filesystem allowlist.** `MCP_FILE_ROOTS` defines the directories tools may read; anything
  outside them is rejected, including sibling paths that share a prefix. Empty means the process
  working directory.
- **No shell interpolation.** File search and listing are implemented in Ruby; Git runs through
  `Open3.capture3` with an argument array, never a shell string.
- **Read-only Git.** Only inspection commands are exposed. Refs that start with `-` are rejected.
- **Read-only SQL.** Only a single `SELECT`, `SHOW`, `DESCRIBE`, `EXPLAIN` or `WITH` statement is
  accepted. Stacked statements and write keywords are rejected before connecting.
- **Conservative refusal.** A query containing a write keyword inside a string is refused; that is
  intentional.
- **Bounded output.** Responses are truncated at 64 KiB; searches stop at 200 matches and listings
  at 500 entries.
- **Optional database.** No MySQL connection is attempted unless `ENABLE_MYSQL=true`.
- **stderr only.** Logs never write to stdout, which carries JSON-RPC.

A read-only tool is not a sandbox: paths inside the allowed roots remain readable, so point
`MCP_FILE_ROOTS` at the smallest directory you need.

## Requirements

- Ruby 3.1 or newer
- Bundler
- `git` for the Git tools
- A MySQL client library only if you enable the database tools

## Setup

```bash
bundle install
cp .env.example .env
```

Edit `.env` with your roots and optional database connection. Then run:

```bash
bundle exec ruby bin/mcp_server.rb
```

The process waits for JSON-RPC on stdio.

## OpenCode

Copy `opencode.json.example` into the project configuration and adjust the absolute paths:

```jsonc
{
  "$schema": "https://opencode.ai/config.json",
  "mcp": {
    "servers": {
      "local-tools": {
        "type": "local",
        "command": ["bundle", "exec", "ruby", "/absolute/path/to/mcp-server/bin/mcp_server.rb"],
        "cwd": "/absolute/path/to/mcp-server",
        "environment": {
          "ENABLE_GIT": "true",
          "MCP_FILE_ROOTS": "/absolute/path/to/projects"
        },
        "disabled": true
      }
    }
  }
}
```

Set `"disabled": true` until you have reviewed the roots and enabled only the tools you need.
Check the connection with `opencode mcp list`.

## Tests

```bash
bundle exec rake test
```

The suite covers path allowlisting, SQL guards, file tools, Git tools and server assembly. It needs
no database and uses temporary directories.

## Limits

- Single reference implementation: no Python, Node or Go variants.
- stdio transport only; no HTTP server is shipped.
- Not a sandbox: tools inherit the permissions of the user running the server.
- Database tools are read-only by statement inspection, not by server-side grants; use a
  read-only database user as a second layer.

## License

MIT. See [`LICENSE`](LICENSE).
