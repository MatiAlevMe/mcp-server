require_relative "test_helper"
require_relative "../lib/mcp_server/tools/mysql_tools"

# Runs only against a real MySQL instance. The regular suite skips it so that
# `bundle exec rake test` keeps working without a database.
#
#   MYSQL_INTEGRATION=1 DB_HOST=127.0.0.1 DB_USER=root DB_PASSWORD=... \
#     DB_NAME=mcp_test bundle exec rake test
class MysqlIntegrationTest < Minitest::Test
  include TestSupport

  TABLE = "ci_probe".freeze

  def setup
    skip "set MYSQL_INTEGRATION=1 and DB_* to run against a real MySQL" unless ENV["MYSQL_INTEGRATION"] == "1"

    client.query("DROP TABLE IF EXISTS #{TABLE}")
    client.query("CREATE TABLE #{TABLE} (id INT PRIMARY KEY, note VARCHAR(32))")
    client.query("INSERT INTO #{TABLE} (id, note) VALUES (1, 'alpha')")
  end

  def teardown
    MCPServer::Tools::Database.close
    @client&.close
    @client = nil
  end

  def test_query_returns_rows
    response = MCPServer::Tools::QueryTool.call(query: "SELECT id, note FROM #{TABLE}")

    refute error?(response), text_of(response)
    assert_match(/"note": "alpha"/, text_of(response))
  end

  def test_query_rejects_writes
    response = MCPServer::Tools::QueryTool.call(query: "UPDATE #{TABLE} SET note = 'beta'")

    assert error?(response)
    assert_match(/read-only/, text_of(response))
    assert_equal 0, client.query("SELECT COUNT(*) AS total FROM #{TABLE} WHERE note = 'beta'").first["total"]
  end

  def test_list_and_describe_expose_the_table
    tables = MCPServer::Tools::ListTablesTool.call
    refute error?(tables), text_of(tables)
    assert_includes JSON.parse(text_of(tables)), TABLE

    described = MCPServer::Tools::DescribeTableTool.call(table: TABLE)
    refute error?(described), text_of(described)
    assert_match(/"Field": "note"/, text_of(described))

    schema = MCPServer::Tools::SchemaInfoTool.call
    refute error?(schema), text_of(schema)
    assert_match(/"column_name": "note"/i, text_of(schema))
  end

  private

  def client
    @client ||= begin
      require "mysql2"

      Mysql2::Client.new(
        host: ENV.fetch("DB_HOST", "127.0.0.1"),
        port: ENV.fetch("DB_PORT", "3306").to_i,
        username: ENV.fetch("DB_USER", "root"),
        password: ENV["DB_PASSWORD"].to_s,
        database: ENV.fetch("DB_NAME", "mcp_test"),
        encoding: "utf8mb4"
      )
    end
  end
end
