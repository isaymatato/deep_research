---
name: write-tests
description: Write or review Minitest tests for deep_research. Use when adding tests, changing behavior, or checking a diff for ceremonial tests.
---

# Write behavior tests

Tests document the promises this gem makes. A test that only exercises Ruby
or a declaration is noise; remove it.

## Before writing

- Read the behavior in the architecture plan entry you are implementing.
- Name the behavior or decision under test: a cap, coercion, ordering, a
  serialization choice, restored state, error path, or boundary.
- Check whether an existing test already covers it through a public entry
  point.

## Rules

- Every test must fail if our implementation changes in a plausible way. If
  only Ruby or a declaration could break it, do not write it.
- Do not test `attr_accessor` reads, `Data.define` immutability, inheritance,
  or default `nil` values.
- Test at the public interface. Do not assert private methods or internal
  state.
- Use a table for boundary cases of one policy, as Budget does.
- Keep the suite readable in one sitting; delete redundant tests before
  adding coverage.

## Good and bad examples

Avoid:

```ruby
def test_lead_model_accessor
  config = Configuration.new
  config.lead_model = "claude-sonnet-5-6"
  assert_equal "claude-sonnet-5-6", config.lead_model
end
```

Prefer:

```ruby
def test_budget_is_exhausted_at_cap
  assert DeepResearch::Budget.new(max_rounds: 3).exhausted?(rounds: 3)
end
```

The first passes whenever `attr_accessor` works. The second fails if the cap
check breaks.

## After writing

- Run the focused file, then `bin/ci` via the `verify` skill.
- Check `git diff --stat`: tests should carry their weight next to the code.
- Background: Martin Fowler, "Tests as data"
  (https://www.martinfowler.com/articles/tests-as-data.html); Kent Beck,
  "Passing Tests Bore Me"
  (https://kentbeck.com/summaries/passing-tests-bore-me/). Skill format
  model: ruby/rubygems `.agents/skills/run-tests`.
