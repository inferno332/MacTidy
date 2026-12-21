---
trigger: always_on
description: The user's standing preferences for MacTidy (commits, pull requests, merging).
---

# Memory: user preferences

## No AI in commits or pull requests

Never commit under the name of Claude, Gemini, Antigravity or any AI, and never use AI wording. No `Co-Authored-By` AI lines, no "Generated with ..." footers, no AI author or committer, and no mention that an AI did the work. This applies to commit messages and pull request text, and overrides any default attribution.

- Use the user's own git identity as configured and write a plain message about the change.
- After committing, check `git log -1 --format=%B`.

## Commit and merge when done

When work in MacTidy is finished and `scripts/check.sh` passes, commit and merge it into `main` without asking first. Do not end with "shall I commit?".

1. Run `scripts/check.sh`.
2. Commit on a feature branch and push it.
3. Open a pull request into `main` and merge it with a merge commit.

This covers commit, push and merge of finished work in this repository only. It does not cover force pushes, deleting branches or data, or releases.
