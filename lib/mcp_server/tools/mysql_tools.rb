require "json"

module MCPServer
  module Tools
    module Database
      module_function

      def client
        @client ||= begin
          require "mysql2"

          database = ENV["DB_NAME"].to_s
          raise ArgumentError, "DB_NAME is required when ENABLE_MYSQL=true" if database.empty?

          Mysql2::Client.new(
            host: ENV.fetch("DB_HOST", "127.0.0.1"),
            port: ENV.fetch("DB_PORT", "3306").to_i,
            username: ENV.fetch("DB_USER", "root"),
            password: ENV["DB_PASSWORD"].to_s,
            database: database,
            encoding: "utf8mb4"
          )
        end
      end

      def close
        @client&.close
        @client = nil
      end
    end

    class QueryTool < MCP::Tool
      tool_name "db_query"
      title "Read-only SQL query"
      description "Run a single read-only statement (SELECT, SHOW, DESCRIBE, EXPLAIN, WITH). Writes are rejected before execution."
      annotations(read_only_hint: true, destructive_hint: false, idempotent_hint: true, open_world_hint: false)
      input_schema(
        properties: {
          query: { type: "string", description: "Read-only SQL statement" }
        },
        required: ["query"]
      )

      def self.call(query:, server_context: nil)
        raise ArgumentError, "only a single read-only statement is allowed" unless Safety.read_only_sql?(query)

        rows = Database.client.query(query).first(500)
        Safety.text(JSON.pretty_generate(rows))
      rescue ArgumentError => e
        Safety.error(e.message)
      rescue StandardError => e
        Safety.error("query failed (#{e.class})")
      end
    end

    class ListTablesTool < MCP::Tool
      tool_name "db_list_tables"
      title "List tables"
      description "List tables in the current database. Read-only."
      annotations(read_only_hint: true, destructive_hint: false, idempotent_hint: true, open_world_hint: false)

      def self.call(server_context: nil)
        rows = Database.client.query("SHOW TABLES").map { |row| row.values.first }
        Safety.text(JSON.pretty_generate(rows))
      rescue StandardError => e
        Safety.error("could not list tables (#{e.class})")
      end
    end

    class DescribeTableTool < MCP::Tool
      tool_name "db_describe_table"
      title "Describe table"
      description "Describe the columns of one table. Read-only."
      annotations(read_only_hint: true, destructive_hint: false, idempotent_hint: true, open_world_hint: false)
      input_schema(
        properties: { table: { type: "string", description: "Table name" } },
        required: ["table"]
      )

      def self.call(table:, server_context: nil)
        raise ArgumentError, "invalid table name" unless Safety.identifier?(table)

        rows = Database.client.query("DESCRIBE `#{table}`").to_a
        Safety.text(JSON.pretty_generate(rows))
      rescue ArgumentError => e
        Safety.error(e.message)
      rescue StandardError => e
        Safety.error("could not describe table (#{e.class})")
      end
    end

    class SchemaInfoTool < MCP::Tool
      tool_name "db_schema_info"
      title "Schema overview"
      description "List columns for every table in the current database. Read-only."
      annotations(read_only_hint: true, destructive_hint: false, idempotent_hint: true, open_world_hint: false)

      def self.call(server_context: nil)
        rows = Database.client.query(<<~SQL).to_a
          SELECT table_name, column_name, data_type, is_nullable, column_default, column_key
          FROM information_schema.columns
          WHERE table_schema = DATABASE()
          ORDER BY table_name, ordinal_position
        SQL
        Safety.text(JSON.pretty_generate(rows))
      rescue StandardError => e
        Safety.error("could not read schema (#{e.class})")
      end
    end

    def self.mysql_tools
      [QueryTool, ListTablesTool, DescribeTableTool, SchemaInfoTool]
    end
  end
end
