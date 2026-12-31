---
name: write-commit
description: Write or review a commit message for deep_research. Use when committing a change or checking a commit title and body.
---

# Write a commit

One logical change per commit. The diff shows what changed; the message
explains why it matters and what the code cannot.

## Subject

- Conventional Commit: `type: imperative summary`, or `type!:` when breaking.
- Present imperative: "Add", "Require", "Remove" — not "Added".
- Short and specific: aim for 50 characters, stay under 72.
- No trailing period.

## Body

Always include a body. Use short paragraphs (one to three sentences each),
wrapped near 72 characters, recording the thought process at the time:

- The problem or constraint that made the change necessary.
- Why this approach, and tradeoffs or consequences a reviewer should know.
- References not obvious from the code: docs, standards, issues.

Commit bodies are not change lists: do not retell the diff, list files, or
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
