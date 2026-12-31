---
name: write-tests
description: Write or review Minitest tests for deep_research. Use when adding tests, changing behavior, or checking a diff for ceremonial tests.
---

# Write behavior tests

Read the architecture plan entry you are implementing. The test policy is in
`AGENTS.md`: every test must fail if our implementation changes in a
plausible way.

## Example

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

Background: Martin Fowler, "Tests as data"
(https://www.martinfowler.com/articles/tests-as-data.html).
