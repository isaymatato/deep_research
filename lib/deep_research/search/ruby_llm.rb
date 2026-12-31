# frozen_string_literal: true

module DeepResearch
  class Search
    class RubyLLM < Search # :nodoc:
      SUPPORTED_PROVIDERS = %i[perplexity deepseek moonshot zai ollama_cloud].freeze

      def search(query, limit:)
        response = ::RubyLLM.search(query, limit: limit, provider: resolve_provider)
        response.results.map do |result|
          Search::Result.new(
            title: result.title,
            url: result.url,
            snippet: result.snippet,
            published_on: result.published_on
          )
        end
      end

      private

      def resolve_provider
        default = ::RubyLLM.config.default_search_provider
        return default if default

        configured = SUPPORTED_PROVIDERS.find do |slug|
          ::RubyLLM::Provider.providers[slug]&.configured?(::RubyLLM.config)
        end
        return configured if configured

        raise ConfigurationError,
              "No search provider configured. Set RubyLLM.config.default_search_provider to one of " \
              "#{SUPPORTED_PROVIDERS.join(", ")}, configure a provider key, or use a " \
              "DeepResearch::Search subclass."
      end
    end
  end
end
