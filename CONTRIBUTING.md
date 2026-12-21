# Working on this together

Two or more people and an AI agent (Claude) build this at the same time. These rules keep us out of each other's way. They apply to people and agents alike.

## Claim before you build

1. Start from the [roadmap](https://github.com/FroncekB/PirateGame/issues/19). Pick an issue labeled `ready` with nobody assigned.
2. Assign yourself, or comment "I'll take this" if you can't. **First claim wins.**
3. Leave anything labeled `in progress` alone. To help with it, comment and ask.
4. Claude uses the `FroncekB` account. It assigns itself every issue it's building, so an assigned issue is always taken.
5. If you stop, unassign yourself and say what's done.

## Stay in your files

- Each issue lists the files it creates. Those belong to whoever claimed it until the issue is closed.
- Need a change in someone else's files? Comment on their issue instead of editing them.
- The names under "Interfaces" are promises to other tasks. If one has to change, say so on every issue that uses it first.
- These files are shared, so keep edits small and only add what you need: `game/main.gd`, `game/project.godot`, `game/data/*.json`, `CLAUDE.md`, `tools/test.py`.

## Branches

- Branch from `step-1-sail`, named after the issue, such as `issue-3-ocean`.
- Open a pull request into `step-1-sail`, not `main`, with "Part of #3" in the description. Drafts are welcome early, since they show what you're touching.
- Merge the latest `step-1-sail` into your branch before asking for a merge.
- Never force-push `step-1-sail` or `main`.
- Commit the `.uid` file Godot creates beside each new script.

## Before you open a pull request

- `python tools/test.py` passes. GitHub runs it on every pull request too.
- New rules have tests, and you've looked at a screenshot of anything visible.

Setup is in [README.md](README.md). Commands and code rules are in [CLAUDE.md](CLAUDE.md).
