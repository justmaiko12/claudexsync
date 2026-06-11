---
name: claudex-sync
description: ClaudexSync — keep Claude Code and OpenAI Codex running as one system. Mirrors skills between ~/.claude/skills and ~/.codex/skills, and merges/syncs agent instruction files (CLAUDE.md ↔ AGENTS.md) so both agents share the same brain. Use whenever the user installs or creates a new skill and wants it in both agents, says "sync skills", "claudex sync", "sync my agents", "copy this skill to codex/claude", "merge my CLAUDE.md and AGENTS.md", or asks why a skill or instruction works in one agent but not the other. Also use proactively right after creating a new skill, by offering to sync it.
---

# ClaudexSync

## Why this works

Claude Code and OpenAI Codex are more alike than different:

- **Skills**: both discover folders containing a `SKILL.md` with `name:` and `description:` frontmatter — Claude in `~/.claude/skills/`, Codex in `~/.codex/skills/`. Same format, different home.
- **Instructions**: both read a Markdown instruction file — Claude reads `CLAUDE.md`, Codex reads `AGENTS.md`. Same idea, different filename.

So "one system, two models" is achievable with a copy, a merge, and a symlink. This skill does all three.

## Locations

| | Claude Code | Codex |
|---|---|---|
| Skills (personal) | `~/.claude/skills/<name>/` | `~/.codex/skills/<name>/` |
| Skills (project) | `<project>/.claude/skills/<name>/` | `<project>/.codex/skills/<name>/` |
| Instructions (global) | `~/.claude/CLAUDE.md` | `~/.codex/AGENTS.md` |
| Instructions (project) | `<project>/CLAUDE.md` | `<project>/AGENTS.md` |
| Plugin skills | `~/.claude/plugins/cache/*/skills/` | read-only source; copy out, never edit in place |

## First run: offer to sync the existing library

The first time this skill is used, check whether the user has both agents and a backlog of unsynced skills. If `~/.codex/skills` exists, diff both directions and present the lists:

```bash
echo "In Claude only:"; comm -23 <(ls ~/.claude/skills | sort) <(ls ~/.codex/skills | sort)
echo "In Codex only:";  comm -13 <(ls ~/.claude/skills | sort) <(ls ~/.codex/skills | sort)
```

Let the user pick what to backfill rather than copying everything — every skill's description loads into the agent's context each session, so mirroring a large library wholesale makes both agents slower and worse at picking the right skill. Recommend syncing the skills they actually use in both tools, then offer the auto-sync watcher (below) for everything they add from now on. Offer the instruction-file sync (below) in the same pass.

## Auto-sync new skills (macOS)

To mirror every NEW skill automatically — added in either agent, by any means — install the bundled watcher:

```bash
bash <skill-dir>/scripts/install-autosync.sh
```

This loads a launchd agent that watches both skill folders and runs `scripts/sync-skills.sh` on any change. The script snapshots a baseline on first run and only mirrors skills added after that, so it never floods either side with the other's history. It skips a denylist (`skill-creator` and anything you add to `DENYLIST` in the script) and logs to `~/.local/state/skill-sync/sync.log`. Auto-synced copies are verbatim — if one misbehaves in the other agent, run the adaptation pass below on it. Uninstall with `launchctl unload ~/Library/LaunchAgents/com.maikolabs.claudexsync.plist`.

## Sync instructions: CLAUDE.md ↔ AGENTS.md

The goal: edit instructions once, both agents obey. The mechanism is a merge followed by a symlink, so the two filenames literally point at the same content forever.

For each pair — global (`~/.claude/CLAUDE.md` + `~/.codex/AGENTS.md`) and per-project (`CLAUDE.md` + `AGENTS.md` in the project root):

1. **Only one exists** → create the other as a symlink to it:
   ```bash
   ln -s CLAUDE.md AGENTS.md   # project root example
   ```
   Done — they can never drift again.

2. **Both exist, identical content** → keep one as the canonical file, replace the other with a symlink to it.

3. **Both exist, different content** → this is a real merge, do it with care:
   - Read both files fully. Back up both first (`<file>.pre-claudexsync`).
   - Produce a merged document that keeps every unique instruction from each. Where they genuinely conflict (e.g., different commit-message rules), surface the conflict to the user and ask which wins — never pick silently.
   - Keep truly agent-specific guidance under clearly labeled headings (`## Claude Code only`, `## Codex only`) — each agent reads the whole file and naturally ignores the other's section.
   - Show the user the merged result before writing anything.
   - Write the merge to the canonical file, replace the other with a symlink, and verify with `cat` through the symlink.

Which file is canonical doesn't matter technically — prefer whichever the user edits more (for most people that's `CLAUDE.md` in projects, since editors and `/init` target it).

**Symlink caveat**: in a shared git repo, a symlinked AGENTS.md commits fine on macOS/Linux but can confuse Windows collaborators. For shared repos, offer the alternative of keeping both real files and re-running this sync to re-merge after edits.

## Workflow (manual sync of a specific skill)

1. **Identify what to sync.** A specific skill name, or "all". For "all", diff the two directories first and present the list of missing skills before copying — the user may not want agent-internal or plugin-coupled skills duplicated.

2. **Copy the whole skill folder** (SKILL.md plus any `scripts/`, `references/`, `assets/`):
   ```bash
   cp -R ~/.claude/skills/<name> ~/.codex/skills/<name>
   ```
   If the target already exists, diff before overwriting and back up the old version to `~/.codex/skills/.backup-<name>-<date>` rather than clobbering — the other copy may have drifted intentionally.

3. **Adapt agent-isms.** Read the copied SKILL.md and fix anything the target agent can't act on. Scan for candidates:
   ```bash
   grep -nE "TodoWrite|AskUserQuestion|Skill tool|subagent|Task tool|claude -p|Claude Code|allowed-tools|\\$ARGUMENTS" <target>/SKILL.md
   ```
   Apply judgment, not find-and-replace:
   - **Tool names** — `TodoWrite` → "your plan/todo tracking", `AskUserQuestion` → "ask the user". Describe the action, not the tool.
   - **"Claude" as the actor** — change to "you"/"the agent" so instructions read naturally in any harness. Leave "Claude" alone when it genuinely means the Anthropic product.
   - **Subagent/parallel-agent instructions** — Codex has no Task-tool fan-out; rewrite as sequential steps or mark the step optional.
   - **Cross-skill references** (`use the X skill`) — only valid if X is also synced; sync the dependency or inline the essential instruction.
   - Pure knowledge/reference skills usually need zero edits.

4. **Verify.** Frontmatter parses (first line `---`, has `name:` and `description:`) and the folder arrived intact.

5. **Report.** What was synced, what was adapted and why, anything skipped. New skills are picked up at the agent's next session start.

## Reverse direction

Everything runs both ways (Codex → Claude too). The adaptation pass inverts: generic phrasing can stay, but if a skill would benefit from Claude-specific tools (TodoWrite checklists, AskUserQuestion options, subagent fan-out), mention the opportunity rather than silently rewriting.

## What not to sync

- **Plugin-namespaced workflow skills** (`superpowers:*`, `gsd:*`, etc.) — they depend on their plugin's agents, hooks, and state directories; the SKILL.md alone won't function. Suggest a native equivalent for the other agent instead.
- **Skills wired to one agent's infrastructure** (hooks in settings.json, MCP servers configured in only one agent) — sync only if the dependency exists on both sides, and say so either way.
