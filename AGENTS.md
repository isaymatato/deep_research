# deep_research

Ruby gem for deep research reports built on RubyLLM. The architecture plan
in `docs/plans/2026-12-31_deep_research_architecture_plan.md` is the source
of truth; read the matching "Road to 0.1.0" entry before implementing a
commit.

## Commands

The gemspec requires Ruby >= 3.3 (`Data.define`). Use the version in
`.ruby-version` when the active Ruby is older.

- Tests: `bundle exec rake test`
- Local checks: `bin/ci` (tests, then gem build)
- One test file: `bundle exec ruby -Ilib -Itest <file>`

Minitest tests include `RubyLLM::TestHelper`; `prevent_stray_requests` runs
in setup, so real model calls must be stubbed.

## Constraints

- Runtime dependencies live in `deep_research.gemspec`; development and test
  dependencies live in `Gemfile`.
- Stay free of Rails, Active Record, Active Job, and migration dependencies.
  Persistence is injected by the app; see the plan.
- Classifier thresholds are calibrated later, never guessed.
- Keep the public surface to what the plan lists.

## Code

Make the code and tests explain themselves. Treat a comment as a prompt to
refactor: improve names, extract intent, add a test. Delete comments that
narrate what the code does. Keep a brief comment only for context that cannot
live in code or tests, such as an external URL, an upstream workaround, or a
non-obvious invariant. Tool directives such as `# frozen_string_literal: true`
stay. Put rationale in the commit body or plan.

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

Follow the `write-commit` skill. Keep one logical change per commit, small
enough to review in one sitting. Reserve `Co-Authored-By` for genuine human
co-authors; never add a coding agent. Commit or push only when asked; never
amend published history.
