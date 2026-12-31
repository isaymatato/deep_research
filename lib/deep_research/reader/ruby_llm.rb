# frozen_string_literal: true

module DeepResearch
  class Reader
    class RubyLLM < Reader # :nodoc:
      SUPPORTED_PROVIDERS = %i[deepseek moonshot zai ollama_cloud].freeze

      def read(url)
        page = ::RubyLLM.fetch(url, provider: resolve_provider)
        { title: page.title, text: page.markdown }
      end

      private

      def resolve_provider
        default = ::RubyLLM.config.default_fetch_provider
        return default if default

        configured = SUPPORTED_PROVIDERS.find do |slug|
          ::RubyLLM::Provider.providers[slug]&.configured?(::RubyLLM.config)
        end
        return configured if configured

        raise ConfigurationError,
              "No fetch provider configured. Set RubyLLM.config.default_fetch_provider to one of " \
              "#{SUPPORTED_PROVIDERS.join(", ")}, configure a provider key, or use a " \
              "DeepResearch::Reader subclass."
      end
    end
  end
end
