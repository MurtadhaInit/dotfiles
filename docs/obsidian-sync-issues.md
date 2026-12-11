# Obsidian Sync issues in the `~/Obsidian` vault

Record of how Obsidian Sync has corrupted or deleted vault content, every known incident, and how to audit for more. Last updated 2026-12-11.

Devices as Sync names them: `MBP14` (Mac, also the only git host), `iPad`, `iPhone`.

## Problem 1: silent duplication (patch replay)

Obsidian Sync (not the git plugin) transfers patches. When an iPhone or iPad has been stale or backgrounded, its queued patch can be re-applied to a copy that already contains it. Patch application is fuzzy and context-matched, so the replay succeeds silently: no notice, discovered days or months later. Reported to Obsidian support, who pointed to a future full rewrite of Sync.

Since 1.9.x each device has Settings → Sync → **Conflict resolution**:

- "Automatically merge": silent, the risky mode.
- "Create conflict file": writes `<name> (Conflicted copy <device> YYYYMMDDHHMM).md` next to the original, so problems become visible.

Mac and iPad are on "Create conflict file" (iPad since 2026-12-11). iPhone still to switch.

What it looks like:

- A line or block re-inserted verbatim next to the original, sometimes spliced mid-line (`...191440.png|1025]]The entire IPv4 range is...`): a patch landing at a stale character offset.
- A tiny insert applied twice: heading `IPv4` became `IPv4v4`.
- A single duplicated line (list item, or a frontmatter key such as a second empty `Reference: `). Easy to miss.
- The replayed copy may be the older one. Keep the richer copy.
- One replay can hit several files in the same commit.

## Problem 2: deletions when setting up a new device

Obsidian offers no way to choose what to sync before a newly connected device starts its initial sync, so it starts with defaults (community plugins and "other file types" excluded). Turning those on while the initial sync was still running deleted files of the newly included kinds from the server, and the deletions reached the Mac. Only files the new device had already processed were hit; the rest synced normally once the option was on.

This is a hypothesis, but it fits the evidence: exactly one file of each newly enabled kind was deleted, while `k8s.drawio` in the same folder was untouched.

What it looks like, in the commits right after a device setup:

- Deleted non-note files: a `.drawio` diagram, or a plugin's `main.js` alone while its other files remain (a real uninstall removes all of them).
- The plugin dropped from `.obsidian/community-plugins.json`.
- Harmless key reordering in `.obsidian/*.json` (the new device re-saving settings).

Prevention: pause Sync as soon as the vault connects, set every option, then resume. Never change sync options while the initial sync runs. Afterwards, check the next few commits for deletions.

Evidence: Settings → Sync → **Deleted files** lists currently deleted paths with the device and age. A file restored since drops off the list, so look there before restoring. Version history is not a fallback for non-note files on iPad: opening the file only offers "open in other app".

Recovery: `git restore --source=<commit>^ -- <paths>`, then "Reload app without saving" on the Mac so its in-memory plugin list doesn't overwrite the restored `community-plugins.json`.

## Incidents

| Date | Problem | Files | What happened | Status |
|---|---|---|---|---|
| 2024-04-14 | 1 | Java.md | 16-line block duplicated | Fixed |
| 2025-04-22 | 1 | Svelte & SvelteKit.md, TV Shows (list).md | Stale 54-line copy inserted at top; one show duplicated | Fixed 2025-05-04 |
| 2025-05-02 | 1 | Resources/Spring Boot.md, Library/Books/Deep Work.md, How to Take Smart Notes.md | AmigosCode line duplicated; extra empty `Reference: ` key | Books fixed 2025-08-21; Spring Boot fixed 2026-12-10 |
| 2025-10-14 | 1 | Helix.md | 18 lines, older copy replayed | Fixed |
| 2026-07-12, 2026-08-04 | 1 | TV Shows (list).md | Single-line duplicates (July one from iPhone, so not iPad-specific) | Fixed |
| 2026-08-16 | 1 | Networking.md | 46 lines plus `IPv4v4`; sync log showed `Server pushed [iPad]` | Fixed |
| 2026-10-26 | 1 | AWS (Conflicted copy MBP14 202610262046).md | Conflict copy of AWS.md differing by 9 characters of a half-typed line; AWS.md intact | Copy deleted 2026-12-10 |
| Earlier, date unknown | 2 | A diagram | Deleted during an earlier iPad re-sync; noticed and restored right away, before git captured it | Fixed |
| 2026-12-11 | 2 | Utilities/Diagrams/Backend System Design Architectures.drawio, Style Settings `main.js` and its `community-plugins.json` entry | Deleted during iPad reinstall and initial sync (commit 22014174); the diagram is embedded in Backend System Architecture Designs.md | Restored from git (9f3f4a8a) |

The 2025-04-22 and 2025-05-02 incidents were missed by the August 2026 audit, which only looked for repeated blocks of 3 or more lines. The December 2026 single-line scan found them.

No content loss has been found. Removals that looked suspicious were deliberate edits: AWS.md SES/Step Functions steps (2025-09-21), Svelte.md replaced by a shorter note (2025-08-01), Cilium.md leftover duplicate line (2026-10-17). A full-history scan of deleted diagrams, canvases, PDFs and plugin files found nothing else unexplained.

## How to audit

Git history is the recorder. The obsidian-git plugin auto-commits from the Mac ("Auto backup … From host: MBP"); history is linear with no merges. `.gitignore` excludes only `.DS_Store`, `.trash/`, `*.drawio.bkp` and `workspace*.json`, so every note is tracked.

AI agents: the vault is read-only unless the owner explicitly approves a change. Report findings and let the owner fix notes in Obsidian.

### Problem 1: per-commit scan of modified notes

For each commit, take each modified `.md` file (`git log --raw --no-renames`, blobs via `git cat-file --batch`) and flag:

1. **Duplicated line:** an added line (8+ meaningful characters) that already existed in the old version, so its count went up.
2. **Doubled text inside a line:** within a changed line (similarity 0.6 or more to its old version), an inserted segment of 2+ characters right next to an identical segment. Catches `IPv4v4`.
3. **Reverted wording:** a line whose wording goes back to a version from the file's last 5 commits (a stale device overwriting a newer edit).
4. **Lost line:** a removed line (15+ characters) with no added line of similarity above 0.6 anywhere in the new file. Review by hand; most are deliberate edits or moves.

Then check the current vault for:

- adjacent identical lines (3+ characters)
- duplicate frontmatter keys
- canvases that don't parse as JSON
- `*Conflicted copy*` files (diff against the original at the commit that created the copy)

### Problem 2: deletions of any file type

The scan above only covers modified notes. Review deletions separately with `git log --diff-filter=D --name-only`. A lone `main.js`, or a diagram or attachment still embedded in a note, is suspicious.

### Known false positives

- `Library/` and `Clippings/`: Web Clipper repeats marketing copy (e.g. the Scanpan product note).
- Repeated code or YAML in teaching notes (Nushell, Longhorn, Kubernetes, SSH).
- Sections moved between notes, which look like exact reverts (Linux.md, Git.md, AWS.md, Nushell.md, Personal Website.md).

### Blind spots

- Commits are roughly 40+ minutes apart, so anything fixed within one window never reaches git.
- Lines under 8 characters are only covered by the adjacent-lines check.
- Sync's activity log only covers the current app session.
- The File Recovery core plugin (5-minute snapshots, 30-day retention) is the finer-grained fallback for notes.

## Fixing notes edited outside Obsidian

A file open in an Obsidian tab can have its in-memory copy overwrite an edit made on disk. After editing outside Obsidian, run "Reload app without saving".
