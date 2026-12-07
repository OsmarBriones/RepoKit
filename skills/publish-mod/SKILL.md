---
name: publish-mod
description: Automates thumbnail verification/generation, version synchronization, CHANGELOG release promotion, packaging, Git release tagging (vX.Y.Z), and automated Thunderstore publishing via GitHub Actions and Thunderstore CLI (tcli).
---

# Publish Mod (Automated Thunderstore Release)

This skill guides agents and developers through preparing, tagging, and publishing a R.E.P.O. BepInEx mod to [Thunderstore](https://thunderstore.io/) using GitHub Actions and the official Thunderstore CLI (`tcli`).

---

## Release Pipeline Overview

```mermaid
flowchart LR
    A["1. Check / Generate Icon (256x256)"] --> B["2. Validate Manifest & README"]
    B --> C["3. Promote CHANGELOG [Unreleased] -> [X.Y.Z]"]
    C --> D["4. Package Archive (package-mod.ps1)"]
    D --> H["5. Docs & freshness audit"]
    H --> I["6. Approval gate: type aprobado"]
    I --> E["7. Commit & Tag Release (git tag vX.Y.Z)"]
    E --> F["8. Push + GitHub Release with the zip attached"]
    F --> G["9. GitHub Action uploads the zip to Thunderstore"]
```

---

## One-Time Setup: GitHub Repository Secret

Before publishing via GitHub Actions for the first time, add your **Thunderstore API Token** to your GitHub repository secrets:

1. Log in to [Thunderstore.io](https://thunderstore.io).
2. Navigate to **Settings → Teams → [Your Team] → Service Accounts**.
3. Click **Add service account** and copy the generated API token.
4. Open your mod's GitHub repository: **Settings → Secrets and variables → Actions → New repository secret**.
5. Name: `THUNDERSTORE_TOKEN`
6. Value: *(Paste your API Token)*

---

## Dependencies Come First

Thunderstore installs a mod together with the packages listed in `manifest.json`, so each of them must already be published. When a mod depends on another unpublished mod of the workspace, release that one first (its own run and its own `aprobado`), check that its page is live, and only then release the dependent mod.

`publish-mod.ps1` runs `scripts/check-dependencies.ps1` before it rewrites anything:

- **Stops** when a dependency is malformed, or its package or version is not on Thunderstore.
- **Warns** (audit item in the summary) when a newer version exists, the package is deprecated, or Thunderstore could not be reached. The agent resolves or justifies each one before asking for `aprobado`.

Run it on its own while preparing a release:

```powershell
powershell -ExecutionPolicy Bypass -File external/RepoKit/scripts/check-dependencies.ps1 -Path .
```

It cannot tell whether the mod was built against that version: compare it with the dependency's last release tag.

---

## AI Generated Category on Every Published Package

Thunderstore rejects these mods when the **AI Generated** category is missing. Before every release, check all the packages the team has on Thunderstore (charms, Pockets and every other mod), not only the one being released:

```powershell
powershell -ExecutionPolicy Bypass -File external/RepoKit/scripts/check-ai-category.ps1
```

- `OK`: it has the category and is publicly listed.
- `NO-AI`: add the category in **Manage Package** on its Thunderstore page.
- `HIDDEN`: it is not publicly listed (rejected or waiting for review). Open its page to read the reason; to get it reinstated, post in the `rejected-uploads` forum of the Thunderstore Discord (https://discord.thunderstore.io/).

`publish-mod.ps1` runs this check and turns every `NO-AI`, `HIDDEN` or `UNVERIFIED` line into an audit item. The agent lists them in the approval summary; a release is not approved while one is left unexplained. Fixing the category of another package is done by the owner on the website.

---

## Pre-Release Checklist (Executed automatically by script)

1. **Thumbnail Check (`icon.png`):**
   - Verifies `icon.png` is exactly 256x256 pixels. If missing or invalid, automatically runs `generate-procedural-icon.ps1` to generate a high-contrast theme badge.
2. **Manifest & README Validation:**
   - Ensures `website_url` is present in `manifest.json` (auto-detected from `git remote origin` if missing).
   - Verifies `README.md` has at most one `## What's new` section and that it only lists changes from the last 7 days; remove stale entries before the approval gate (the script does not check this, the agent must).
   - Verifies `manifest.json` has a clear, informative `description` (< 250 characters).
   - Ensures `README.md` contains the mandatory `## Preview` (gameplay GIF), `## How to Use` (concise player instructions), and `## Issues & Bug Reports` sections.
3. **Changelog Promotion (`CHANGELOG.md`):**
   - Automatically converts the development `## [Unreleased]` section header into `## [X.Y.Z] - YYYY-MM-DD`.
4. **Version Synchronization:**
   - Synchronizes version number across `<Version>` in `.csproj`, `version_number` in `manifest.json`, and `PluginVersion` in `[ModName]Plugin.cs`.
5. **GitHub Workflow Injection:**
   - Ensures `.github/workflows/publish.yml` is present in the mod repository and up to date.
6. **Thunderstore Category Inference & Synchronization (`categories.txt`):**
   - Automatically detects relevant Thunderstore category slugs (`mods`, `monsters`, `serverside`, `clientside`, `ai-generated`, `quality-of-life`, `weapons`, `items`, etc.) by analyzing code, architecture, and assets.
   - Always adds `ai-generated`: Thunderstore rejects these mods without the AI Generated category.
   - Saves them to `categories.txt` for transparent source control and passes them to GitHub Actions / `tcli` during publishing.

7. **Documentation and Freshness Audit (non-blocking warnings, shown in the approval summary):**
   - Warns when code files changed since the last tag but `README.md`, `ARCHITECTURE.md` or `AGENTS.md` were not touched, when `ARCHITECTURE.md` is missing, and when `## What's new` is duplicated or was not pruned.
   - Warns when `external/RepoAPI` or `external/RepoKit` is behind `origin/master`, or the mod has no `external/RepoAPI` submodule.
   - The script cannot judge whether the text is still true. Before asking for `aprobado`, the agent MUST read `README.md`, `ARCHITECTURE.md`, `AGENTS.md` and `manifest.json` against the code that changed since the last tag and either fix every stale statement (defaults, config keys, supported game version, behavior, version numbers, "not yet migrated" notes) or list the open items in the summary.

---

## Mandatory Pre-Publish Approval Gate (Written Confirmation)

Before publishing any mod or pushing release tags, the agent MUST present all relevant release information to the user and request explicit written approval:

1. **Pre-Release Summary Presentation:**
   The agent outputs a detailed summary directly in normal chat text containing:
   - Mod Name & Target Release Version (`vX.Y.Z`)
   - Manifest Description & Website URL
   - Promoted Changelog entries (`[Unreleased]` -> `[X.Y.Z]`)
   - Verified Categories (`categories.txt`)
   - Documentation and freshness audit result: every warning the script printed and how each was resolved or why it stays open
   - AI Generated audit result (`check-ai-category.ps1`): every published package of the team, with any `NO-AI` or `HIDDEN` line and what is being done about it
   - **Embedded Thumbnail Preview (`icon.png`):** Rendered visually directly in Markdown (`![Thumbnail](file:///path/to/icon.png)`) with dimensions (`256x256`), file size, and status note (custom mod artwork vs. procedural badge placeholder).
   - **Gameplay GIF Showcase Status:** Active audit of whether a gameplay demonstration GIF is present in the repository (`assets/*.gif`, root `*.gif`) or linked inside `README.md`:
     - *If present:* State the path or URL and render a preview (`![Gameplay Preview](file:///...)`).
     - *If NOT detected:* Output a conspicuous callout: `⚠️ ALERTA: No se detectó ningún GIF demostrativo en README.md ni en assets/. (Recordatorio para grabar y adjuntar video demostrativo antes de publicar).`
   - Git Tag name and commit plan
   - Complete `README.md` content (rendered in a clean quote/preview block so the user can verify the exact player-facing presentation before publishing)

2. **NO Clickable Options / NO `ask_question` Tool:**
   - **CRITICAL SAFETY DIRECTIVE:** The agent MUST NOT call `ask_question` or any UI modal tool that renders clickable options or buttons for release confirmation, strictly preventing accidental misclicks.
   - The agent MUST output regular chat markdown asking the user to manually type the exact confirmation word: `aprobado` (or type `abortar` / request adjustments).

3. **Strict Gate Condition:**
   - The agent MUST STOP its tool calls and wait for the user's manual typed response.
   - The agent will ONLY proceed to execute `publish-mod.ps1 -Confirmed` if the user's reply explicitly contains `aprobado`.
   - If the user types anything else, requests changes, or aborts, the agent must NOT publish and must address the user's feedback instead.

---

## Automated Execution

### Option 1: PowerShell Automation Script (Recommended)

Run `publish-mod.ps1` from the mod repository root:

```powershell
powershell -ExecutionPolicy Bypass -File external/RepoKit/skills/publish-mod/scripts/publish-mod.ps1 `
  -ModPath . `
  -Version 1.0.0
```

**Parameters:**
- `-ModPath`: Target mod root directory (default `.`).
- `-Version`: Optional explicit version string (e.g. `1.1.0`). If omitted, uses current manifest version or bumps according to `-Bump`.
- `-Bump`: Semantic version bump level: `patch` (default when current version is already tagged), `minor` (resets patch to 0), or `major` (resets minor and patch to 0).
- `-SkipPush`: Prepares release, packages zip, and tags `vX.Y.Z` locally without pushing to GitHub.
- `-LocalPublish`: Directly executes `tcli publish` on your local machine using `$env:THUNDERSTORE_TOKEN`.

---

## Gameplay Demo GIF Automation

To convert a gameplay recording (`.mp4`) into an optimized GIF and automatically wire it into `README.md`:

### PowerShell Wrapper:
```powershell
powershell -ExecutionPolicy Bypass -File external/RepoKit/skills/publish-mod/scripts/convert-preview-gif.ps1 `
  -VideoPath "C:\path\to\gameplay_recording.mp4" `
  -OutputGif "assets/preview.gif" `
  -MaxWidth 600 `
  -Fps 12 `
  -MaxDuration 10
```

### Python Direct:
```bash
python external/RepoKit/skills/publish-mod/scripts/process-preview-gif.py \
  -i "C:/path/to/gameplay_recording.mp4" \
  -o "assets/preview.gif" \
  -w 600 -f 12 -d 10
```

This script:
1. Samples the video at 12 FPS and resizes to 600px width.
2. Applies color palette quantization and dithering for high visual fidelity.
3. Saves to `assets/preview.gif`.
4. Automatically injects or updates a `## Preview` section in `README.md` with `![Gameplay Preview](assets/preview.gif)`.

---

## Output Verification

After pushing tags, verify execution:

1. Open your GitHub Repository → **Actions** tab.
2. Observe the `Publish to Thunderstore` workflow running.
3. Once completed, visit your package page on Thunderstore to verify the release upload.
