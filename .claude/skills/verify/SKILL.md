---
name: verify
description: Run deep_research checks and diagnose failures. Use before committing, after changing code or tests, or when a test fails.
---

# Verify changes

Run the checks from the repository root. The gem needs Ruby >= 3.2
(`Data.define`); the default local Ruby is older, so select 3.3.4:

```sh
RBENV_VERSION=3.3.4 bin/ci
```

`bin/ci` runs the test suite, then builds the gem. For a focused failure, run
one file first:

```sh
RBENV_VERSION=3.3.4 bundle exec ruby -Ilib -Itest test/deep_research/budget_test.rb
```

## If a test fails

- Read the failure and the assertion before changing code.
- Run the narrowest failing test first; rerun the full suite after the fix.
- Do not weaken, skip, or delete a test to make it pass unless its behavior is
  genuinely outdated; explain that in the commit body.
- RubyLLM calls are stubbed via `RubyLLM::TestHelper`; `prevent_stray_requests`
  runs in setup. A stray-request error means a test hit an unstubbed model
  path.
- A regression test must fail without the fix and pass with it.

## Before committing

- Run `git diff --stat` and check tests carry their weight.
- Follow the commit rules in `AGENTS.md`; never add a co-author trailer.
