# deep_research

Ruby gem for deep research reports built on RubyLLM. The architecture plan
in `docs/plans/2026-12-31_deep_research_architecture_plan.md` is the source
of truth; read the matching "Road to 0.1.0" entry before implementing a
commit.

## Commands

The gem requires Ruby >= 3.2 (`Data.define`). The default local Ruby is
older, so select 3.3.4 explicitly:

- Tests: `RBENV_VERSION=3.3.4 bundle exec rake test`
- Local checks: `RBENV_VERSION=3.3.4 bin/ci` (tests, then gem build)
- One test file: `RBENV_VERSION=3.3.4 bundle exec ruby -Ilib -Itest <file>`

Minitest tests include `RubyLLM::TestHelper`; `prevent_stray_requests` runs
in setup, so real model calls must be stubbed.

## Constraints

- Runtime dependencies live in `deep_research.gemspec`; development and test
  dependencies live in `Gemfile`.
- Stay free of Rails, Active Record, Active Job, and migration dependencies.
  Persistence is injected by the app; see the plan.
- Classifier thresholds are calibrated later, never guessed.
- Keep the public surface to what the plan lists.

## Tests

Tests are documentation for the promises this gem adds. Before writing one,
ask: if our implementation changed in a plausible way, would this test fail?

- Test behavior and policy: caps, coercion, serialization choices, restored
  state, and error paths.
- Do not test `attr_accessor` reads, `Data.define` immutability, class
  ancestry, or default `nil` values.
- Delete tests that only exercise Ruby or a declaration. Prefer a small suite
  that reads in one sitting.
- Background: Martin Fowler, "Tests as data"
  (https://www.martinfowler.com/articles/tests-as-data.html) and Kent Beck,
  "Passing Tests Bore Me"
  (https://kentbeck.com/summaries/passing-tests-bore-me/).

Use the `write-tests` skill when adding tests, and `verify` before committing.
If your tool does not load project skills, read
`.claude/skills/<name>/SKILL.md` first.

## Commits

- Conventional Commit subject, imperative and specific.
- Body: what changed, why, and tradeoffs; add references when useful.
- No co-author trailers.
- One logical change per commit, small enough to review in one sitting.
- Commit or push only when asked. Never amend published history; add a commit.
