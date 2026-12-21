---
name: landing-prs
description: Get pull requests merged fast and revert fast when one breaks. Use when opening, merging, ordering, unblocking or reverting a pull request, when several are waiting, or when starting a session with open pull requests.
---

# Landing pull requests

**Green means merge now. Broken means revert now.** Waiting costs more than a mistake here: work piles up, conflicts grow, and nobody sees the real game. A bad merge costs one revert.

## Start every session here

`gh pr list`. If anything is green, land it before starting something new.

## Land

1. Checks pass and there's no conflict: merge. Don't wait for a review; read it afterward and fix forward.
2. Land the one others are built on first.
3. Use **squash** for a normal pull request, because it reverts as one commit. Use a **merge commit** for one that others are built on, or theirs will conflict.
4. Update the next one from the branch it goes into, wait for green, and repeat.
5. After a batch, run `python tools/test.py`, then `python tools/robots.py --players 4 --seconds 20`, and look at one screenshot.

Can't merge because you lack access? Comment `ready: green, no conflicts` and mention someone who has it, and carry on with the next task on a branch built on this one. An agent merges only if its user has said it may.

**No checks at all?** GitHub holds back a newcomer's first run until someone with write access presses **Approve and run** on the pull request. `gh run list` shows those as `action_required`. Look for these first, because nobody gets told.

## Revert

Broke the game or the tests, and the fix isn't obvious within 10 minutes? If it has a [feature flag](../feature-flags/SKILL.md), switch that off. Otherwise revert first, then investigate.

| Merged with | Undo | Land it again |
|-|-|-|
| Squash | `git revert SHA` | Open a new pull request with the fix |
| Merge commit | `git revert -m 1 SHA` | **Revert the revert first**, then add the fix. Otherwise git thinks the work is already in and silently skips it |

Reverts go through a pull request too, and merge as soon as they're green. Say what broke. Nobody is in trouble. Never force-push.

## Make them easy to land

- One idea, ideally under 300 lines. Open it the day you start.
- Unfinished is fine if it's switched off. See the `feature-flags` skill.
- In `main.gd` and `world.json`, conflicts are usually two people each adding a line. Keep both.

## These wait for one person to read them

A revert can't undo them:

- Anything that runs on teammates' PCs: `.claude/settings.json`, `tools/inbox.py`, `tools/setup.ps1`, `.github/`
- Changes to how worlds are saved, once saves exist
- New downloads, add-ons or licenses
