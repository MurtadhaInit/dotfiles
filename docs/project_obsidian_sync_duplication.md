---
name: project_obsidian_sync_duplication
description: Obsidian vault (~/Obsidian) silently duplicates content when Obsidian Sync replays an already-applied patch from a stale iOS device; event log, audit method and blind spots
metadata: 
  node_type: memory
  type: project
  originSessionId: 631f38a7-8d35-4d5d-b3ee-9ab497a369b3
  modified: 2026-12-10T21:00:00.000Z
---

## Root cause

Obsidian **Sync** (not the git plugin) transfers patches. When an iPhone/iPad has been stale/backgrounded, its queued patch can be re-applied to a copy that already contains it. Patch application is fuzzy/context-matched, so the replay **succeeds silently**: no notice, discovered days or months later. Reported to Obsidian support; they pointed to a future full sync rewrite.

Since 1.9.x each device has Settings → Sync → **Conflict resolution**: "Automatically merge" (silent, the risky mode) or "Create conflict file" (writes `<name> (Conflicted copy <device> YYYYMMDDHHMM).md`). Mac (device `MBP14`) is on "Create conflict file". As of 2026-12-10 the user is switching iPhone and iPad to it too, so problems should surface as visible conflict files instead of silent merges.

## Signatures

- Line or block re-inserted verbatim next to the original, sometimes spliced **mid-line** (`...191440.png|1025]]The entire IPv4 range is...`): a patch landing at a stale character offset.
- Tiny insert applied twice: heading `IPv4` → `IPv4v4`.
- **Single** duplicated lines (list items, frontmatter keys such as a second empty `Reference: `), easy to miss.
- Replayed copy may be the *older* one; keep the richer copy (Helix.md, Svelte 2025).
- One replay can hit several files in the same commit.

## Event log

| Date | Files | What | Status |
|---|---|---|---|
| 2024-04-14 | Java.md | 16-line block duplicated | cleaned |
| 2025-04-22 | Svelte & SvelteKit.md, TV Shows (list).md | stale 54-line copy inserted at top; one show duplicated | cleaned 2025-05-04 |
| 2025-05-02 | Resources/Spring Boot.md, Library/Books/Deep Work.md, How to Take Smart Notes.md | AmigosCode line duplicated; extra empty `Reference: ` key | books fixed 2025-08-21; Spring Boot fixed 2026-12-10 |
| 2025-10-14 | Helix.md | 18 lines, older copy replayed | cleaned |
| 2026-07-12, 2026-08-04 | TV Shows (list).md | single-line dupes (July one from iPhone, so not iPad-specific) | cleaned |
| 2026-08-16 | Networking.md | 46 lines + `IPv4v4`; sync log `Server pushed [iPad]` | cleaned |
| 2026-10-26 | AWS (Conflicted copy MBP14 202610262046).md | conflict copy of AWS.md, differed by 9 chars of a half-typed line; AWS.md itself intact | user deleted copy 2026-12-10 |

The 2025-04-22 and 2025-05-02 events were missed by the 2026-08 audit (3-line threshold); found 2026-12-10 by the single-line scan below.

No content loss found in any audit. Removals that looked suspicious all turned out to be the user's own edits (AWS.md SES/Step Functions steps removed 2025-09-21; Svelte.md 919 lines replaced 2025-08-01; Cilium.md leftover duplicate line removed 2026-10-17).

## How to re-audit

Git history is the recorder: obsidian-git auto-commits ("Auto backup … From host: MBP"), linear, no merges; `.gitignore` excludes only `.DS_Store`, `.trash/`, `*.drawio.bkp`, `workspace*.json`, so every note is tracked. Read-only; never edit the vault without explicit permission.

Per commit, for each modified `.md` (`git log --raw --no-renames`, blobs via `git cat-file --batch`), flag:
1. **dup**: an added line (≥8 meaningful chars) that already existed in the old version, i.e. its count went up.
2. **intra**: within a changed line (similarity ≥0.6 to its old version), an inserted segment ≥2 chars adjacent to an identical segment (catches `IPv4v4`).
3. **undo**: a line whose wording reverts to a version from the file's last 5 commits (stale device overwriting a newer edit).
4. **lost**: a removed line (≥15 chars) with no added line of similarity >0.6 anywhere in the new file. Review by hand; most are deliberate edits or moves.

Plus on the current vault: adjacent identical lines (≥3 chars), duplicate frontmatter keys, canvases parse as JSON, and any `*Conflicted copy*` files (diff against the original at the commit that created it).

Known false positives: `Library/` and `Clippings/` (Web Clipper repeats marketing copy, e.g. Scanpan product note), repeated code/YAML in teaching notes (Nushell, Longhorn, Kubernetes, SSH), sections moved between notes (exact-blob "reverts" in Linux.md, Git.md, AWS.md, Nushell.md, Personal Website.md).

Blind spots: commits are ≥~40 min apart, so corruption the user fixed within one window is invisible; lines <8 chars only covered by the adjacency check; Sync logs are per-session only. File Recovery core plugin (5-min snapshots, 30-day retention) is the finer-grained fallback.

## Fixing

Files open as Obsidian tabs can have their in-memory buffer overwrite an on-disk edit: have the user run "Reload app without saving" after external edits. The user usually fixes notes themselves in Obsidian. See [[feedback_user_commits_themselves]].
