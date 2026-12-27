require_relative "test_helper"

class FileToolsTest < Minitest::Test
  include TestSupport

  def setup
    @dir = Dir.mktmpdir
    FileUtils.mkdir_p(File.join(@dir, "lib"))
    File.write(File.join(@dir, "lib", "app.rb"), "class App\n  def call\n    :ok\n  end\nend\n")
    File.write(File.join(@dir, "notes.md"), "# Notes\nTODO: read\n")
  end

  def teardown
    FileUtils.rm_rf(@dir)
  end

  def test_read_returns_lines_with_limit
    with_roots(@dir) do
      response = MCPServer::Tools::FileReadTool.call(path: File.join(@dir, "lib", "app.rb"), limit: 2)
      assert_equal "class App\n  def call\n", text_of(response)
      refute error?(response)
    end
  end

  def test_read_rejects_path_outside_roots
    with_roots(@dir) do
      response = MCPServer::Tools::FileReadTool.call(path: "/etc/hosts")
      assert error?(response)
    end
  end

  def test_search_finds_matches_and_filters_extensions
    with_roots(@dir) do
      all = MCPServer::Tools::FileSearchTool.call(pattern: "TODO", path: @dir)
      assert_match(/notes\.md:2/, text_of(all))

      only_rb = MCPServer::Tools::FileSearchTool.call(pattern: "TODO", path: @dir, extensions: "rb")
      refute error?(only_rb)
      assert_equal "No matches found.", text_of(only_rb)
    end
  end

  def test_search_rejects_invalid_regexp
    with_roots(@dir) do
      response = MCPServer::Tools::FileSearchTool.call(pattern: "(", path: @dir)
      assert error?(response)
    end
  end

  def test_list_non_recursive_and_recursive
    with_roots(@dir) do
      flat = MCPServer::Tools::FileListTool.call(path: @dir)
      assert_includes text_of(flat), "lib/"
      assert_includes text_of(flat), "notes.md"

      nested = MCPServer::Tools::FileListTool.call(path: @dir, recursive: true)
      assert_includes text_of(nested), File.join("lib", "app.rb")
    end
  end
end
