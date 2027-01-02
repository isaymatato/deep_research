# frozen_string_literal: true

require "fileutils"
require "tmpdir"
require "test_helper"

class PromptsTest < DeepResearchTestCase
  def setup
    super
    DeepResearch::Prompts.reset!
  end

  def test_renders_shipped_prompts_and_shared_partials
    scope = DeepResearch::Prompts.render("stages/scope")
    plan = DeepResearch::Prompts.render("stages/plan")

    assert_includes scope, "Ground every claim in source text."
    assert_includes scope, "Rewrite the user's question into a"
    assert_includes plan, "Ground every claim in source text."
    assert_includes plan, "initial_queries: 2-4 distinct search queries"
  end

  def test_static_prompts_are_memoized
    first = DeepResearch::Prompts.static("stages/scope")
    second = DeepResearch::Prompts.static("stages/scope")

    assert_same first, second
  end

  def test_app_prompt_overrides_gem_prompt
    Dir.mktmpdir do |dir|
      path = File.join(dir, "app", "prompts", "stages", "scope.txt.erb")
      FileUtils.mkdir_p(File.dirname(path))
      File.write(path, "Custom {{brief}}")

      Dir.chdir(dir) do
        assert_equal "Custom {{brief}}", DeepResearch::Prompts.render("stages/scope")
      end
    end
  end

  def test_render_passes_locals_to_erb
    Dir.mktmpdir do |dir|
      path = File.join(dir, "app", "prompts", "dynamic.txt.erb")
      FileUtils.mkdir_p(File.dirname(path))
      File.write(path, "Topic: <%= topic %>")

      Dir.chdir(dir) do
        assert_equal "Topic: Ractors", DeepResearch::Prompts.render("dynamic", topic: "Ractors")
      end
    end
  end
end
