# frozen_string_literal: true

module DeepResearch
  module Judges
    class Scope < RubyLLM::Judge
      choice :scope, "Is the question self-contained enough to research as written?" do
        self_contained "The question is clear and standalone; no missing context changes the research"
        needs_rewrite "The question is ambiguous, depends on missing context, or needs a standalone brief"
      end
    end
  end
end
