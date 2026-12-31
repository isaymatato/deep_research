# frozen_string_literal: true

module DeepResearch
  class Reader
    class RubyLLM < Reader # :nodoc:
      def read(url)
        page = ::RubyLLM.fetch(url)
        { title: page.title, text: page.markdown }
      end
    end
  end
end
