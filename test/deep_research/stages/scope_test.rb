# frozen_string_literal: true

require "json"
require "test_helper"

class ScopeStageTest < DeepResearchTestCase
  def setup
    super
    @config = DeepResearch::Configuration.new(lead_model: "gpt-6.1-sol", classifier_model: "jev-latest")
    @stage = DeepResearch::Stages::Scope.new(config: @config)
  end

  def test_self_contained_question_skips_the_lead_model
    stub_judge scope: :self_contained

    result = @stage.call("How do Ractors work?")

    assert_equal "How do Ractors work?", result.brief
    assert_empty result.assumptions
    assert_empty result.clarifying_questions
    assert_llm_requests 1, only: :judge
    assert_no_llm_requests only: :chat
  end

  def test_non_self_contained_question_rewrites_with_the_lead_model
    stub_judge scope: :needs_rewrite
    stub_replies JSON.generate(
      brief: "Standalone brief",
      assumptions: ["Ruby 4"],
      clarifying_questions: ["Which platform?"]
    )

    result = @stage.call("What about it?")

    assert_equal "Standalone brief", result.brief
    assert_equal ["Ruby 4"], result.assumptions
    assert_equal ["Which platform?"], result.clarifying_questions
    assert_llm_requests 1, only: :judge
    assert_llm_requests 1, only: :chat
  end

  def test_clarifications_rewrite_without_classifying
    stub_replies JSON.generate(brief: "Standalone brief", assumptions: [], clarifying_questions: [])

    result = @stage.call("What changed?", clarifications: { "Which version?" => "Ruby 4.0" })

    assert_equal "Standalone brief", result.brief
    assert_no_llm_requests only: :judge
    assert_llm_requests 1, only: :chat
  end

  def test_classifier_errors_fall_back_to_rewrite
    stub_judge RubyLLM::ServerError.new("judge unavailable")
    stub_replies JSON.generate(brief: "Standalone brief", assumptions: [], clarifying_questions: [])

    result = @stage.call("What about it?")

    assert_equal "Standalone brief", result.brief
    assert_llm_requests 1, only: :chat
  end

  def test_classifier_refusal_falls_back_to_rewrite
    refusal = RubyLLM::Judgment.new(answers: { "scope" => RubyLLM::Refusal.new }, model: "test-judge")
    judge = Object.new
    judge.define_singleton_method(:judge) { |_question, **| refusal }
    stage = DeepResearch::Stages::Scope.new(config: @config, judge: judge)
    stub_replies JSON.generate(brief: "Standalone brief", assumptions: [], clarifying_questions: [])

    result = stage.call("What about it?")

    assert_equal "Standalone brief", result.brief
    assert_llm_requests 1, only: :chat
  end
end
