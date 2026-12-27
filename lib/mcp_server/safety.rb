module MCPServer
  # Shared guards: filesystem roots, read-only SQL and output limits.
  #
  # Every guard is conservative on purpose: a false rejection is preferable to
  # allowing a tool to read outside its roots or to modify the database.
  module Safety
    MAX_OUTPUT_BYTES = 64 * 1024
    MAX_MATCHES = 200
    MAX_ENTRIES = 500

    READ_ONLY_SQL = /\A\s*(SELECT|SHOW|DESCRIBE|EXPLAIN|WITH)\b/i
    FORBIDDEN_SQL = /\b(INSERT|UPDATE|DELETE|REPLACE|DROP|ALTER|CREATE|TRUNCATE|GRANT|REVOKE|CALL|LOAD|HANDLER|LOCK|UNLOCK|SET|USE|OUTFILE|DUMPFILE)\b/i

    module_function

    def truncate(text, limit: MAX_OUTPUT_BYTES)
      return "" if text.nil?

      text = text.to_s
      return text if text.bytesize <= limit

      "#{text.byteslice(0, limit)}\n\n[output truncated to #{limit} bytes]"
    end

    # Directories a tool may read. Defaults to the process working directory.
    def roots
      raw = ENV["MCP_FILE_ROOTS"].to_s.strip
      list = raw.empty? ? [Dir.pwd] : raw.split(File::PATH_SEPARATOR)
      list.reject { |entry| entry.to_s.strip.empty? }
          .map { |entry| File.expand_path(entry) }
          .uniq
    end

    # Resolves a path and refuses anything outside the roots.
    def resolve_path(path, must_exist: true)
      raise ArgumentError, "path is required" if path.nil? || path.to_s.strip.empty?

      expanded = File.expand_path(path.to_s, Dir.pwd)
      allowed = roots.any? do |root|
        expanded == root || expanded.start_with?("#{root}#{File::SEPARATOR}")
      end
      raise ArgumentError, "path is outside the allowed roots" unless allowed
      raise ArgumentError, "path does not exist" if must_exist && !File.exist?(expanded)

      expanded
    end

    # Removes line and block comments so keywords inside them cannot hide.
    def strip_sql_comments(query)
      query.to_s
           .gsub(%r{/\*.*?\*/}m, " ")
           .gsub(/--[^\n]*/, " ")
           .gsub(/#[^\n]*/, " ")
    end

    # Accepts a single read-only statement. Rejects stacked statements,
    # writable statements and format/file side effects.
    def read_only_sql?(query)
      body = strip_sql_comments(query).strip
      return false if body.empty?

      body = body.sub(/;\s*\z/, "")
      return false if body.include?(";")
      return false unless body.match?(READ_ONLY_SQL)
      return false if body.match?(FORBIDDEN_SQL)

      true
    end

    # Table names are interpolated only after this check.
    def identifier?(name)
      name.to_s.match?(/\A[A-Za-z0-9_$]{1,64}\z/)
    end

    # Git refs reach git as argv, but a leading dash would be parsed as a flag.
    def git_ref?(ref)
      ref.to_s.match?(/\A[A-Za-z0-9._\/~^@{}-]{1,120}\z/) && !ref.to_s.start_with?("-")
    end

    def error(message)
      MCP::Tool::Response.new([{ type: "text", text: "Error: #{message}" }], error: true)
    end

    def text(body)
      MCP::Tool::Response.new([{ type: "text", text: truncate(body) }])
    end
  end
end
