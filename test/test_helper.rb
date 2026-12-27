$LOAD_PATH.unshift File.expand_path("../lib", __dir__)

require "minitest/autorun"
require "tmpdir"
require "fileutils"
require "open3"

require "mcp"
require "mcp_server"

module TestSupport
  def with_roots(*dirs)
    previous = ENV["MCP_FILE_ROOTS"]
    ENV["MCP_FILE_ROOTS"] = dirs.join(File::PATH_SEPARATOR)
    yield
  ensure
    ENV["MCP_FILE_ROOTS"] = previous
  end

  def text_of(response)
    response.content.first.fetch(:text)
  end

  def error?(response)
    text_of(response).start_with?("Error:")
  end

  def with_env(values)
    previous = values.keys.to_h { |key| [key, ENV[key]] }
    values.each { |key, value| ENV[key] = value }
    yield
  ensure
    previous.each { |key, value| ENV[key] = value }
  end

  def init_repo(dir)
    run = lambda do |*args|
      out, err, status = Open3.capture3(
        { "GIT_AUTHOR_NAME" => "Test", "GIT_AUTHOR_EMAIL" => "test@example.com",
          "GIT_COMMITTER_NAME" => "Test", "GIT_COMMITTER_EMAIL" => "test@example.com" },
        "git", *args, chdir: dir
      )
      raise "git #{args.join(' ')} failed: #{err}" unless status.success?
      out
    end

    run.call("init", "--quiet")
    File.write(File.join(dir, "hello.rb"), "puts :hello\n")
    run.call("add", "hello.rb")
    run.call("commit", "--quiet", "-m", "initial commit")
  end
end
