module MCPServer
  module Server
    module_function

    def enabled?(flag)
      ENV[flag].to_s.casecmp("true").zero?
    end

    def tool_classes
      tools = Tools.file_tools.dup
      tools.concat(Tools.git_tools) if enabled?("ENABLE_GIT")

      if enabled?("ENABLE_MYSQL")
        require_relative "tools/mysql_tools"
        tools.concat(Tools.mysql_tools)
      end

      tools
    end

    def build
      MCP::Server.new(
        name: ENV.fetch("MCP_SERVER_NAME", "personal-mcp"),
        version: ENV.fetch("MCP_SERVER_VERSION", "1.0.0"),
        instructions: "Local read-only tools for files and Git. Database tools are read-only and only " \
                      "loaded when ENABLE_MYSQL=true. Paths are limited to MCP_FILE_ROOTS.",
        tools: tool_classes
      )
    end
  end
end
