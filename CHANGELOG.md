# Changelog

## [Unreleased]

- Added the **AI Generated audit**: `scripts/check-ai-category.ps1` lists every package the team has on Thunderstore (charms, Pockets and every other mod) and flags any without the `ai-generated` category (`NO-AI`) or missing from the public listing, i.e. rejected or under review (`HIDDEN`). `publish-mod.ps1` runs it before every release and always adds `ai-generated` to `categories.txt`; the `publish-mod` skill documents the step and how to get a rejected package reinstated. Prompted by Gold Fish and Gold Tooth being rejected for missing the category.

- `publish-mod.ps1` no longer stops after a successful `git push` under Windows PowerShell 5.1 (git's progress text on stderr was treated as an error, so the GitHub release was never created). The push is now judged by its exit code.

- Added the **dependency check**: `scripts/check-dependencies.ps1` asks Thunderstore about every dependency in `manifest.json`; `publish-mod.ps1` runs it first and stops when one is not published (newer versions, deprecated packages and an unreachable Thunderstore are audit warnings). The `publish-mod` skill documents that dependencies are released first. Prompted by the first release of a mod that depends on another unpublished mod.

- `create-charm` rule: a charm whose power depends on an event that can be waited for (an extraction point completing) must be a *charging* charm (`Charm.EnableCharge`, `CharmsApi.ChargeOf`/`ConsumeCharge`), so it cannot be pocketed only at the last second. First user: the Goblet.

- Added the **runtime hygiene check** (`references/runtime-hygiene.md`): a short review every mod passes before it is finished (references released when a level ends, work throttled or event-driven, no allocations in hot paths, UI touched only on change, everything restored when the effect stops). Wired into `REPO_MODS_WORKSPACE.md` (completion checklist item 8), `develop-mod`, the plan template ("Runtime Hygiene Check"), the tasks template (T013) and `create-charm`; new pitfall P-010. Charm mods get `Charm.OnLevelEnded` from CharmCore and two automatic tests in `CharmRulesTests` (no static field holding game objects, no scene-wide `Find...` calls; exceptions need `// hygiene-ok: <reason>`). Prompted by a native crash when leaving a level that could not be traced to a mod.

- `create-charm`: continuous wear must be quiet (`Charm.WearForSeconds`, or `WearValuable(..., quiet: true)` for host effects). Found with the Glowing Jar, whose per-second wear made the game's break sound tick all the time; CharmCore now applies continuous wear without the break sound, smoke and floating number.

- Standardised the `Debug.SpawnNow` switch for every charm: CharmCore binds it with `DebugMode` and, while a level runs and `DebugMode` is on, places the charm's valuable near the player when it is turned on, then turns it off (the charm's config file is re-read about once a second, so editing the file or using an in-game config menu both work). The `create-charm` template (README, QA battery) and its `CharmRulesTests` now require `SpawnNow` to be documented, so new charms cannot skip it.

- Fixed `create-mod.ps1` writing the Spec-Kit feature folder into whichever repository was the current folder when it ran (it now runs the Spec-Kit script from the new repository). Found while creating 17 charm repositories from inside a sibling repository.

- Added the **configuration types gate**: every configuration variable is analysed before it is added (type, unit, valid values) and numeric settings must declare an `AcceptableValueRange`/`AcceptableValueList`. New `scripts/check-config-types.ps1` audits any mod or the whole workspace (errors for numeric settings without a range, review notes for unclear types and for ranges that start below zero, opt-out with `// config-range-ok: <reason>`); `publish-mod` runs it and blocks a release on errors; the plan template has a "Configuration Types Check" section and the tasks template a T011 gate; `develop-mod` and `REPO_MODS_WORKSPACE.md` document it; new pitfall P-009. Charm mods get a `ConfigRulesTests` test that runs the script. The first audit of the workspace found one real gap (RepoAPI `ModConfig` item weights), now limited to 0..12.

- Added the `create-charm` skill (`skills/create-charm/`): scaffolds a `Charm<Valuable>` mod on top of Pockets and CharmCore from a template that already follows the **charm rules** (registered through `CharmsApi`, which gives every charm the `Debug.DebugMode` setting that places its valuable on the floor at level start; debug detail only through `Charm.LogDebug`; Pockets and CharmCore dependencies; `DebugMode` documented in the README and used by the QA battery; a game-contract test). The rules are checked by `CharmRulesTests` in each charm's test project, so a charm that breaks one fails `dotnet test`. Documented in `REPO_MODS_WORKSPACE.md`. Verified with a dry run (builds, 6 tests pass, and the logger rule fails when violated).

- `deploy-device` gained `sync-mods.ps1`: installs the Thunderstore mods of a profile on this machine into a device's r2modman profile (folders, package cache and `mods.yml` entries), skipping deprecated mods (checked with the Thunderstore API) and keeping disabled mods disabled; it refuses to run while r2modman or the game is open on the device. The device status now lists the installed mods and whether r2modman is running. Verified on a real device.
- Added the `deploy-device` skill (`skills/deploy-device/`): register another Windows machine, prepare it (installs r2modman with winget when missing, checks the game and the profile), deploy mod builds to its r2modman profile over key-based SSH with hash verification, and fetch its BepInEx log. One-time device setup script (`setup-device.ps1`, key logins only, local subnet and Private networks only, `-Remove` to undo). Device registry stored outside the repositories. A single bootstrap command per new device (`register-device.ps1 -PrintBootstrap`) that also installs r2modman and prints a registration code (`register-device.ps1 -Code ... -Prepare` registers the device by itself, keeps alternate addresses, and creates the r2modman profile from the controller's BepInEx files with `prepare-device.ps1 -SeedProfile`). Verified on a real second machine (registration code, SSH, device setup, preparation with profile seeding, deploy with hash check); r2modman accepting a seeded profile, the winget install path and `-Remove` are not yet verified. Remote scripts run with the execution policy bypassed for their own process, because Windows blocks unsigned scripts by default.
- The known pitfalls list now has an **inclusion filter** (only what is hard to notice, critical, recurring or costly to rediscover, and actionable; never compiler errors, one-off bugs or cosmetic issues), a duplicate rule (extend instead of adding), and an automatic capture flow: candidates are noted in the feature's `research.md` "Pitfall candidates" when they happen and promoted at the quality gate. Added P-006 (hard-coded game content lists go stale after updates). Documented in `known-pitfalls.md`, `develop-mod`, `REPO_MODS_WORKSPACE.md` and the tasks template.
- Added `references/known-pitfalls.md`, a list of problems that already happened in mods (uncontrolled growth of the game's item lists, shop items inheriting a battery, singleplayer view ids, a locked deployed DLL, extraction haul list), and a **known pitfalls gate**: compare each development against it while planning (`plan.md` section "Known Pitfalls Check") and before finishing. Wired into `REPO_MODS_WORKSPACE.md` (completion checklist), the `develop-mod` and `refine-mod-concept` skills, and the plan template.
- Added the **develop continuously** rule: mods are built end to end without stopping after each phase; errors are fixed autonomously; the human is interrupted only for critical matters, and in-game checks are batched into one checklist at the end. Documented in `REPO_MODS_WORKSPACE.md` and the `develop-mod` skill.
- Added the **minimum install footprint rule**: a mod requires as few players as possible to install it, but only while the loss for players without it is purely cosmetic; any functional loss makes it Category 2. Documented in `REPO_MODS_WORKSPACE.md`, `REPO_MODS_METHODOLOGY.md` §6.2.2 and the `refine-mod-concept` skill.
- Added the **repository naming and topics** rule: new mods use the repository/folder name `REPO-<ModName>` (package name, assembly and GUID stay `<ModName>`), and every workspace repository carries the GitHub topic `repo-mod`. `create-mod.ps1` creates `REPO-<ModName>` and adds the topics; `publish-mod.ps1` now takes the GitHub repository name from the `origin` remote instead of assuming it equals the package name. Documented in `REPO_MODS_WORKSPACE.md`, `REPO_MODS_METHODOLOGY.md` §1.1 and the `create-mod` skill. Existing repositories keep their names; a GitHub organization was considered and not adopted.
- Fixed `publish-mod.ps1` aborting in the documentation audit on repositories without tags (`git describe` stderr was treated as a fatal error). The audit also compares only committed changes since the last tag, so the release version bump no longer counts as a code change, and it is skipped when there is no tag.
- `publish-mod` now runs a documentation and freshness audit before the approval gate: warns about code changes without README/ARCHITECTURE/AGENTS updates, missing `ARCHITECTURE.md`, unpruned `## What's new`, and RepoAPI/RepoKit submodules behind `origin/master`; the agent must verify the docs against the code and report each item in the pre-release summary. The skill's pipeline diagram now matches the real order (approval gate, then tag, Release with zip, Actions upload).

- `scripts/check-submodule-drift.ps1` now flags a mod as a possible release only when files other than changelog, docs, agent guidance, submodule pointers and packaging config changed after its last tag, or when its `[Unreleased]` changelog section has entries.
- Added **Commit and push policy** to `REPO_MODS_WORKSPACE.md`: commit and push verified changes to `master` by default (releases still need `aprobado`), submodules first, never force-push, and end each turn with a repository status line.
- `scripts/check-submodule-drift.ps1` now also reports uncommitted files, unpushed commits and commits since the last tag per repository.
- Added **RepoAPI reuse gate** to the "Before completion" checklist in `REPO_MODS_WORKSPACE.md`: every mod change must record whether its logic goes to `RepoAPI`, stays in the mod, or is listed under the new "Promotion candidates" table in `RepoAPI/README.md`.
- Added `scripts/check-submodule-drift.ps1`: read-only report of the `RepoAPI`/`RepoKit` revision each mod pins and how far behind `origin/master` it is.
- Added README **`## What's new`** policy (`REPO_MODS_METHODOLOGY.md` §7.2, `REPO_MODS_WORKSPACE.md`, `publish-mod` skill): a single section, only changes from the last 7 days, pruned on every release.
- Added `decompile-game` skill (`RepoKit/skills/decompile-game/SKILL.md`) and script `decompile-game.ps1`:
  - Re-decompiles `Assembly-CSharp.dll` with `ilspycmd`, diffs it against the previous output and reports which Harmony-patched types used by the mods changed after a game update.
- Added **Multiplayer Authority & Network Architecture Standards** in `REPO_MODS_METHODOLOGY.md` §6.2.2 and `RepoKit/skills/refine-mod-concept/SKILL.md`:
  - Formalized the 3-tier networking scope classification: Category 1 (True Host-Only), Category 2 (Client-Synced), and Category 3 (Asymmetric Hybrid / Graceful Degradation).
  - Instituted the mandatory **4-Question Network Feasibility Gate** (evaluating input hooks, native RPC serialization, state machine dimensionality, and unequip/drop lifecycle side-effects) to prevent desynchronization when designing Host-Only mods.
- Enhanced **Pre-Release Approval Gate Media Audit & Gameplay GIF Automation** in `publish-mod` skill:
  - Agents must visually render the mod's thumbnail (`icon.png`) in Markdown and audit/report the presence of a gameplay showcase GIF in `README.md` and repository before requesting release confirmation (`aprobado`).
  - Added thumbnail metadata and gameplay GIF detection warning to `publish-mod.ps1` console summary.
  - Added Python converter script `process-preview-gif.py` and PowerShell wrapper `convert-preview-gif.ps1` to convert `.mp4` gameplay recordings into optimized GIFs and automatically inject the `## Preview` section into `README.md`.
- Added **Multiplayer Scope Disclosure Standards in `README.md` & `manifest.json`** in `REPO_MODS_METHODOLOGY.md` §7.2.1 and `refine-mod-concept` skill:
  - Established standardized description phrasing per scope category for `manifest.json` (< 250 chars).
  - Defined the mandatory GitHub alert callout template for Category 3 (Asymmetric Hybrid) mods in `README.md` comparing Vanilla client gameplay vs. Enhanced client audiovisuals without technical engine jargon.
  - Agents must present a complete pre-release summary (including the full player-facing `README.md` content) and strictly require manual user typed confirmation (`aprobado`) before tagging/pushing releases, preventing accidental releases by forbidding clickable UI option modals (`ask_question`).
  - Added `-Confirmed` switch to `publish-mod.ps1` with interactive `Read-Host` confirmation prompt when executed manually.
- Added canonical item shop prices and economics reference in `RepoKit/references/item-prices.md`:
  - Documents all 59+ game items with their English/Spanish names, internal keys, categories, base `[valueMin, valueMax]` ranges, and resulting shop price ranges (`$K`).
  - Formalizes shop pricing formulas from `ItemAttributes` and `ShopManager`, including dynamic scaling rules for player upgrades (+50% per purchase), health packs (+5% per level), and power crystals (+20% per level).
- Added `refine-mod-concept` skill (`RepoKit/skills/refine-mod-concept/SKILL.md`):
  - Cyclical Q&A clarification loop to refine raw mod ideas into unambiguous specifications (gameplay, networking, config, audio/visual feel, edge cases, naming).
- Added `create-mod` skill (`RepoKit/skills/create-mod/SKILL.md`) and automation script `create-mod.ps1`:
  - Scaffolds mod from `repo_mod_template` with `dotnet new repo-mod`.
  - Automatically initializes Git (`master`), links `RepoAPI` and `RepoKit` git submodules, and creates public GitHub repository with `THUNDERSTORE_TOKEN` secret.
- Added `develop-mod` skill (`RepoKit/skills/develop-mod/SKILL.md`):
  - Autonomous end-to-end mod development cycle using Spec-Kit (`plan.md`, `tasks.md`, C# code implementation, Harmony hooking, iterative compilation, and documentation updates).
  - Designed for autonomous technical execution, escalating only design/gameplay ambiguities or irreconcilable blockers to the human developer.
- Established **Cross-Platform & Multi-Machine Portability Policy** in `REPO_MODS_METHODOLOGY.md` §12 and `REPO_MODS_WORKSPACE.md`:
  - Enforced dynamic PowerShell engine resolution (`pwsh` preferred, fallback to `powershell`) across all scripts and skills.
  - Mandated path neutrality (no hardcoded personal absolute paths, cross-platform slashes and `Join-Path`).
  - Required graceful degradation for optional tools and environment tokens.
- Fixed UTF-8 BOM emission in `publish-mod.ps1` and `package-mod.ps1` by enforcing `[System.Text.UTF8Encoding]::new($false)` to prevent Thunderstore HTTP 400 rejection on `CHANGELOG.md` and `manifest.json`.
- Architected GitHub Actions release bridge in `publish.yml` and `publish-mod.ps1`: locally packages verified mod zip with game assemblies, creates GitHub Release, and delegates cloud Thunderstore publishing to GitHub Actions via release asset download.
- Improved working tree hygiene in `publish-mod.ps1` by generating `thunderstore.toml` strictly inside `dist/` only during `-LocalPublish`, wrapped in a guaranteed `try ... finally` cleanup block, and adding `thunderstore.toml` to `.gitignore` templates to prevent untracked artifacts.
- Implemented automatic Thunderstore category inference and synchronization (`categories.txt`):
  - Automatically deduces community category slugs (`mods`, `monsters`, `serverside`, `clientside`, `ai-generated`, `quality-of-life`, etc.) based on mod code, architecture, and asset analysis.
  - Passes categories to `GreenTF/upload-thunderstore-package` in `publish.yml` and injects them into `thunderstore.toml` for `-LocalPublish`, eliminating manual category editing on Thunderstore.
- Added `clean-mod` skill (`RepoKit/skills/clean-mod/SKILL.md`) and automation script `clean-mod.ps1`:
  - Removes compiled mod deployment copies (`.dll`, `.pdb`, folders, and optional `.cfg` configs) from Steam and/or r2modman game directories.
  - Supports configurable targeting via `-Target All` (default), `-Target Steam`, or `-Target R2` (with `-Profile <Name>|All`).
- Added root workspace skill entry points under `.agents/skills/create-mod/`, `.agents/skills/refine-mod-concept/`, `.agents/skills/develop-mod/`, and `.agents/skills/clean-mod/`.

## 1.7.0 — 2026-09-25

- Formalized distinction between human developer Author name (`Osmar Briones`) and technical reverse-DNS identifier (`com.osmar`) in `REPO_MODS_METHODOLOGY.md` §7.1 and `REPO_MODS_WORKSPACE.md`:
  - Developer name (`Osmar Briones`): used in `README.md` credits, `<Authors>` tag in `.csproj`, and packaging metadata.
  - Technical reverse-DNS ID (`com.osmar`): reserved exclusively for BepInEx `PluginGuid`, config file names (`BepInEx/config/com.osmar.<ModName>.cfg`), and code namespaces.
- Established documentation audience separation in `REPO_MODS_METHODOLOGY.md` §7.2:
  - `README.md` is Thunderstore player-facing: the `## Features` section must focus purely on player experience and gameplay mechanics in accessible language.
  - Internal Unity engine terminology, hook/patch targets (`EnemyDirector.Start`, `TruckSafetySpawnPoint`, etc.), and code architecture are strictly forbidden in `README.md` and belong in `ARCHITECTURE.md`.
- Updated `skills/package-mod` checklist and `package-mod.ps1` script to validate `<Authors>` metadata and warn on `com.osmar` or unreplaced template placeholders in `README.md`.

## 1.6.0 — 2026-09-25

- Added shared agent skills in `skills/`:
  - `package-mod`: Thunderstore package automation and pre-release validation (`manifest.json`, `icon.png`, `README.md`, `CHANGELOG.md`, `.dll`).
  - `generate-thumbnail`: 256x256 mod icon generation via multimodal prompt (`generate_image`) or procedural hazard badge script.
- Documented level lifecycle hooks in `REPO_MODS_METHODOLOGY.md` §6.2.1 (`EnemyDirector.Start` vs `RoundDirector.StartRoundLogic`).
- Documented Spec Kit development and constitution binding in `REPO_MODS_METHODOLOGY.md` §7.1.

## 1.5.0 — 2026-09-25

- Defined the workspace modern coding standards in `REPO_MODS_METHODOLOGY.md` §6
  (no `_` or `s_` prefixes, clean PascalCase/camelCase, `internal` scoping by
  default, modern C# idioms, and BepInEx logging rules).
- Updated `REPO_MODS_WORKSPACE.md` coordination rules to enforce §6 coding standards.

## 1.4.0 — 2026-09-25

- Defined the workspace testing strategy in `REPO_MODS_METHODOLOGY.md` §8
  (Tier 1: decoupled unit tests via `dotnet test`, Tier 2: Harmony reflection
  contract verification, Tier 3: in-game test harness / fast debug triggers).
- Updated `REPO_MODS_WORKSPACE.md` testing decision and migration status.

## 1.3.0 — 2026-09-25

- Renamed the repository from `repo-mods-guidance` to `RepoKit`, consistent
  with `RepoAPI`. Consuming mods must re-register the submodule at
  `external/RepoKit` (GitHub redirects the old clone URL, but the local path
  and `.gitmodules` entry must be updated by hand).

## 1.2.0 — 2026-09-25

- Documented the exact once-per-task synchronization commands.

## 1.1.0 — 2026-09-25

- Added the mandatory once-per-task shared-guidance synchronization gate.

## 1.0.0 — 2026-09-25

- Established the dedicated repository for REPO Mods shared guidance.
- Added the workspace context, development methodology, version marker, and
  cross-project documentation maintenance rules.
- Defined the once-per-task guidance synchronization gate for consuming mods.
