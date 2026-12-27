require "open3"

module MCPServer
  module Tools
    module GitRunner
      module_function

      def run(*args)
        stdout, stderr, status = Open3.capture3("git", *args.map(&:to_s), chdir: Dir.pwd)
        [stdout, stderr, status.success?]
      rescue SystemCallError => e
        ["", e.message, false]
      end
    end

    class GitLogTool < MCP::Tool
      tool_name "git_log"
      title "Git log"
      description "Show recent commits of the current repository. Read-only."
      annotations(read_only_hint: true, destructive_hint: false, idempotent_hint: true, open_world_hint: false)
      input_schema(
        properties: {
          count: { type: "integer", minimum: 1, maximum: 100, description: "Commits to show (default 10)" }
        }
      )

      def self.call(count: 10, server_context: nil)
        stdout, stderr, ok = GitRunner.run("log", "--pretty=format:%h %s (%an)", "-n", count.to_i.clamp(1, 100))
        ok ? Safety.text(stdout) : Safety.error(stderr.strip)
      end
    end

    class GitDiffTool < MCP::Tool
      tool_name "git_diff"
      title "Git diff"
      description "Show working tree or staged changes. Read-only."
      annotations(read_only_hint: true, destructive_hint: false, idempotent_hint: true, open_world_hint: false)
      input_schema(
        properties: {
          staged: { type: "boolean", description: "Show staged changes" },
          summary: { type: "boolean", description: "Show only the diffstat" },
          file: { type: "string", description: "Limit to a path inside the allowed roots" }
        }
      )

      def self.call(staged: false, summary: false, file: nil, server_context: nil)
        args = ["diff"]
        args << "--cached" if staged
        args << "--stat" if summary
        if file
          args << "--" << Safety.resolve_path(file, must_exist: false)
        end

        stdout, stderr, ok = GitRunner.run(*args)
        return Safety.error(stderr.strip) unless ok
        return Safety.text(staged ? "No staged changes." : "No unstaged changes.") if stdout.empty?

        Safety.text(stdout)
      rescue ArgumentError => e
        Safety.error(e.message)
      end
    end

    class GitShowTool < MCP::Tool
      tool_name "git_show"
      title "Git show"
      description "Show a commit, optionally limited to one path. Read-only."
      annotations(read_only_hint: true, destructive_hint: false, idempotent_hint: true, open_world_hint: false)
      input_schema(
        properties: {
          commit: { type: "string", description: "Commit hash or reference" },
          file: { type: "string", description: "Limit to a path inside the allowed roots" }
        },
        required: ["commit"]
      )

      def self.call(commit:, file: nil, server_context: nil)
        raise ArgumentError, "invalid commit reference" unless Safety.git_ref?(commit)

        args = ["show", commit, "--"]
        args << Safety.resolve_path(file, must_exist: false) if file

        stdout, stderr, ok = GitRunner.run(*args)
        ok ? Safety.text(stdout) : Safety.error(stderr.strip)
      rescue ArgumentError => e
        Safety.error(e.message)
      end
    end

    class GitBranchesTool < MCP::Tool
      tool_name "git_branches"
      title "Git branches"
      description "List local branches. Read-only."
      annotations(read_only_hint: true, destructive_hint: false, idempotent_hint: true, open_world_hint: false)

      def self.call(server_context: nil)
        stdout, stderr, ok = GitRunner.run("branch", "--no-color")
        ok ? Safety.text(stdout) : Safety.error(stderr.strip)
      end
    end

    class GitFilesTool < MCP::Tool
      tool_name "git_files"
      title "Git files"
      description "List tracked files, optionally filtered by a relative path and a glob. Read-only."
      annotations(read_only_hint: true, destructive_hint: false, idempotent_hint: true, open_world_hint: false)
      input_schema(
        properties: {
          path: { type: "string", description: "Relative directory to limit the listing" },
          pattern: { type: "string", description: "Glob pattern, e.g. 'lib/**/*.rb'" }
        }
      )

      def self.call(path: nil, pattern: nil, server_context: nil)
        args = ["ls-files", "--", pattern || path || "."]
        stdout, stderr, ok = GitRunner.run(*args)
        ok ? Safety.text(stdout) : Safety.error(stderr.strip)
      end
    end

    class GitSearchTool < MCP::Tool
      tool_name "git_search"
      title "Git search"
      description "Search tracked files with git grep. Read-only."
      annotations(read_only_hint: true, destructive_hint: false, idempotent_hint: true, open_world_hint: false)
      input_schema(
        properties: {
          pattern: { type: "string", description: "Regular expression" },
          path: { type: "string", description: "Relative path to limit the search" }
        },
        required: ["pattern"]
      )

      def self.call(pattern:, path: nil, server_context: nil)
        raise ArgumentError, "pattern is required" if pattern.to_s.empty?

        args = ["grep", "-n", "-I", "-e", pattern, "--", path || "."]
        stdout, stderr, ok = GitRunner.run(*args)
        return Safety.text("No matches found.") if !ok && stdout.empty? && stderr.strip.empty?

        ok ? Safety.text(stdout) : Safety.error(stderr.strip)
      rescue ArgumentError => e
        Safety.error(e.message)
      end
    end

    class GitBlameTool < MCP::Tool
      tool_name "git_blame"
      title "Git blame"
      description "Show line authorship for one file. Read-only."
      annotations(read_only_hint: true, destructive_hint: false, idempotent_hint: true, open_world_hint: false)
      input_schema(
        properties: {
          file: { type: "string", description: "File inside the allowed roots" },
          line: { type: "integer", minimum: 1, description: "Single line number" }
        },
        required: ["file"]
      )

      def self.call(file:, line: nil, server_context: nil)
        resolved = Safety.resolve_path(file)
        raise ArgumentError, "not a regular file" unless File.file?(resolved)

        args = ["blame"]
        args << "-L" << "#{line.to_i},#{line.to_i}" if line
        args << "--" << Files.relative(resolved, Dir.pwd)

        stdout, stderr, ok = GitRunner.run(*args)
        ok ? Safety.text(stdout) : Safety.error(stderr.strip)
      rescue ArgumentError => e
        Safety.error(e.message)
      end
    end

    def self.git_tools
      [GitLogTool, GitDiffTool, GitShowTool, GitBranchesTool, GitFilesTool, GitSearchTool, GitBlameTool]
    end
  end
end
