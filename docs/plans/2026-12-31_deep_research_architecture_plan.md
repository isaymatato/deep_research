# DeepResearch — architecture plan

Status: living plan — delete this file when the implementation lands.
Date: 2026-12-31
RubyLLM target: 2.3.0 (latest, released 2026-12-23)
Ruby target: >= 3.3 (`Data.define`)

Deep research reports for RubyLLM. Hand it a question, get back a `Report`
value object: markdown, verified citations, sources, usage. The gem has no
database, no jobs, no Rails dependency — you decide what happens to the
report and where run state lives.

---

## How it's consumed

### 1. Install

```ruby
# Gemfile
gem "deep_research"
```

RubyLLM is a runtime dependency; configure your LLM provider there as usual
(`RubyLLM.configure { |c| c.openai_api_key = ... }`, etc.). Search and page
fetch default to RubyLLM's own provider-agnostic `RubyLLM.search` /
`RubyLLM.fetch`. Pick the provider in RubyLLM's config
(`default_search_provider` / `default_fetch_provider`); RubyLLM owns the
supported provider list — see "Search and reader" below.

### 2. Configure once

```ruby
# config/initializers/deep_research.rb — or at the top of a plain Ruby script
DeepResearch.configure do |config|
  # Two chat models. Unset models fall back to RubyLLM's default; a cheaper
  # researcher model keeps the high-volume work cheap.
  config.lead_model       = "..."   # scope, plan, gap check, write, verify fallback + rewrites
  config.researcher_model = "..."   # follow-up queries + claim extraction

  # Classifier (required): every closed decision — triage, coverage,
  # sufficiency, claim support (verification is classifier-first; the lead
  # model is only the fallback). Any judgment provider works: Jev (TypeSafe or
  # OpenRouter), Clef (OpenRouter or local Ollama), OpenAI/Gemini Decisions,
  # Perplexity. Unset -> RubyLLM's default judgment model; no judgment-capable
  # provider -> ConfigurationError before the run starts.
  config.classifier_model = "..."   # e.g. "typesafe/jev-1.16" | "clef" | "gemini-decision-1"

  # Search and reader default to DeepResearch::Search::RubyLLM and
  # DeepResearch::Reader::RubyLLM, which wrap RubyLLM.search / RubyLLM.fetch
  # (see "Search and reader" below). Pick the provider in RubyLLM's own
  # config; if unset, RubyLLM.search / RubyLLM.fetch raise RubyLLM::ConfigurationError.
  #   RubyLLM.configure { |c| c.default_search_provider = :perplexity }
  #   RubyLLM.configure { |c| c.default_fetch_provider  = :deepseek }
  # Override with a subclass of DeepResearch::Search / DeepResearch::Reader:
  # config.search = MySearch.new
  # config.reader = MyReader.new

  # Persistence is optional; synchronous research uses an in-memory store.
  # For stepwise job runs, inject an adapter over your own models; the
  # model-backed contract follows the entity interface (see Background
  # execution and Open questions).
  # config.persistence = MyPersistence.new(...)

  config.budget.max_rounds = 3
  config.budget.max_sources = 30
  config.budget.max_cost = 2.00        # USD
  config.budget.max_seconds = 600
end
```

### 3. Ask a question

```ruby
report = DeepResearch.research(
  "How does Ruby 4.0's Ractor scheduler work, and what's still missing?"
)

report.status     # :completed | :budget_exhausted
report.markdown   # the report
report.citations  # [Citation(claim:, quote:, source_id:, verified:)]
report.sources    # [Source(id:, url:, title:, snapshot_text:)] — cited sources only
report.usage      # Usage(tokens_in:, tokens_out:, search_units:, cost:, seconds:)
report.to_h       # lean, JSON-ready; to_h(include_snapshots: true) for audit
```

`DeepResearch.research` is the synchronous convenience. For long runs, drive
`DeepResearch::ResearchRun` one `step` at a time from jobs — see 5 below and
"Background execution".

### 4. Do whatever you want with it

```ruby
# ActiveRecord — the gem never touches a database
ResearchReport.create!(
  question: question,
  markdown: report.markdown,
  result:   report.to_h
)

# or a file
File.write("report.md", report.markdown)

# or return it straight from an endpoint
render json: report.to_h
```

### 5. In a background job (one bounded step per job)

Create a run, then run one `step` per job execution through the configured
persistence; see "Background execution" below.

```ruby
run = DeepResearch::ResearchRun.start(question)
ResearchStepJob.perform_later(run.id)

class ResearchStepJob < ApplicationJob
  def perform(run_id)
    run = DeepResearch::ResearchRun.find(run_id)
    run.step
    ResearchStepJob.perform_later(run.id) unless run.finished?
  end
end
```

`ResearchRun` saves control state and artifacts through your configured
persistence adapter; the gem ships no tables, migrations, or jobs.

### 6. Override the budget per call (optional)

```ruby
report = DeepResearch.research(
  question,
  budget: { max_rounds: 2, max_sources: 20, max_cost: 1.50, max_seconds: 300 }
)
```

### Report shape

Plain `Data.define` value objects; everything the pipeline needs beyond
them stays internal.

```ruby
Report   = Data.define(:markdown, :citations, :sources, :usage, :status)
Citation = Data.define(:claim, :quote, :source_id, :verified)
Source   = Data.define(:id, :url, :title, :snapshot_text)
Usage    = Data.define(:tokens_in, :tokens_out, :search_units, :cost, :seconds)
```

- `Citation` — one claim supported by one source: the claim text, the exact
  supporting `quote` from the snapshot, the `source_id`, and the verifier's
  `verified` flag. A claim corroborated by two sources is two citations.
- `Source` — a cited source: `id` (matches `[id]` in markdown), `url`,
  `title`, and `snapshot_text` (the fetched text verification ran against).
  `Report#sources` lists only sources referenced by citations.
- `to_h` — lean and JSON-ready: `Source#to_h` omits `snapshot_text` by
  default. Pass `include_snapshots: true` for an audit copy with snapshot
  text. Normalized URLs and fetch times stay in the SourceRegistry.

### Search and reader

Search and reader are abstract base classes — `DeepResearch::Search` and
`DeepResearch::Reader` — with default subclasses that wrap RubyLLM's own
provider-agnostic primitives. No extra dependency, no separate vendor key,
no provider-specific code in the gem:

- **Default search** — `DeepResearch::Search::RubyLLM < DeepResearch::Search`
  wraps `RubyLLM.search(query, limit:)`, mapping `RubyLLM::WebSource` →
  `Search::Result` (`title`, `url`, `snippet`, `published_on`). RubyLLM owns
  the supported search provider list.
- **Default reader** — `DeepResearch::Reader::RubyLLM < DeepResearch::Reader`
  wraps `RubyLLM.fetch(url)`, returning
  `{ title: page.title, text: page.markdown }`. RubyLLM owns the
  fetch-capable provider list.

Provider resolution when `config.search` / `config.reader` are unset:

Default adapters delegate to `RubyLLM.search` / `RubyLLM.fetch` without a
`provider:` argument. RubyLLM uses `default_search_provider` /
`default_fetch_provider`; if neither is set, RubyLLM raises its own
`RubyLLM::ConfigurationError`, which surfaces directly. DeepResearch does
not enumerate provider slugs or auto-pick the first configured provider:
that would duplicate RubyLLM's capability matrix, drift whenever RubyLLM
adds or changes providers, reach into RubyLLM internals, and silently pick
a vendor with cost, quality, and data-handling consequences. Set RubyLLM's
default or assign a custom `Search`/`Reader` subclass instead.

Notes:

- `RubyLLM.fetch` runs on provider servers, so the app never connects to a
  model-chosen URL (no SSRF surface). Only public pages; returned markdown is
  not guaranteed complete or untruncated — verification treats "not found"
  as unverified, not false.
- Search results carry snippets, not page text — the registry still calls the
  reader to snapshot pages before verification.
- Search/fetch usage emits RubyLLM usage events (`tokens.search_units`);
  `cost.total` is `nil` unless `config.price` is set for the `"web"` resource.
  `Usage` tracks `search_units` alongside tokens and cost.
- Per-provider limitations (e.g. `domains:`/`recency:` unsupported on some
  providers; unsupported filters raise `ArgumentError`) stay in RubyLLM's
  layer — DeepResearch passes only `query` and `limit:`.
- Inside `Search::RubyLLM`, call `::RubyLLM.search` — a bare `RubyLLM` there
  resolves to the subclass itself.

#### Custom searches and readers

Subclass the base class and implement its one method. The base class raises
`NotImplementedError` until you do; `config.search` / `config.reader` reject
anything that is not a `Search` / `Reader` subclass with
`ConfigurationError`.

```ruby
class DeepResearch::Search
  # @return [Array<DeepResearch::Search::Result>]
  def search(query, limit:)
    raise NotImplementedError, "#{self.class} must implement #search(query, limit:)"
  end
end

class DeepResearch::Reader
  # @return [Hash] { text: "<markdown>", title: "..." }
  def read(url)
    raise NotImplementedError, "#{self.class} must implement #read(url)"
  end
end
```

```ruby
class MySearch < DeepResearch::Search
  def search(query, limit:)
    # ... Faraday call ...
    JSON.parse(response.body)["results"].map do |r|
      DeepResearch::Search::Result.new(title: r["title"], url: r["url"], snippet: r["snippet"])
    end
  end
end

DeepResearch.configure { |c| c.search = MySearch.new }
```

Third-party implementations live in their own namespace
(`MyApp::Search::Tavily < DeepResearch::Search`), not inside `DeepResearch`.

Vendor implementations (Tavily, Exa, Brave, SearXNG, Jina, Firecrawl, local
Readability) are documented recipes — subclasses of `DeepResearch::Search` /
`DeepResearch::Reader` — not shipped as core files, so no vendor is
privileged. A recipe can wrap an ecosystem client (`exa-ai`,
`firecrawl-sdk`, `shared_tools` MCP clients, `nokodown` / `fetch_util` for
local reading) or be a ~30-line REST wrapper with no gem dependency.

---

## Architecture

### System view

```
Consumer (app / job / CLI)
  report = DeepResearch.research(question)        # synchronous convenience
  run = DeepResearch::ResearchRun.start(question) # stepwise: run.step via persistence
  run = DeepResearch::ResearchRun.find(run_id)    # in another job
        |
        |  plain Ruby — no database, no job queue required by the gem
        v
DeepResearch
  +-- ResearchRun: stepwise state machine; one bounded step per call
  +-- Persistence: Memory default | Models adapter over app models
  +-- Pipeline: Scope -> Plan -> Researchers (xN, parallel) -> Gap check
  |              -> Write -> Verify -> Report
  +-- SourceRegistry (URL normalize, dedupe, stable ids, snapshots)
  +-- Budget guard (rounds, sources, tokens, cost, wall clock)
        |
        +---> Search           default: Search::RubyLLM  | override: < DeepResearch::Search
        +---> Reader           default: Reader::RubyLLM  | override: < DeepResearch::Reader
        +---> RubyLLM          (LLM calls to any configured provider)
```

### The pipeline

```
          question
             |
             v
      +-------------+    brief + assumptions    +--------------------+
      |    Scope    |-------------------------->|        Plan        |
      +-------------+                           | outline + tasks[]  |
                                                +----------+---------+
                                                           |
              +----------------+----------------+----------+
              |                |                |
              v                v                v
      +---------------+ +---------------+ +---------------+
      |  Researcher   | |  Researcher   | |  Researcher   |  ... up to max_researchers
      |  task #1      | |  task #2      | |  task #3     |
      +-------+-------+ +-------+-------+ +-------+-------+
              |                 |                 |
              +--------+--------+---------+-------+
                       |
                       v
              findings (claim, source_id, quote)
                       |
                       v
              +-----------------+   gaps   +-------------------+
              |   Gap check     |--------->| spawn researchers |  loop, max_rounds
              +--------+--------+          +-------------------+
                       |
                       |  covered OR budget exhausted
                       v
              +-----------------+   outline-first, cite only registered ids
              |      Write      |
              +--------+--------+
                       |
                       v
              +-----------------+   claim <-> snapshot; drop or repair unsupported
              |     Verify      |
              +--------+--------+
                       |
                       v
              +-----------------+
              |     Report      |
              +-----------------+
```

### Inside a researcher

```
Researcher receives: { objective, boundaries, expected_output, initial_queries }
        |
        v
+-------------------------------------------------------------------------+
|  QUERIES   initial queries come from Plan; the LLM writes more only     |
|            when a classifier gate below says evidence is insufficient   |
|    |                                                                     |
|    v                                                                     |
|  SEARCH(query) --> results --> classifier: result relevance           |
|    |                         --> SourceRegistry.register (top results)  |
|    v                                                                     |
|  READ(source_id) --> snapshot saved                                     |
|    |                 classifier: usable page? / relevant chunks?        |
|    v                                                                     |
|  EXTRACT   LLM reads only the relevant chunks --> claims + quotes       |
|    |                                                                     |
|    v                                                                     |
|  classifier: expected_output answered?                                  |
|    | no --> LLM writes follow-up queries --> back to SEARCH            |
|    | yes, or rounds / tool calls / budget hit                           |
+----+--------------------------------------------------------------------+
        v
Finding { claims: [{claim, source_id, quote}], open_questions: [] }
```

### Cross-cutting

- **SourceRegistry** — internal state every search result and fetched page goes
  through: normalized URL, dedupe, stable integer id, fetched_at, and the
  fetched text snapshot. Findings and reports may only reference ids that
  exist in the registry; a post-processor rejects unknown ids.
  `Report#sources` projects only the cited sources (`id`, `url`, `title`,
  `snapshot_text`). In persisted runs, source metadata lives in control
  state and snapshot text is a write-once artifact (`sources/<id>`).
- **Budget guard** — checked between stages and inside tool loops. When a cap
  is hit, research stops and the run enters a forced "write with what you
  have" path (the final slice of the budget is reserved for Write + Verify).
  `report.status` is `:budget_exhausted`, never an exception. Elapsed time
  and cost live in `ResearchRun` state, so `max_seconds` and `max_cost` span
  every step of a job-driven run.
- **Usage tracking** — every LLM call's tokens and cost roll up into
  `Report#usage`. RubyLLM exposes `response.tokens` (input, output,
  cache_read, cache_write, thinking), `response.cost.total`,
  `chat.cost.total`, and `RubyLLM::Cost.aggregate(costs)`. Classifier
  judgments contribute `judgment.tokens` / `judgment.cost.total` (unknown
  cost stays `nil`), and search/fetch contribute `search_units` — all into
  the same `Usage`.
- **Classifier** — required; every closed decision goes through a
  `RubyLLM::Judge` subclass in `DeepResearch::Judges` (see "Classifiers");
  threshold config lives beside budgets.
- **Tracing (optional)** — wrap the pipeline in
  `RubyLLM.workflow("DeepResearch", id: run.id) { |wf| wf.step("Scope") { ... } }`.

### Background execution

`ResearchRun` is the production interface for long runs: a stepwise state
machine. `DeepResearch.research` is the synchronous convenience that steps
it to completion in-process.

- `ResearchRun.start(question, budget: ..., clarifications: ...)` creates a
  run; `ResearchRun.find(id)` loads it in another process.
- `run.step` performs one bounded unit — a stage, a researcher subtask, a
  write section, a verify batch. `run.finished?`, `run.status`, `run.report`
  expose progress and result.
- Persist **coherent records and relationships**, not one state hash. A run
  has a small immutable header (question, clarifications, status, brief,
  outline, cursor, usage) with related subtasks, source metadata, write-once
  snapshots (`sources/<id>`), and write-once findings per subtask
  (`findings/<id>`). Steps load only the records they need and commit only
  what they produce; the whole research corpus never round-trips between
  jobs.
- The earlier control-state hash + deep-copy boundary was rejected: it
  hides aliasing, grows with the corpus, encourages last-write-wins
  clobbering, and turns the run row into a nested JSON ball. Immutable
  records in separate per-entity collections make the boundary explicit
  without defensive copying.
- Persistence is an adapter, like `Search`/`Reader`. With
  `config.persistence` unset, `Persistence::Memory` serves synchronous runs
  and tests. For jobs, inject an adapter over app-owned models behind the
  same narrow repository interface; the final model-backed contract follows
  the entity interface (see Open questions). The gem owns no tables,
  migrations, models, or jobs, and does not require ActiveRecord.
- Memory exposes granular reads and writes by id: `load_run`, `save_brief`,
  `save_plan`, `subtask`, `subtasks_for`, `add_source`, `source_metadata`,
  `write_snapshot`, `read_snapshot`, `write_findings`, `read_findings`,
  `save_usage`, `claim_run`, and `release_claim`. Snapshots and findings are
  written once as frozen values and loaded whole only by the step that
  needs them.
- IDs are opaque adapter-issued values. The gem never generates or parses
  UUIDs, integers, or other primary keys: `Persistence::Models` returns the
  consumer model's primary key, while `Persistence::Memory` uses opaque
  handles or an injected `id_generator` for synchronous runs and tests.
  Tests assert identity stability rather than format; report citation
  labels stay separate from storage IDs.
- Validate injected models at configure time (boot in Rails): required
  methods must respond; ActiveRecord mixins also check required columns.
  Fail with `ConfigurationError` naming what is missing.
- The gem has no ActiveJob or Rails dependency. The job examples in this
  plan and the optional generator are app-side recipes; `ResearchRun#step`
  can be driven by any scheduler or worker.
- One bounded step per job execution: `ResearchRun.find(id)`, `run.step`,
  enqueue the next job unless `run.finished?`. Model, classifier, search,
  and reader calls are stateless inside the step; only control state and
  new artifacts cross the job boundary.
- Rails 8.1+ alternative: include `ActiveJob::Continuable`, loop
  `run.step`, and `job_step.checkpoint!` after each step. Use
  `isolated: true` for one execution per step; the plain step job above
  works with any queue and releases the worker between steps.
- Parallel researchers can fan out one step job per subtask and fan in to
  Gap check with Solid Queue 1.7 or GoodJob batches.
- Crash safety: a retried step may repeat model/search calls; completed
  steps never re-run because each step commits its outputs as it goes
  (brief, plan, subtask findings, snapshots, usage). Dedupe by URL and
  claim. Budget usage lives in the run header so `max_seconds` and
  `max_cost` span the run. Claim the run (token + lease, one job per
  run/step) so two workers cannot advance it; a recurring reconciler
  enqueues runs with expired claims or stale state, since job backends do
  not resume jobs from dead workers by themselves.
- Apps needing queryable step history, timers, durable waits, or human
  approvals can drive the same `run.step` from a durable orchestrator.

### Prompts

Prompt prose lives in files, not Ruby strings. Use RubyLLM's prompt
renderer: ERB files under `lib/deep_research/prompts/`, registered as a
`RubyLLM::Prompt.roots` entry when the gem loads. Lookup names mirror that
directory (`stages/scope`, `shared/citation_rules`). A host app's
`app/prompts` root is searched first, so an app overrides a prompt by
creating the same relative path there.

- Use `.txt.erb`. Keep always-there blocks in underscore partials
  (`shared/_grounding_rules.txt.erb`, `shared/_citation_rules.txt.erb`)
  composed with `render`.
- Keep instruction files static — never interpolate the question, brief,
  findings, chunks, or other run data. Pass those as user messages or
  judge state.
- Render static instructions once and memoize them in
  `DeepResearch::Prompts`; render dynamic content per call.
- Keep the stable prefix first and use RubyLLM prompt caching
  (`with_caching`, `cache_until_here`) where the provider supports it.
- Keep judge questions and options in the `RubyLLM::Judge` classes; the
  DSL is their spec. Move a judge question into a prompt file only when
  it outgrows a short typed question.

---

## Design rules

1. **Value objects in, value objects out.** `Report`, `Source`, `Citation`,
   `Usage`, `Search::Result` are `Data.define` value objects with `to_h` (and `from_h`
   where needed).
   No ActiveRecord, no ActiveJob, no persistence opinions.
2. **All LLM calls through RubyLLM.** Structured output via `with_schema`
   (`Schematist::Schema` or raw JSON Schema) → `response.parsed`; tool calls
   via `RubyLLM::Tool`; subagents via an agent class passed to `tools` /
   `with_tools` (RubyLLM wraps it as `RubyLLM::AgentTool`, called by the
   model as e.g. `researcher_agent(task:)`). No provider-specific code in
   the gem.
3. **Search and fetch through RubyLLM; subclass to override.** Default
   search and reader (`Search::RubyLLM`, `Reader::RubyLLM`) subclass the
   abstract bases `DeepResearch::Search` / `DeepResearch::Reader` and wrap
   `RubyLLM.search` / `RubyLLM.fetch`, so they ride the LLM provider config
   and add no dependency or new vendor. `config.search` / `config.reader`
   accept any subclass; no vendor is privileged, and vendor implementations
   are documented recipes, not core files.
4. **Classifier required; LLM only for what generates.** Every closed semantic
   decision goes up a ladder: mechanical rule → classifier (`RubyLLM::Judge`)
   → LLM. Result triage, page/chunk relevance, coverage, sufficiency, claim
   support, routing — all classifier. Only writing (queries, plans, claims,
   prose, rewrites) calls a chat model. A classifier is required at setup;
   refusals, errors, and mid-band probabilities escalate to the LLM.
5. **The registry is the backbone.** Citations are only as honest as the
   snapshot check; the registry makes both possible.
6. **Graceful degradation.** A failed search, a dead page, a failed
   verification never raises away the run — the report records what was
   found, what couldn't be verified, and finishes with a usable status.
7. **Plain Ruby orchestration.** No graph DSL. The pipeline reads top to
   bottom in one file.
8. **Stepwise and persistence-agnostic.** `ResearchRun` is a stepwise state
   machine backed by coherent immutable records and write-once artifacts
   through a configured persistence adapter. Steps load only what they need
   and persist as they go; no state blob crosses the job boundary. One
   `step` is one bounded unit. The gem owns no tables, migrations, or jobs,
   and does not require ActiveRecord.

---

## Classifiers

The classifier is a **required** role, like the LLM provider — not an optional
optimization. Every closed mechanical decision goes to it; the LLM only
generates and handles the narrow uncertain band.

1. **Mechanical** — URL normalization, exact quote match, arithmetic, ids,
   empty checks. No model.
2. **Classifier** (`RubyLLM::Judge`) — every closed semantic decision:
   relevant? usable? covered? supported? which section?
3. **LLM** — only generation (plans, queries, claims, prose, rewrites), or
   the mid-band when the classifier is unsure, refuses, or errors.

Setup: `config.classifier_model` selects the classifier; unset, it falls
through to RubyLLM's `default_judgment_model`. If no judgment-capable
provider is configured, `DeepResearch.research` raises
`DeepResearch::ConfigurationError` before the run starts. At runtime a
classifier error or refusal escalates to the LLM, so a check is never
skipped — it never fails open into a pass or a drop.

### What moves to the classifier

| Step | Today (LLM) | Classifier takes | LLM still does |
|---|---|---|---|
| **Scope** | question → brief + assumptions + clarifying questions | `Scope`: is the question self-contained? If yes, skip the LLM — brief = question. | rewrite and clarifying text only when not self-contained |
| **Plan** | brief → outline + subtasks | `Relevance`: pairwise subtask overlap → drop/merge duplicates before researchers spawn | outline, subtasks, and each subtask's `initial_queries` |
| **Researcher: result triage** | decide what to read from results | `Relevance`: probability per result that it helps the objective; read top results above threshold | — |
| **Researcher: page quality** | (LLM would read garbage) | `Relevance`: choice `usable` / `paywall` / `error` / `empty` | — |
| **Researcher: chunk filter** | LLM reads the whole page | `Relevance`: probability/score per chunk against objective + expected_output; only relevant chunks are extracted | — |
| **Researcher: extraction** | claims + quotes from page text | — | claims + quotes from the filtered chunks only |
| **Researcher: stop rule** | decide "done?" | `Sufficiency`: probability per expected_output point that claims answer it; all above threshold → stop | follow-up queries only when insufficient |
| **Researcher: claim dedupe** | — | `Relevance`: pairwise duplicate claims collapse | — |
| **Gap check** | brief + outline + findings → covered / gaps / contradictions | `Coverage`: probability per outline section that findings cover it; contradictions on candidate claim pairs | gap subtasks only when coverage fails; contradiction wording |
| **Write** | outline + findings → markdown | `Routing`: claim → section; best source for an uncited paragraph | the prose |
| **Verify** | per claim: supported? keep / drop / rewrite | `Support`: probability per claim that the cited snapshot passage supports it; one call per snapshot, one question per claim. High → keep; low → drop | lead model: mid-band check + rewrites |
| **Report** | — | — | — (mechanical: assembly, ids, status, usage) |

All judges are `RubyLLM::Judge` subclasses in `DeepResearch::Judges` — six
classes: `Scope`, `Relevance`, `Sufficiency`, `Coverage`, `Routing`,
`Support`. One Judge request answers all its questions over one shared state
(e.g. one `Support` call per snapshot for all its claims). Keep each state
under the classifier input cap (Jev: 30,000 characters); chunk beyond it.
Thresholds are config defaults, calibrated on the eval set, never guessed.

### Calibration (Kindra findings, kept short)

- **Choice for mutually exclusive answers; probability for independent
  conditions.** Kindra: a 3-way choice scored 94.5% vs 88.5% for paired
  yes/no, and correct answers hit 1.00. Jev always picks an option — always
  include `none of the above`.
- **Thresholds are measured, not guessed.** Jev's scale is compressed and
  confident on near-misses (identical strings scored 0.56; wrong answers
  0.6–0.85, confident ones ≈1.0). Use conservative dual thresholds:
  auto-decide only in the confident tail, mid-band to the LLM. Keep the band
  wider than repeat noise (up to 0.07 p95, 0.27 max).
- **Pin the model version; re-measure on every bump.** jev-1.14 → 1.16
  flipped a production decision near threshold. `jev-1.16` is LTSafe.
- **Respect input caps** — 30k chars; Jev refused dense CSV at 40–44k. Chunk.
- **Retry timeouts/429s, then escalate** (18 open timeouts in 708 measured
  calls). Check `Refusal` answers. Never fail open: a failed `Support` runs
  the LLM fallback; it does not keep the claim.
- **Cheap and fast enough to gate everything** — $0.00002–$0.00081/call
  (mean ≈ $0.0001), p50 0.26s / p99 0.89s.
- **A probability is a gate, not evidence.** The snapshot and exact quote
  remain the evidence; never print a classifier score as citation confidence.
- **Don't classify what a rule knows** — exact matches, ids, quotes,
  arithmetic stay mechanical.

### No vendor lock

Every classifier call goes through `RubyLLM::Judge` / `RubyLLM.judge`, never
a provider HTTP client. The same judges work on TypeSafe (Jev), OpenRouter
(Jev, Clef), OpenAI Decisions, Gemini Decisions, Perplexity, and Ollama
(local Clef — data never leaves the machine). `config.classifier_model`
selects the model; the gem has no provider-specific classifier code.
Judgment tokens and cost roll into `Report#usage`.

---

## RubyLLM API — confirmed against v2.3.0 (2026-12-31)

Checked on RubyGems and the `crmne/ruby_llm` `v2.3.0` tag (released
2026-12-23; previous release 2.2.3 on 2026-11-18).

| Need | Confirmed API |
|---|---|
| Agents | `class X < RubyLLM::Agent` with macros `model`, `instructions`, `tools`, `tool_options`, `schema`, `description`, `inputs`, `fallbacks`, `rescue_from`. |
| Subagents (isolated context) | Pass an agent class to `tools` / `with_tools`; it becomes a `RubyLLM::AgentTool`, called by the model as `researcher_agent(task:)`. Each call runs a fresh agent instance and returns the content of its last answer. A subagent that pauses for a human raises `RubyLLM::ConfigurationError` — fine for us: researchers never pause. |
| Concurrent tool calls | `with_tool_options(concurrency: true / :threads / :fibers, workers: 4)`; `:fibers` needs the optional `async` gem (`gem "async", ">= 2.0"`). Also `rounds:`, `calls:`, `cost:`, `timeout:` per chat; `ToolRoundLimitError`, `CostLimitError`. |
| Structured output | `with_schema(Schematist::Schema or JSON Schema, validate: lambda)` → `response.parsed`; validation errors are sent back to the model. |
| Citations | `response.citations` → `RubyLLM::Citation` (`title`, `url`, `text`, `cited_text`, `source_id`, `start_page`/`end_page`). Tools return `RubyLLM::SearchResults.new(*[{title:, url:, text:, source_id:}])` to make results citable. `with_provider_tools(:web_search)` for provider-hosted search. Anthropic cannot combine document citations with `with_schema` — our pipeline uses its own `[id]` citations, so unaffected. |
| Web search (standalone) | `RubyLLM.search(query, provider:, limit:, domains:, recency:)` → results as `RubyLLM::WebSource` (`url`, `title`, `snippet`, `published_on`). Providers: `:perplexity`, `:deepseek`, `:moonshot`, `:zai`, `:ollama_cloud` — provider keys, same as chat. Config `default_search_provider`; **no built-in default** (raises `RubyLLM::ConfigurationError` if unset and no `provider:`). Unsupported filters raise `ArgumentError`. `.tokens.search_units`, `.cost` (nil unless `config.price` set). |
| Page fetch (standalone) | `RubyLLM.fetch(url, provider:)` → `RubyLLM::WebPage` (`title`, `markdown`). Providers: all search providers except Perplexity. Config `default_fetch_provider`; no built-in default. Fetches provider-side (app never connects to the URL); public pages only; truncation/completeness not guaranteed. |
| Stepwise / durable | `chat.ask_later(prompt)` → `chat.step` until `chat.complete? || chat.waiting?`; also `complete`, `cancel`. State is the persisted chat transcript (RubyLLM's Rails persistence). |
| Workflow tracing | `RubyLLM.workflow("DeepResearch", id: run.id) { |wf| wf.step("Scope") { ... } }`. |
| Usage / cost | `response.tokens` (input, output, cache_read, cache_write, thinking), `response.cost.total`, `chat.cost.total`, `RubyLLM::Cost.aggregate`. |
| Classifiers / judgments | `class X < RubyLLM::Judge` with macros `probability`, `choice`, `score`, `model`, `provider`, `provider_options`, `inputs`; `.judge(input)` → `Judgment` (`.urgent.probability`; `.department.choice/.probabilities/.confidence`; `.frustration.score/.levels/.confidence`). All questions run over one input in one request. Dynamic: `RubyLLM.judge(input, questions: { name: { type:, instructions:, criteria:/options:/levels: } })`. Answers can be a `Refusal` (`type == :refusal`). Reads `judgment.model`, `.tokens`, `.cost.total`; emits `judgment.ruby_llm` and `usage.ruby_llm` events. Providers: TypeSafe (Jev), OpenRouter (Jev/Clef), OpenAI Decisions, Gemini Decisions, Perplexity, Ollama (local Clef); config `default_judgment_model`. Text only on TypeSafe; images/documents accepted on others via `with:`. |
| Evals | `RubyLLM::Evaluation` (subclass with `#perform(input)` + YAML dataset; Minitest and RSpec integrations; `ruby_llm:eval[...]`); a Judge can serve as the evaluator. |
| Hosted research | `RubyLLM.research(...)` → `RubyLLM::Message`; `RubyLLM.research_later(...)` → `RubyLLM::ResearchJob` (`.find(id, provider:)`, `.refresh`, `.wait`, `.message`, `.tokens`, `.cost`). Providers: `:vertexai`, `:gemini`, `:perplexity`; requires explicit `provider:` and `agent:`. |

Gaps confirmed by the docs/source check:

- Standalone search/fetch coverage is limited to the five providers above
  — Perplexity, DeepSeek, Moonshot, Z.ai, and Ollama Cloud — not OpenAI,
  Anthropic, Gemini, xAI, or Bedrock. A user with only those keys needs a
  search/fetch-capable RubyLLM provider configured, or a custom
  `Search`/`Reader` subclass. `with_provider_tools(:web_search)` covers
  provider-hosted search inside a chat for the others, but returns
  `response.web_sources`, not page text. `RubyLLM::Tools::Search` is the
  deferred tool-search helper, not web search.
- No third-party search implementations (Tavily, Exa, Brave, SearXNG) or
  reader implementations (Jina, Firecrawl) in RubyLLM — those remain
  optional recipes subclassing our base classes.
- No source registry, URL dedupe/snapshot storage, claim verification, or orchestration DSL.
- Durable `step` loops expect a persisted RubyLLM chat (Rails persistence);
  our persistence-agnostic `ResearchRun#step` keeps small control state and
  write-once artifacts behind a persistence adapter instead — app-owned
  models via `Persistence::Models` plus mixins, or a custom duck-typed
  adapter.

---

## Stages

| Stage | Input | Output (schema) | Model role |
|---|---|---|---|
| **Scope** | question (+ optional clarifications) | `{ brief, assumptions[], clarifying_questions[] }` | lead |
| **Plan** | brief | `{ outline: [{section, points[]}], subtasks: [{objective, boundaries, expected_output}] }` | lead |
| **Researcher** (xN) | one subtask | `{ claims: [{claim, source_id, quote}], open_questions[] }` | researcher |
| **Gap check** | brief, outline, findings | `{ covered, gaps: [{objective, reason}], contradictions[] }` | lead |
| **Write** | outline + findings + sources | markdown, sections in outline order, `[id]` citations | lead |
| **Verify** | claims + source snapshots | `{ claim, source_id, supported, quote, verdict: keep/drop/rewrite }` | lead |

Stage notes:

- **Scope** is gated by `Judges::Scope`: a self-contained question skips the
  lead LLM and becomes its own brief; otherwise the LLM rewrites the question
  into a standalone brief so later stages never carry conversation history.
  In one-shot mode clarifying questions are recorded in `Report#brief`
  metadata; callers can answer them with
  `DeepResearch.research(question, clarifications: { "..." => "..." })`.
- **Plan** chooses the number and shape of subtasks, plus each subtask's
  `initial_queries` so researchers need no first THINK call. Subtasks must be
  self-contained: objective, boundaries ("don't research X"), expected
  output. `Judges::Relevance` drops/merges duplicate subtasks before
  researchers spawn.
- **Researcher** runs classifier-gated search → read → extract → sufficiency
  inside its own context and returns only findings — never its transcript.
  Hits, pages, and chunks are triaged by `Judges::Relevance` before any LLM
  reads them; `Judges::Sufficiency` decides when to stop; only follow-up
  queries and claim extraction remain generative.
- **Gap check** is gated by `Judges::Coverage`: all outline sections above
  threshold skips the lead LLM entirely. Otherwise the LLM writes gap
  subtasks and the loop spawns additional researchers; capped by
  `max_rounds`. `covered: true` or exhaustion moves on.
- **Write** works section by section, in outline order, citing only ids
  present in the registry, using the `Judges::Routing` dossier. Uncited
  paragraphs are flagged by a programmatic check, then `Judges::Routing`
  picks a source before any LLM rewrite.
- **Verify** runs a programmatic quote check, then `Judges::Support` per
  claim against its snapshot passage. High-confidence keep; low-confidence
  drop; the mid-band goes to the lead model, which also rewrites unsupported
  claims. "Not found" items are listed in the report.

---

## Public API surface

```ruby
module DeepResearch
  def self.configure(&block)              # config singleton
  def self.config                          # current Configuration
  def self.research(question, budget: nil, clarifications: nil)  # -> Report

  class ResearchRun                        # stepwise state machine
    # .start(question, budget:, clarifications:), .find(id),
    # step, finished?, status, report, id
  end

  module Persistence
    class Memory                           # default when persistence unset
    class Models                           # adapter over app-owned models
  end
  module RunRecord; end                    # mixin for app run models
  module ArtifactRecord; end               # mixin for app artifact models

  class Configuration                      # models, search/reader, classifier, thresholds, budget, persistence
  class ConfigurationError

  class Report                             # markdown, citations, sources, usage, status
  class Source                             # id, url, title, snapshot_text (cited only)
  class Citation                           # claim, quote, source_id, verified
  class Usage                              # tokens_in, tokens_out, search_units, cost, seconds

  class Search                             # abstract: #search(query, limit:) -> [Search::Result]
    class Result                           # title, url, snippet, published_on
  end
  class Reader                             # abstract: #read(url) -> { text:, title: }
end
```

Everything else — budget guard, pipeline, stages, registry, judges, prompts,
and the default adapters — is implementation, marked `# :nodoc:` and left out
of the public API.

### Planned file layout

```
deep_research/
├── lib/
│   ├── deep_research.rb
│   └── deep_research/
│       ├── version.rb
│       ├── errors.rb                    # ConfigurationError, etc.
│       ├── configuration.rb
│       ├── budget.rb
│       ├── prompts.rb                   # registers lib/deep_research/prompts; memoizes static prompts
│       ├── pipeline.rb
│       ├── research_run.rb              # stepwise state machine: start/find/step/report
│       ├── persistence/
│       │   ├── run.rb                   # immutable run header record
│       │   ├── subtask.rb               # immutable subtask record
│       │   ├── source.rb                # immutable source metadata record
│       │   ├── findings.rb              # Claim and Findings records
│       │   ├── memory.rb                # default entity store for sync runs and tests
│       │   ├── models.rb                # duck-typed adapter over app-owned models
│       │   ├── run_record.rb            # DeepResearch::RunRecord mixin
│       │   └── artifact_record.rb       # DeepResearch::ArtifactRecord mixin
│       ├── report.rb
│       ├── citation.rb
│       ├── source.rb
│       ├── usage.rb
│       ├── source_registry.rb           # internal state: ids, normalized URLs, snapshots
│       ├── prompts/
│       │   ├── shared/
│       │   │   ├── _grounding_rules.txt.erb
│       │   │   └── _citation_rules.txt.erb
│       │   └── stages/
│       │       ├── scope.txt.erb
│       │       ├── plan.txt.erb
│       │       ├── gap_check.txt.erb
│       │       ├── researcher/
│       │       │   ├── follow_up.txt.erb
│       │       │   └── extract.txt.erb
│       │       ├── write/
│       │       │   └── section.txt.erb
│       │       └── verify/
│       │           └── claim.txt.erb
│       ├── stages/
│       │   ├── scope.rb
│       │   ├── plan.rb
│       │   ├── researcher.rb
│       │   ├── gap_check.rb
│       │   ├── write.rb
│       │   └── verify.rb
│       ├── search.rb                    # abstract base: Search
│       ├── search/
│       │   ├── result.rb                # Search::Result: title, url, snippet, published_on
│       │   └── ruby_llm.rb              # default: Search::RubyLLM < Search
│       ├── reader.rb                    # abstract base: Reader
│       ├── reader/
│       │   └── ruby_llm.rb              # default: Reader::RubyLLM < Reader
│       └── judges/
│           ├── scope.rb
│           ├── relevance.rb             # hits, pages, chunks, subtask overlap, claim dupes
│           ├── sufficiency.rb
│           ├── coverage.rb              # outline coverage + contradiction pairs
│           ├── routing.rb               # claim -> section, uncited paragraph -> source
│           └── support.rb               # claim <-> snapshot passage
├── test/
│   ├── test_helper.rb                   # minitest/autorun, ruby_llm/test_helper, support fakes, prevent_stray_requests
│   ├── support/
│   │   ├── fake_search.rb               # < DeepResearch::Search
│   │   └── fake_reader.rb               # < DeepResearch::Reader
│   └── deep_research/                   # mirrors lib/, one *_test.rb per file
├── script/
│   └── live_smoke.rb                    # opt-in real-model smoke (RUBY_LLM_LIVE=1)
├── eval/                                # opt-in RubyLLM::Evaluation datasets and checks
├── Rakefile                             # Minitest::TestTask; default: :test; live/eval tasks
├── deep_research.gemspec                # spec.files: lib/**/* ships prompts; dev deps minitest, rake
├── Gemfile
├── README.md
├── CHANGELOG.md
└── LICENSE.txt
```

### Testing

- Minitest (`Minitest::Test`, `assert_*`) — Rails 8 default, low dependency,
  no DSL. Runtime dependency stays RubyLLM only.
- Use `RubyLLM::TestHelper` for model and judge calls: `stub_replies`,
  `stub_judge`, `assert_llm_requested`, `assert_no_llm_requests`. It runs
  our real pipeline and schemas with only the provider boundary stubbed.
- `test/test_helper.rb` requires `bundler/setup`, `minitest/autorun`,
  `ruby_llm/test_helper`, the gem, and `test/support/`; it includes
  `RubyLLM::TestHelper` and calls `prevent_stray_requests` in setup so the
  unit suite never reaches a provider or needs an API key.
- `test/support/` holds only our own seams: `FakeSearch < Search`,
  `FakeReader < Reader` (TestHelper does not stub `RubyLLM.search` /
  `RubyLLM.fetch`).
- `Rakefile` uses `Minitest::TestTask.create` (`test`, `test:cmd`,
  `test:isolated`, `test:slow`); `bundle exec rake test` runs the suite.
- Tests mirror `lib/` one-to-one (`test/deep_research/..._test.rb`). Every
  commit adds or updates its tests.
- `test/deep_research/prompts_smoke_test.rb` renders every prompt file to
  catch missing partials and broken ERB. No network, database, Rails, or
  mock/factory libraries in unit tests.

### Live testing

Unit tests are hermetic; real-model checks are separate and opt-in.

- `script/live_smoke.rb` runs `DeepResearch.research` against real
  providers from the repo (`bundle exec ruby script/live_smoke.rb "question"`);
  the Gemfile's `gemspec` points at our code, so no consumer app is needed.
  Gate on `RUBY_LLM_LIVE=1`; without it, skip.
- Use a tiny capped budget (`max_rounds: 1`, `max_researchers: 1`,
  `max_sources: 3`, `max_cost: 0.25`, `max_seconds: 120`), write output to
  `tmp/live/` (gitignored), read keys from ENV, print no secrets.
- Assert structure, not prose: report status, non-empty markdown, citation
  `source_id`s exist, each `quote` appears in its snapshot (normalized),
  usage tokens > 0, sources <= cap. Run after prompt/model/classifier
  changes and before tagging.
- `eval/` holds `RubyLLM::Evaluation` classes with small YAML datasets for
  real-model behavior and later threshold calibration; run via an explicit
  `rake eval` task, never in the default unit suite; use `evaluator false`
  or a cheap grader to bound cost.
- Use VCR cassettes only for direct HTTP adapters if we add any later, with
  strict request matching. RubyLLM model calls are covered by TestHelper.

---

## Budget and stopping

Defaults (tunable per call):

| Cap | Default | Where enforced |
|---|---|---|
| `max_rounds` (gap-check loops) | 3 | Pipeline |
| `max_researchers` (per round) | 4 | Pipeline |
| `max_tool_calls_per_researcher` | 12 | Researcher tool loop |
| `max_sources` | 30 | SourceRegistry |
| `max_tokens` | provider-agnostic count via RubyLLM | Budget guard |
| `max_cost` (USD) | nil (off) | Budget guard |
| `max_seconds` | 600 | Budget guard |

On exhaustion: stop spawning researchers, keep the final slice of budget for
Write + Verify, set `status: :budget_exhausted`. A `:completed` report may
still note unresolved gaps and unverified claims — verified is a per-citation
flag, not an all-or-nothing status. Spend accounting covers chat calls,
classifier judgments (`judgment.cost.total`), and search/fetch units as
reported by RubyLLM.

---

## Verification checks

Verification is classifier-first; the lead model is only the fallback.

- **Mechanical**: exact quote present in the snapshot (normalized whitespace
  and case); citations to unknown/unread source ids; paragraphs with no
  citations; outline sections with no content.
- **Classifier** (`Judges::Support`): probability that the cited snapshot
  passage supports the claim; high-confidence keep, low-confidence drop,
  mid-band escalates.
- **LLM fallback** (lead model): mid-band claims and every rewrite — does
  the passage support the claim? Keep, drop, or rewrite.
- **Classifier** (`Judges::Coverage`): candidate claim pairs flagged as
  contradictions for the writer; never auto-resolved by probability alone.

---

## Non-goals (v0.x)

- No gem-owned database tables, migrations, ActiveRecord models, or job
  classes. Persistence is a configured adapter over app-owned models; the
  in-memory store covers synchronous use.
- No web UI, no chat interface, no CLI (a thin `bin/research` example may come
  later).
- No provider-hosted deep research passthrough (`RubyLLM.research` /
  `research_later` with `provider: :vertexai | :gemini | :perplexity` is
  already one call away for consumers who want it).
- No multi-user/session state — that belongs to the consumer.

---

## Open questions

1. **Clarification flow.** One-shot `research` with `clarifications:` vs a
   separate `DeepResearch.scope(question)` call. Start with one-shot.
2. **Researcher concurrency.** Within a step, run researchers in-process
   (threads/fibers) or fan out one step job per researcher subtask and fan
   in with a queue batch. RubyLLM's `concurrency: :fibers` tool mode needs
   the optional `async` gem; `concurrency: :threads` (or `true`) has no
   extra dependency. Start with one researcher subtask per step; revisit
   fan-out via Solid Queue/GoodJob batches if step time matters.
3. **Citation rendering.** Inline `[id]` footnotes (matching registry ids) vs
   markdown links at the end. Start with `[id]` + a Sources section.
4. **Hosted-search fallback.** When no RubyLLM search/fetch provider is
   configured (e.g. only OpenAI/Anthropic/Gemini keys), RubyLLM's own
   `ConfigurationError` surfaces directly — no automatic fallback. Should the
   researcher later fall back to `with_provider_tools(:web_search)` for those
   providers (hosted sources only, no snapshots — breaks the registry's
   verification path)? Revisit if demand appears.
5. **Vendor recipes.** Document Tavily/Exa/Brave/SearXNG (search) and
   Jina/Firecrawl/nokodown (reader) as subclasses of `DeepResearch::Search` /
   `DeepResearch::Reader` — not core files. Promote to optional classes only
   if a recipe is reused a lot.
6. **Classifier thresholds.** Ship conservative defaults (auto-decide only in
   the confident tail; the band goes to the LLM) and measure per-checkpoint
   thresholds on a pre-registered eval set, Kindra-trial style — labels
   frozen before calls, held-out run, repeat-call spread recorded. Publish
   measured values with the classifier model version they were calibrated on;
   re-measure on any model bump.
7. **Persistence scaffolding.** Keep the gem free of tables and jobs, and
   ship an optional Rails generator that scaffolds app-owned models and
   relationships for runs, subtasks, sources/snapshots, and findings, a step
   job, and a stale-run reconciler. Decide the model-backed adapter contract
   (`RunRecord`/`ArtifactRecord` coverage or a repository interface over
   related models), default table/model names, and whether the template
   wraps `ResearchRun#step` in `ActiveJob::Continuable`, self-enqueues
   job-per-step, or both.
8. **Record and artifact contracts.** Freeze record fields and the status
   vocabulary, and decide artifact key scheme (`sources/<id>`,
   `findings/<id>`). Keep storage IDs opaque and report citation labels
   separate. Decide snapshot storage (artifact table text vs
   ActiveStorage/S3), retention/cleanup, and size guidance for custom
   stores. Validate injected models at boot for required methods/columns.
9. **Eval.** Small eval set of real questions graded with `RubyLLM::Evaluation`
   (YAML dataset + Minitest integration) plus the programmatic citation
   checks, kept in `eval/`.

---

## Road to 0.1.0

Build in small, self-contained commits: each adds one architectural piece
with its tests, leaves the suite green, and fits one sitting — roughly
≤150 non-test LOC and 20–40 minutes of reading. Split a commit that grows
past that. Tag 0.1.0 when the series is complete. Shipped entries carry their
short commit SHA in the Commit column.

| # | Commit | Adds |
|---|---|---|
| 1 | `chore: scaffold gem and Minitest harness` — shipped (`47c42b6`) | gemspec (Ruby >= 3.3; minitest, rake dev deps), entry point, version, errors, test_helper (RubyLLM::TestHelper + prevent_stray_requests), Rakefile, smoke test |
| 2 | `feat: configuration and errors` — shipped (`124a84d`) | Configuration settings, ConfigurationError, tests |
| 3 | `feat: budget caps and guard` — shipped (`7fcea23`) | Budget (rounds, researchers, calls, sources, tokens, cost, seconds; remaining?/exhausted?), tests |
| 4 | `feat: report value objects` — shipped (`49bb483`) | Report, Citation, Source, Usage Data objects; lean to_h, include_snapshots, from_h; tests |
| 5 | `feat: Search and Reader contracts` — shipped (`08515ec`) | abstract Search/Reader bases, Search::Result, subclass validation, tests |
| 6 | `feat: default RubyLLM search and reader adapters` — shipped (`ba85b4d`) | Search::RubyLLM, Reader::RubyLLM delegating provider selection to RubyLLM, tests with stubbed RubyLLM |
| 7 | `feat: source registry` — shipped (`0c956be`) | URL normalization, dedupe, stable ids, register/find, snapshot hooks, tests |
| 8a | `feat: add run and subtask records with memory persistence` | immutable Run/Subtask records, granular run/subtask persistence, opaque adapter-issued ids, tests |
| 8b | `feat: add source and snapshot persistence to memory store` | immutable source metadata, URL dedupe, write-once snapshots, tests |
| 8c | `feat: add findings persistence to memory store` | immutable Claim/Findings records per subtask, write-once, tests |
| 8d | `feat: add run claims to memory persistence` | token/lease claims, release, expired claims, tests |
| 9 | `feat: prompt renderer helper` | Prompts registers app root, memoizes static prompts; shared partials + first prompt; smoke test |
| 10 | `feat: scope stage gated by Scope classifier` | Judges::Scope, Stages::Scope, prompt, skip-LLM and rewrite paths, tests |
| 11 | `feat: plan stage with subtask dedupe` | Judges::Relevance overlap, Stages::Plan, prompt, tests |
| 12 | `feat: researcher searches and reads one subtask` | Stages::Researcher skeleton: queries → Search → registry → Reader snapshot, tests |
| 13 | `feat: classifier gates for research results, pages, and chunks` | Relevance questions/thresholds/filtering, prompts, tests |
| 14 | `feat: researcher extracts claims and checks sufficiency` | Sufficiency judge, extract/follow-up prompts, claim dedupe, findings, tests |
| 15 | `feat: gap check with coverage classifier` | Judges::Coverage, Stages::GapCheck, prompt, tests |
| 16 | `feat: write stage with routing and citation repair` | Judges::Routing, Stages::Write, prompt, uncited check, tests |
| 17 | `feat: verify stage with quote check and Support fallback` | Judges::Support, Stages::Verify, prompt, verified citations, tests |
| 18 | `feat: pipeline orchestration` | Pipeline runs stages in order, gap loop, parallel researchers/budget checks, tests |
| 19 | `feat: ResearchRun state machine` | start/find/step/finished?/status/report; control state vs artifacts; budget across steps; tests |
| 20 | `feat: synchronous DeepResearch.research` | research convenience loops ResearchRun over Memory; end-to-end test with TestHelper + fake adapters |
| 21 | `test: add opt-in live smoke script and eval dataset` | `script/live_smoke.rb` (RUBY_LLM_LIVE gate, capped budget, structural assertions), initial `eval/` case, `rake live`/`rake eval` tasks |
| 22 | `feat: model-backed persistence adapter` | Persistence::Models over duck-typed runs:/artifacts: classes; boot validation; tests |
| 23 | `feat: RunRecord and ArtifactRecord mixins` | AR-style mixins, column validation, tests |
| 24 | `feat: Rails generator for tables, step job, and reconciler` | app-owned migrations/models, ResearchStepJob, ResumeStalledRunsJob templates; generator tests |

### After 0.1.0

Vendor subclass recipes (Tavily/Exa/SearXNG search; Jina/Firecrawl reader),
progress callbacks, claim-routing/dedupe refinements, `RubyLLM::Evaluation`
harness + pre-registered threshold calibration, budget presets, dynamic
outline update as evidence arrives.
