require "find"

module MCPServer
  module Tools
    SKIP_DIRS = %w[.git .bundle node_modules vendor dist build tmp log coverage].freeze
    MAX_VISITED_FILES = 5_000

    module Files
      module_function

      def collect(dir, recursive:, limit:)
        results = []
        visit = lambda do |current|
          return if results.size >= limit

          entries = begin
            Dir.children(current).sort
          rescue SystemCallError
            []
          end

          entries.each do |name|
            break if results.size >= limit

            full = File.join(current, name)
            if File.directory?(full)
              next if SKIP_DIRS.include?(name)

              results << full if recursive == false
              visit.call(full) if recursive
            else
              results << full
            end
          end
        end
        visit.call(dir)
        results
      end

      def relative(path, root)
        path.delete_prefix("#{root}#{File::SEPARATOR}")
      end
    end

    class FileReadTool < MCP::Tool
      tool_name "file_read"
      title "Read file"
      description "Read a text file inside the allowed roots. Returns numbered-free lines with an optional offset and limit."
      annotations(read_only_hint: true, destructive_hint: false, idempotent_hint: true, open_world_hint: false)
      input_schema(
        properties: {
          path: { type: "string", description: "File path inside the allowed roots" },
          limit: { type: "integer", minimum: 1, maximum: 2000, description: "Maximum lines to return (default 200)" },
          offset: { type: "integer", minimum: 0, description: "Zero-based line offset (default 0)" }
        },
        required: ["path"]
      )

      def self.call(path:, limit: 200, offset: 0, server_context: nil)
        resolved = Safety.resolve_path(path)
        raise ArgumentError, "not a regular file" unless File.file?(resolved)

        start = offset.to_i.negative? ? 0 : offset.to_i
        max = limit.to_i.clamp(1, 2000)
        lines = []
        File.foreach(resolved).with_index do |line, index|
          next if index < start
          break if lines.size >= max

          lines << line
        end

        Safety.text(lines.join)
      rescue ArgumentError => e
        Safety.error(e.message)
      rescue SystemCallError, IOError => e
        Safety.error("could not read file (#{e.class})")
      end
    end

    class FileSearchTool < MCP::Tool
      tool_name "file_search"
      title "Search files"
      description "Search a regular expression across text files inside the allowed roots. Read-only and bounded."
      annotations(read_only_hint: true, destructive_hint: false, idempotent_hint: true, open_world_hint: false)
      input_schema(
        properties: {
          pattern: { type: "string", description: "Ruby regular expression" },
          path: { type: "string", description: "Directory inside the allowed roots (default current directory)" },
          extensions: { type: "string", description: "Comma-separated extensions without dots, e.g. rb,md" }
        },
        required: ["pattern"]
      )

      def self.call(pattern:, path: ".", extensions: nil, server_context: nil)
        raise ArgumentError, "pattern is required" if pattern.to_s.strip.empty?

        regexp = Regexp.new(pattern)
        root = Safety.resolve_path(path)
        raise ArgumentError, "not a directory" unless File.directory?(root)

        wanted = extensions.to_s.split(",").map { |ext| ext.strip.delete_prefix(".") }.reject(&:empty?)
        matches = []

        Files.collect(root, recursive: true, limit: MAX_VISITED_FILES).each do |file|
          break if matches.size >= Safety::MAX_MATCHES
          next if wanted.any? && !wanted.include?(File.extname(file).delete_prefix("."))

          begin
            File.foreach(file).with_index(1) do |line, number|
              next unless line.match?(regexp)

              matches << "#{Files.relative(file, root)}:#{number}:#{line.chomp[0, 300]}"
              break if matches.size >= Safety::MAX_MATCHES
            end
          rescue ArgumentError, IOError, SystemCallError
            next
          end
        end

        Safety.text(matches.empty? ? "No matches found." : matches.join("\n"))
      rescue RegexpError => e
        Safety.error("invalid pattern (#{e.class})")
      rescue ArgumentError => e
        Safety.error(e.message)
      end
    end

    class FileListTool < MCP::Tool
      tool_name "file_list"
      title "List files"
      description "List a directory inside the allowed roots, optionally recursive. Read-only and bounded."
      annotations(read_only_hint: true, destructive_hint: false, idempotent_hint: true, open_world_hint: false)
      input_schema(
        properties: {
          path: { type: "string", description: "Directory inside the allowed roots (default current directory)" },
          recursive: { type: "boolean", description: "Walk subdirectories (default false)" }
        }
      )

      def self.call(path: ".", recursive: false, server_context: nil)
        root = Safety.resolve_path(path)
        raise ArgumentError, "not a directory" unless File.directory?(root)

        if recursive
          entries = Files.collect(root, recursive: true, limit: Safety::MAX_ENTRIES)
                            .map { |file| Files.relative(file, root) }
        else
          entries = begin
            Dir.children(root).sort.map { |name| File.directory?(File.join(root, name)) ? "#{name}/" : name }
          rescue SystemCallError
            []
          end
        end

        Safety.text(entries.empty? ? "(empty)" : entries.join("\n"))
      rescue ArgumentError => e
        Safety.error(e.message)
      end
    end

    def self.file_tools
      [FileReadTool, FileSearchTool, FileListTool]
    end
  end
end
