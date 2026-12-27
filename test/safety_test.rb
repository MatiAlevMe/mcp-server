require_relative "test_helper"

class SafetyTest < Minitest::Test
  include TestSupport

  def test_resolve_path_inside_root
    Dir.mktmpdir do |dir|
      with_roots(dir) do
        File.write(File.join(dir, "a.txt"), "ok")
        assert_equal File.join(dir, "a.txt"), MCPServer::Safety.resolve_path(File.join(dir, "a.txt"))
      end
    end
  end

  def test_resolve_path_rejects_outside_root
    Dir.mktmpdir do |dir|
      with_roots(dir) do
        error = assert_raises(ArgumentError) { MCPServer::Safety.resolve_path("/etc/hosts") }
        assert_match(/outside the allowed roots/, error.message)
      end
    end
  end

  def test_resolve_path_rejects_sibling_prefix
    Dir.mktmpdir do |dir|
      sibling = "#{dir}-evil"
      FileUtils.mkdir_p(sibling)
      File.write(File.join(sibling, "x.txt"), "no")
      with_roots(dir) do
        assert_raises(ArgumentError) { MCPServer::Safety.resolve_path(File.join(sibling, "x.txt")) }
      end
    ensure
      FileUtils.rm_rf(sibling)
    end
  end

  def test_read_only_sql_accepts_reads
    assert MCPServer::Safety.read_only_sql?("SELECT * FROM users")
    assert MCPServer::Safety.read_only_sql?("show tables")
    assert MCPServer::Safety.read_only_sql?("WITH x AS (SELECT 1) SELECT * FROM x;")
  end

  def test_read_only_sql_rejects_writes_and_stacking
    refute MCPServer::Safety.read_only_sql?("UPDATE users SET a = 1")
    refute MCPServer::Safety.read_only_sql?("DELETE FROM users")
    refute MCPServer::Safety.read_only_sql?("SELECT 1; DROP TABLE users")
    refute MCPServer::Safety.read_only_sql?("SELECT * INTO OUTFILE '/tmp/x' FROM users")
    refute MCPServer::Safety.read_only_sql?("")
  end

  def test_read_only_sql_ignores_keywords_inside_comments
    refute MCPServer::Safety.read_only_sql?("/* SELECT */ UPDATE users SET a = 1")
    assert MCPServer::Safety.read_only_sql?("SELECT 1 -- trailing comment")
  end

  def test_truncate_marks_overflow
    text = "a" * 20
    assert_equal text, MCPServer::Safety.truncate(text, limit: 100)
    assert_match(/truncated/, MCPServer::Safety.truncate(text, limit: 10))
  end

  def test_identifier_and_git_ref_guards
    assert MCPServer::Safety.identifier?("users")
    refute MCPServer::Safety.identifier?("users; DROP")
    assert MCPServer::Safety.git_ref?("main")
    assert MCPServer::Safety.git_ref?("HEAD~1")
    refute MCPServer::Safety.git_ref?("--upload-pack=evil")
  end
end
