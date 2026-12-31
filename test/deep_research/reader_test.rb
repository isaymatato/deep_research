# frozen_string_literal: true

require "test_helper"

class ReaderTest < DeepResearchTestCase
  def test_base_reader_requires_implementation
    error = assert_raises(NotImplementedError) do
      DeepResearch::Reader.new.read("https://example.com")
    end

    assert_includes error.message, "must implement #read(url)"
  end
end
