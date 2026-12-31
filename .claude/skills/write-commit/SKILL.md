---
name: write-commit
description: Write or review a commit message for deep_research. Use when committing a change or checking a commit title and body.
---

# Write a commit

The diff shows what changed; the commit body explains the reasoning so other
engineers can grok why the change exists.

## Subject

Conventional Commit subject in the present imperative, short, `!` when
breaking.

## Body

Always include a body. Use short paragraphs recording the thought process at
the time:

- The problem or constraint that made the change necessary.
- Why this approach, and tradeoffs or consequences a reviewer should know.
- References not obvious from the code: docs, standards, issues.

The body is for other engineers to understand the reasoning behind the
change. It is not a change list: do not retell the diff, list files, or
enumerate what changed. Leave that to the diff. `Co-Authored-By` is for
genuine human co-authors; never add a coding agent.

## Example

```text
fix: limit Dependabot to GitHub Actions

Dependabot's Bundler updater needs a committed Gemfile.lock, and this gem
intentionally does not commit one, so the entry could not work. Action pins
still need routine updates.

See https://guides.rubygems.org/ci/
```
