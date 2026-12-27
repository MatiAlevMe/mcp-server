require_relative "test_helper"

class GitToolsTest < Minitest::Test
  include TestSupport

  def setup
    @dir = Dir.mktmpdir
    init_repo(@dir)
  end

  def teardown
    FileUtils.rm_rf(@dir)
  end

  def in_repo(&block)
    Dir.chdir(@dir) { with_roots(@dir, &block) }
  end

  def test_log_returns_commit
    in_repo do
      response = MCPServer::Tools::GitLogTool.call(count: 5)
      refute error?(response)
      assert_includes text_of(response), "initial commit"
    end
  end

  def test_branches_and_files
    in_repo do
      branches = MCPServer::Tools::GitBranchesTool.call
      refute error?(branches)

      files = MCPServer::Tools::GitFilesTool.call
      refute error?(files)
      assert_includes text_of(files), "hello.rb"
    end
  end

  def test_show_rejects_option_injection
    in_repo do
      response = MCPServer::Tools::GitShowTool.call(commit: "--upload-pack=evil")
      assert error?(response)
    end
  end

  def test_show_accepts_valid_ref
    in_repo do
      response = MCPServer::Tools::GitShowTool.call(commit: "HEAD")
      refute error?(response)
      assert_includes text_of(response), "hello.rb"
    end
  end

  def test_diff_limits_to_allowed_path
    in_repo do
      File.write(File.join(@dir, "hello.rb"), "puts :changed\n")
      response = MCPServer::Tools::GitDiffTool.call(file: File.join(@dir, "hello.rb"))
      refute error?(response)
      assert_includes text_of(response), ":changed"
    end
  end

  def test_blame_requires_allowed_file
    in_repo do
      response = MCPServer::Tools::GitBlameTool.call(file: "/etc/hosts")
      assert error?(response)
    end
  end
end
