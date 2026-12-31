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

Leave it out when the subject says enough. Otherwise use short paragraphs
(one to three sentences each), wrapped near 72 characters, covering:

- The problem or constraint that made the change necessary.
- Tradeoffs or consequences a reviewer should know.
- References not obvious from the code: docs, standards, issues.

Do not retell the diff, list files, or enumerate what changed. If the body
needs a change list, split the commit. Never add a `Co-Authored-By` trailer.

## Example

```text
fix: limit Dependabot to GitHub Actions

Dependabot's Bundler updater needs a committed Gemfile.lock, and this gem
intentionally does not commit one, so the entry could not work. Action pins
still need routine updates.

See https://guides.rubygems.org/ci/
```
