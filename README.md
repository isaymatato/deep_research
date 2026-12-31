# DeepResearch

Deep research reports for [RubyLLM](https://github.com/crmne/ruby_llm).

> **Status:** placeholder release to reserve the `deep_research` gem name.
> The public API is being designed.

## Planned shape

Ask a question, get a report back:

```ruby
report = DeepResearch.research("What changed in Ruby's JIT in 2026?")
report.markdown   # the report
report.citations  # claim → source, verified against fetched text
report.sources    # the source registry
report.usage      # tokens and cost
```

- **Persistence-agnostic** — returns value objects; the caller decides what to store.
- **Plug-and-play** — sensible defaults, pluggable search and page-reader adapters.
- **Built on RubyLLM** — agents, structured output, concurrent tool calls and budget tracking.

## License

MIT
