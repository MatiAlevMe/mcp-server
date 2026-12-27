#!/usr/bin/env ruby

$stdout.sync = true

require "bundler/setup"
require "dotenv"

Dotenv.load(File.expand_path("../.env", __dir__))

require "mcp"
require_relative "../lib/mcp_server"

name = ENV.fetch("MCP_SERVER_NAME", "personal-mcp")
tools = MCPServer::Server.tool_classes.map { |klass| klass.name.split("::").last }
warn "[mcp-server] #{name} · tools: #{tools.join(", ")}"
warn "[mcp-server] roots: #{MCPServer::Safety.roots.join(File::PATH_SEPARATOR)}"

transport = MCP::Server::Transports::StdioTransport.new(MCPServer::Server.build)
transport.open
