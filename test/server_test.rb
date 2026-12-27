require "json"

require_relative "test_helper"
require_relative "../lib/mcp_server/tools/mysql_tools"

class ServerTest < Minitest::Test
  include TestSupport

  def test_file_tools_only_by_default
    with_env("ENABLE_GIT" => nil, "ENABLE_MYSQL" => nil) do
      names = MCPServer::Server.tool_classes.map { |klass| klass.name.split("::").last }
      assert_equal %w[FileReadTool FileSearchTool FileListTool], names
    end
  end

  def test_git_tools_enabled
    with_env("ENABLE_GIT" => "true", "ENABLE_MYSQL" => nil) do
      assert_includes MCPServer::Server.tool_classes, MCPServer::Tools::GitLogTool
    end
  end

  def test_build_returns_server
    with_env("ENABLE_GIT" => "false", "ENABLE_MYSQL" => "false") do
      server = MCPServer::Server.build
      refute_nil server
    end
  end
end

class QueryGuardTest < Minitest::Test
  include TestSupport

  def test_query_rejects_writes_without_connecting
    response = MCPServer::Tools::QueryTool.call(query: "DELETE FROM users")
    assert error?(response)
    assert_match(/read-only/, text_of(response))
  end

  def test_describe_requires_identifier
    response = MCPServer::Tools::DescribeTableTool.call(table: "users; DROP TABLE x")
    assert error?(response)
  end
end
