# REPO Mods — Shared Workspace Context

This is the canonical source of workspace context for every AI agent working
under `REPO_Mods/`, including Claude Code, Codex, Gemini CLI, and Google
Antigravity. Project-level `CLAUDE.md`, `AGENTS.md`, and `GEMINI.md` files
deliberately point here instead of copying shared rules.

Keep this document accurate when a workspace-wide architectural decision,
project inventory, build convention, or coordination rule changes. Do not
fork its content into tool-specific instruction files.

## What this workspace is

A collection of **independent** BepInEx 5.x mods for the Unity game **R.E.P.O.**, plus one shared library and some non-project material, all living as sibling folders on this machine. This is **not a monorepo** — each mod is its own standalone git repository that must build on its own after a normal `git clone`. `REPO_Mods/` itself is a plain folder, not a git repo.

Full rationale and the complete convention (folder layout, naming, docs standard, migration plan) live in [REPO_MODS_METHODOLOGY.md](REPO_MODS_METHODOLOGY.md) — read it before restructuring anything here. This file is the short version plus the lessons already learned.

## Layout

```
REPO_Mods/
├── EnemyDrops/                 independent git repo — migrated to the current convention (pilot)
├── DucksEveryWhere/            independent git repo — generated from template, migrated
├── ExtractionPointReward/      independent git repo — migrated to the current convention
├── StartWithRandomWeapon/      independent git repo — not yet migrated
├── StealLifeFromMonsters/      independent git repo — generated via create-mod, Spec-Kit ready
├── TumbleAttackStun/           independent git repo — not yet migrated
├── RepoAPI/                    independent git repo — shared library (see below)
├── repo_mod_template/          independent git repo — dotnet new template (repo-mod)
├── reference/                  not a git repo — decompiled source / extracted assets (read-only)
├── sandbox/                    not a git repo — throwaway/experimental code
├── RepoKit/                     independent git repo — canonical shared guidance
│   ├── REPO_MODS_WORKSPACE.md
│   ├── REPO_MODS_METHODOLOGY.md
│   ├── skills/
│   │   ├── package-mod/        Thunderstore packaging & validation
│   │   ├── generate-thumbnail/ 256x256 icon generation & processing
│   │   ├── publish-mod/        Changelog promotion, git tag & automated publish
│   │   ├── refine-mod-concept/ Cyclical concept refinement & scoping
│   │   ├── create-mod/         Mod scaffolding, GitHub repo, submodules & Spec-Kit
│   │   ├── develop-mod/        Autonomous Spec-Kit development loop & implementation
│   │   ├── create-charm/       New Charm<Valuable> mod from the charm template (debug mode, rules test)
│   │   └── deploy-device/      Deploy builds to another test machine over SSH and read its log
│   ├── references/
│   │   ├── item-prices.md      canonical item shop prices & economic reference (59+ items)
│   │   └── known-pitfalls.md   problems that already happened in other mods; check it when planning and before finishing
│   ├── VERSION.md
│   └── CHANGELOG.md
└── AGENTS.md / GEMINI.md / CLAUDE.md
                                workspace compatibility entry points
```

## Core decisions already made

- **One git repo per mod**, flat (no `<ModName>/<ModName>/` nesting — that came from `repo_mod_template`'s old `preferNameDirectory: true`, now fixed).
- **Immediate Public Git Repository Creation & Secret Provisioning:** Whenever creating or starting work on a new mod, the **very first step** before writing feature code is to initialize a git repository and publish it publicly on GitHub (`https://github.com/OsmarBriones/<ModName>`). If `$env:THUNDERSTORE_TOKEN` is present in the developer's environment, automatically configure the repository secret via GitHub CLI (`gh secret set THUNDERSTORE_TOKEN --body "$env:THUNDERSTORE_TOKEN"`). Set `"website_url": "https://github.com/OsmarBriones/<ModName>"` in `manifest.json` immediately.
- **Repository naming and topics:** new mods use the repository and folder name `REPO-<ModName>` (`<RepoName>` in the docs); the package name, assembly, namespace and GUID stay `<ModName>`. Existing repositories keep their names. Every repository of the workspace carries the GitHub topic `repo-mod` (see `REPO_MODS_METHODOLOGY.md` §1.1). Where a document says `https://github.com/OsmarBriones/<ModName>`, read `<RepoName>`. GitHub organizations were considered and not adopted for now.
- **Minimum install footprint:** a mod requires as few players as possible to install it, but only while what a player without it loses is purely cosmetic. If anything functional would be lost (a trigger, state the player needs, a mechanic that affects them), all players install it (Category 2). Details and examples in `REPO_MODS_METHODOLOGY.md` §6.2.2.
- **Develop continuously:** when building a mod, run the whole plan from start to finish without stopping after each phase to ask for confirmation or to review details. Fix build and test errors yourself until the work is done and verified as far as possible without the human. Interrupt only for something critical: an irreversible or outward-facing action (a release, deleting data, force-pushing, secrets), a design decision that changes gameplay or scope, or something only the human can provide (a second player, hardware, an in-game check that cannot be automated). Collect the in-game checks the human has to do and ask for them together at the end, with a clear checklist, instead of one at a time.
- **Every mod targets `net48`**, via a per-repo `Directory.Build.props` that resolves game/BepInEx paths from a `REPO_GAME_DIR` env var (falls back to the default Steam path). Don't hardcode multi-level relative `HintPath`s — that was the old, fragile pattern.
- **Shared code lives in `RepoAPI`** (its own repo, `https://github.com/OsmarBriones/RepoAPI`), consumed by other mods as a **git submodule** at `external/RepoAPI`, compiled in with `<Compile Include>` for **only the module folders actually needed** — not `<ProjectReference>`. There is no `RepoAPI.dll` in a consuming mod's output, no merge step, no ILRepack. See `RepoAPI/README.md` for the module dependency graph (`Items/` needs `Game/`, etc.).
  - An earlier version of this plan used `ProjectReference` + a `ILRepack` publish-time merge. It was abandoned after real friction: the `ILRepack.Lib.MSBuild.Task` NuGet package auto-registers its own merge-everything-in-bin target that collided with a custom one, assembly resolution needed explicit search paths, and Debug builds needed two DLLs deployed together. `Compile Include` sidesteps all of it. Don't reintroduce ILRepack without a real reason.
  - **Gotcha**: once a submodule sits inside a mod's project folder (e.g. `external/RepoAPI/`), the SDK's implicit glob will try to compile everything under it, including that submodule's own test project. Always pair `<Compile Include>` of the needed files with `<Compile Remove="external\**" />` (+ same for `EmbeddedResource`/`None`) first.
  - RepoAPI itself has **no `[BepInPlugin]` entry point** — it's a pure library, never installed standalone.
- **Not everything with a matching filename across mods is actually a duplicate.** Before deleting a mod's own `ConfigurationController.cs`/`ItemKeys.cs`/etc. in favor of RepoAPI, read both — EnemyDrops' versions turned out to be mod-specific (weighted drop tables, `MaxDropsPerLevel`) despite sharing a name with RepoAPI's differently-designed (enum-based) equivalents. Only `ItemProvider`/`ItemKeysProvider`/`ItemName` were genuinely swappable.
- **Testing**: follows the 3-tier strategy in `REPO_MODS_METHODOLOGY.md` §8 (Tier 1: decoupled unit tests via `dotnet test`, Tier 2: Harmony reflection contract verification, Tier 3: in-game smoke testing, with optional opt-in debug triggers disabled by default). The local execution workflow deploys via `PostBuild` to Steam and the **r2modman** `Debug` profile (`AppData\Roaming\r2modmanPlus-local\REPO\profiles\Debug\BepInEx\plugins`). A `Thunderstore Mod Manager` install also exists with a `Multimancos` profile for group multiplayer tests.
- **Author identity vs. technical prefix:** The visible human developer author is **always** `Osmar Briones` (in `README.md` credits and `.csproj` `<Authors>`). The reverse-DNS prefix `com.osmar` is strictly reserved for technical identifiers (BepInEx plugin GUIDs `com.osmar.<ModName>`, config files `BepInEx/config/com.osmar.<ModName>.cfg`, and namespaces). Never put `com.osmar` as the author name in user-facing credits.
- **Player-friendly `README.md` (Audience separation):** Thunderstore `README.md` is for players. Its `## Features` section must be gameplay-focused, describing what players see, do, and experience in clear, non-technical language. Never include internal Unity engine terms, hook/patch targets (`EnemyDirector.Start`, `TruckSafetySpawnPoint`, `SemiFunc.OnLevelGenDone`), Harmony patch signatures, or code architecture; those belong strictly in `ARCHITECTURE.md`.
- **Single, short-lived `## What's new` in README:** A mod's `README.md` has at most one `## What's new` section, listing only changes from the last 7 days; older entries are removed (see `REPO_MODS_METHODOLOGY.md` §7.2). Check and prune it on every release.
- **Official Issue Reporting in README:** Every mod's `README.md` MUST include an `## Issues & Bug Reports` section directing players to report bugs and suggest features strictly through GitHub Issues (`https://github.com/OsmarBriones/<ModName>/issues`).
- **Changelog & Versioning Control:** During development or feature updates, agents MUST NOT automatically bump version numbers (`.csproj`, `manifest.json`, `PluginVersion`) or create new released version headings in `CHANGELOG.md`. Intermediate changes remain under an `## [Unreleased]` section until the developer explicitly requests a version bump and release.
- **Informative Manifest Description & Host-Only Phrasing:** The `"description"` field in `manifest.json` MUST provide a clear, engaging 1-2 sentence description (< 250 chars) of the mod's gameplay functionality. When a mod requires only the host to install it and synchronizes across connected players automatically, standardise on the concise phrasing: `"Only Host, clients don't need it."` (e.g. `"Spawns rubber ducks in the truck and facility on level load. Fully configurable. Only Host, clients don't need it."`).
- **Don't commit build artifacts.** `bin/`, `obj/`, and any packaged `.dll`/`.zip` (`zip/`, `ts_build/`, `Thunderstore/`, `dist/` folders) should be gitignored, not tracked. Several mods still have old tracked copies of these — clean up is part of migrating that mod, not done workspace-wide yet.
- **Cross-Platform & Multi-Machine Portability Policy:** Automation scripts, skills, and tooling must NEVER be hardcoded to or assume the environment of a single developer machine.
  - **Dynamic PowerShell Resolution:** Scripts and skills must dynamically resolve the PowerShell engine (`$ps = if (Get-Command pwsh -ErrorAction SilentlyContinue) { 'pwsh' } else { 'powershell' }`) rather than hardcoding `powershell` (which fails on Linux/macOS/CI) or `pwsh` (which fails on standard Windows machines without PowerShell 7).
  - **Path Neutrality:** Always use relative paths, `Join-Path`, or forward slashes (`/`) which .NET and PowerShell resolve across all operating systems. Never hardcode personal user directories (`C:\Users\...`) into tracked files.
  - **Environment Gracefulness:** External tools, game installations, and tokens (`REPO_GAME_DIR`, `gh`, `THUNDERSTORE_TOKEN`) must degrade gracefully with actionable warnings rather than fatal script crashes when unconfigured.

## Migration status

`EnemyDrops`, `DucksEveryWhere`, `ExtractionPointReward`, `RepoAPI`, and `repo_mod_template` have been brought onto this convention. `StartWithRandomWeapon` and `TumbleAttackStun` still need the same treatment (flatten nesting, `Directory.Build.props`, dedupe against RepoAPI where it's a real duplicate, docs). Follow §10 of `REPO_MODS_METHODOLOGY.md` for the phased plan, and `EnemyDrops/CLAUDE.md` + `EnemyDrops/ARCHITECTURE.md` as the reference example of the target shape (both build and docs).

## Reference material

Decompiled game source and extracted assets belong under `reference/` (not yet moved there as of this writing — still at `repo_decompiled_code/` and `repo_assets_extracted/` in the workspace root). Individual mods' `CLAUDE.md` files reference these via `REPO_DECOMPILED` / `REPO_ASSETS` environment variables rather than a fixed path.

## Shared Agent Skills (`RepoKit/skills/`)

RepoKit provides shared skills to automate release packaging and asset preparation across all mods:

1. **`package-mod` (`RepoKit/skills/package-mod/SKILL.md`):**
   - Validates `manifest.json`, `README.md`, `CHANGELOG.md`, `icon.png` (256x256), and compiled `.dll`.
   - Packages into a clean Thunderstore-ready archive `dist/<ModName>-<Version>.zip`.
   - Script: `powershell -ExecutionPolicy Bypass -File external/RepoKit/skills/package-mod/scripts/package-mod.ps1 -ModPath .`
2. **`generate-thumbnail` (`RepoKit/skills/generate-thumbnail/SKILL.md`):**
   - Formats or generates high-contrast 256x256 PNG thumbnails matching R.E.P.O.'s dark industrial comic horror aesthetic.
   - For agents with image tools: formulates prompt for `generate_image` + runs `process-thumbnail.ps1`.
   - For text-only agents: runs `generate-procedural-icon.ps1` to produce a themed hazard badge.
3. **`publish-mod` (`RepoKit/skills/publish-mod/SKILL.md`):**
   - Stops when a dependency of the mod is not published on Thunderstore (`scripts/check-dependencies.ps1`): release dependencies first.
   - Automates thumbnail check/generation, version synchronization, CHANGELOG release promotion (`[Unreleased]` -> `[X.Y.Z]`), packaging, Git release tagging (`vX.Y.Z`), and automated Thunderstore publishing via GitHub Actions and Thunderstore CLI (`tcli`).
   - Script: `powershell -ExecutionPolicy Bypass -File external/RepoKit/skills/publish-mod/scripts/publish-mod.ps1 -ModPath .`
4. **`refine-mod-concept` (`RepoKit/skills/refine-mod-concept/SKILL.md`):**
   - Refines a raw mod idea through cyclical, iterative questions until its gameplay mechanics, networking scope (host vs client), configuration, audiovisual feel, and edge cases are completely defined with no gaps.
   - Outputs a structured Mod Concept Specification ready for Spec-Kit and mod creation.
5. **`create-mod` (`RepoKit/skills/create-mod/SKILL.md`):**
   - Scaffolds and initializes a new mod repository directly from a concept.
   - Refines the idea via `refine-mod-concept`, scaffolds from `repo_mod_template`, initializes Git, creates a public GitHub repo (`gh repo create`), provisions `THUNDERSTORE_TOKEN` secret, links `RepoAPI` and `RepoKit` submodules, prepares Spec-Kit (`specs/001-...`), and verifies compilation via `dotnet build`.
   - Script: `powershell -ExecutionPolicy Bypass -File RepoKit/skills/create-mod/scripts/create-mod.ps1 -ModName <ModName> -Description <Description>`
6. **`develop-mod` (`RepoKit/skills/develop-mod/SKILL.md`):**
   - Autonomously executes the full mod development cycle using Spec-Kit.
   - Performs technical planning (`plan.md`), task breakdown (`tasks.md`), C# domain and Harmony patch coding, iterative `dotnet build` verification, and documentation synchronization (`ARCHITECTURE.md`, `README.md`).
   - Carries 100% of the technical workload, only consulting the human developer for critical gameplay/design decisions or irreconcilable blockers.
7. **`clean-mod` (`RepoKit/skills/clean-mod/SKILL.md`):**
   - Cleans deployed mod assemblies (`<ModName>.dll`, `.pdb`, folders, and optional configs) from Steam and/or r2modman game installations to test clean vanilla states or version switches.
   - Configurable target: `-Target All` (default), `-Target Steam`, or `-Target R2` (supports `-Profile <Name>|All`).
   - Script: `powershell -ExecutionPolicy Bypass -File RepoKit/skills/clean-mod/scripts/clean-mod.ps1 [-ModName <ModName>] [-Target All|Steam|R2]`
8. **`generate-test-battery` (`RepoKit/skills/generate-test-battery/SKILL.md`):**
   - Generates an actionable, comprehensive QA testing battery (Tier 1-3 protocol) on-demand by synthesizing existing specs, `ARCHITECTURE.md`, configuration files, and Harmony hooks.
   - Outputs an interactive checklist with baseline checks, core happy path walkthroughs, configuration boundary matrices, negative edge cases, multiplayer host/client authority checks, and log grep patterns.

9. **`decompile-game` (`RepoKit/skills/decompile-game/SKILL.md`):**
   - Refreshes the decompiled game source after a R.E.P.O. update using `ilspycmd`, diffs it against the previous version and lists which Harmony-patched types in the mods changed.
   - Script: `powershell -ExecutionPolicy Bypass -File RepoKit/skills/decompile-game/scripts/decompile-game.ps1 [-DiffOnly]`

11. **`create-charm` (`RepoKit/skills/create-charm/SKILL.md`):**
   - **Every `Charm<Valuable>` mod is created with this skill, not with `create-mod`.** It runs `create-mod` and then applies the charm template, so the mod starts following the charm rules: derive from `CharmCore.Api.Charm` and register with `CharmsApi.Register` (this gives the `Debug.DebugMode` setting, off by default, which places the charm's valuable on the floor at the start of each level and enables the debug log lines, and the `Debug.SpawnNow` switch, which places one near the player at any moment during a level and turns itself back off); write debug detail only with `Charm.LogDebug`; depend on Pockets and CharmCore; document `DebugMode` and `SpawnNow` in the README and start the QA battery with them; list the game members the effect uses in a contract test.
   - The first four rules are enforced by `CharmRulesTests` (copied into each charm's test project): a charm that breaks one fails `dotnet test`. Never weaken those tests.
   - Script: `RepoKit/skills/create-charm/scripts/create-charm.ps1 -Name <Valuable> -DisplayName ... -PrefabName ... -EffectName ... -EffectSummary ...`

10. **`deploy-device` (`RepoKit/skills/deploy-device/SKILL.md`):**
   - Deploys mod builds to another Windows machine on the local network over key-based SSH, prepares it (r2modman, profile), verifies each file by hash and fetches its BepInEx log, so a tester only has to open the game. Devices are registered in a per-user file outside the repositories (`<user profile>\.repo-mods\devices.json`), and the one-time device setup is run by the human, as administrator, on the device.
   - Scripts: `RepoKit/skills/deploy-device/scripts/{register-device,prepare-device,deploy-device,get-device-log}.ps1` and `setup-device.ps1` (run on the device).

## Multi-agent coordination

This workspace is intentionally shared by several agents and tools. Agents
may work in parallel only when their file ownership does not overlap. The
agent coordinating a task is responsible for dividing work by repository or
non-overlapping files, integrating the results, and validating the combined
change.

Before editing:

1. Read this file. Read the target mod's `ARCHITECTURE.md`, project-specific
   agent guidance, and the relevant section of `REPO_MODS_METHODOLOGY.md` when the work
   touches layout, builds, packaging, RepoAPI, or shared conventions.
2. Identify the owning git repository. Run its status and preserve unrelated
   uncommitted work; do not reset, discard, or rewrite it.
3. Define the change's impact scope: one mod, RepoAPI plus its consumers, the
   template plus future mods, or a workspace-wide convention.

## Shared-guidance synchronization gate

Every independent repository consumes this guidance through the
`external/RepoKit` git submodule. Before the first edit of each
task, synchronize and read it once:

1. Initialize the submodule if needed with `git submodule update --init --
   external/RepoKit`.
2. Fetch its remote with `git -C external/RepoKit fetch origin`,
   compare its checked-out revision with `origin/master`, and, if it is newer,
   update with `git submodule update --remote external/RepoKit`.
3. When updated, read `VERSION.md`, this document, and
   `REPO_MODS_METHODOLOGY.md`; stage the changed submodule pointer with the
   task's parent-repository changes.

Do not repeat the check during the same task unless the task changes this
guidance repository. The pinned submodule revision makes the task reproducible
while the once-per-task gate ensures no task starts on known stale guidance.

While editing:

- Treat a change to shared code, build conventions, templates, documentation,
  configuration formats, item keys, or deployment paths as potentially
  cross-project. Search the sibling projects and RepoAPI for consumers before
  declaring it complete.
- A generic improvement found in a mod belongs in `RepoAPI` only when it is
  genuinely reusable; preserve mod-specific behavior even if a file has a
  similar name elsewhere.
- Follow the modern coding standards in `REPO_MODS_METHODOLOGY.md` §6: use clean
  PascalCase/camelCase, avoid legacy `_` or `s_` prefixes, and scope classes to
  `internal` by default.
- RepoAPI changes must be made and committed in its own repository. Update
  every affected consumer's submodule pointer and source includes when that
  consumer is in scope; explicitly report any consumer intentionally deferred.
- For concurrent work, do not make opportunistic edits in a file assigned to
  another agent. Report proposed follow-up changes to the coordinating agent
  instead.

Before completion:

1. Check each touched repository independently, including submodule state.
   Run `RepoKit/scripts/check-submodule-drift.ps1` to see which `RepoAPI` and
   `RepoKit` revision each mod pins; report any consumer left behind.
2. Build or otherwise validate every affected mod in proportion to the change.
3. **RepoAPI reuse gate.** For every new or changed piece of logic in the mod,
   decide where it lives and state the decision in the completion summary:
   - It goes to `RepoAPI` when another existing mod could call it unchanged
     (item selection, weighting, probability rolls, item preservation,
     networking helpers, generic config helpers).
   - It stays in the mod when it depends on that mod's own config, tables or
     behavior.
   - If it stays but looks reusable later, add a line to `RepoAPI/README.md`
     under "Promotion candidates" with the mod name and file.
   Never finish a mod change without this decision on record, even when the
   answer is "nothing is generic".
4. Update documentation in the same change whenever it has become inaccurate:
   this file for workspace-wide facts, `REPO_MODS_METHODOLOGY.md` for conventions,
   `ARCHITECTURE.md` for runtime/design changes, and a mod's `README.md`,
   `CHANGELOG.md`, or local agent guidance when its behavior, use, build, or
   release information changed. Do not claim completion while known affected
   documentation is stale; explicitly state any deliberately deferred update.
5. Summarize the cross-project impact: what was changed, which consumers and
   documents were checked or updated, and what (if anything) remains
   deliberately out of scope.
6. **Known pitfalls gate.** Compare the change against
   `RepoKit/references/known-pitfalls.md`, the list of problems that already
   happened in other mods. Do it twice: while planning (record the result in
   `plan.md`, section "Known Pitfalls Check") and before declaring the work
   done. For each entry say `relevant` with the safeguard in place, or `not
   relevant` with the reason, and verify the safeguards that apply. When a new
   problem appears, record it as a candidate in the feature's `research.md` as it happens, and at the gate promote to the list only what passes the filter in the list's "What belongs here" (hard to notice, critical, recurring or costly to rediscover, and actionable); extend an existing entry instead of duplicating it.
7. **Configuration types gate.** Every configuration variable is analysed before it is added: type, unit, valid values (can it be negative? is 0 meaningful? is there a sensible maximum?), recorded in `plan.md` section "Configuration Types Check". Numeric settings must declare an `AcceptableValueRange` (or `AcceptableValueList`), and code that uses a setting clamps it again at the point of use, because values also arrive from the network (host settings) or are computed. Run `RepoKit/scripts/check-config-types.ps1` (`external/RepoKit/scripts/...` inside a mod): it reports numeric settings without a range as errors, and `publish-mod` blocks a release while there are errors. A setting that really can be any number opts out with a `// config-range-ok: <reason>` comment.
8. **Runtime hygiene check.** Every mod gets a short review before it is finished, using `RepoKit/references/runtime-hygiene.md`: references to game objects are released when a level ends (not only when the next one starts), nothing is computed every frame that can be event-driven or throttled, hot paths allocate nothing, UI properties change only when the value changed, and anything the mod modified is restored when its effect stops. Record the result in `plan.md` ("Runtime Hygiene Check"). Charm mods get help from CharmCore (`Charm.OnLevelEnded`) and two automatic tests (`CharmRulesTests`: no static field holding game objects, no scene-wide `Find...` calls; a deliberate exception needs a `// hygiene-ok: <reason>` comment).

## Commit and push policy

Work must never be left only on the local machine.

- After each logical, verified change, commit and push to `master` without
  asking. Pushing publishes nothing; Thunderstore releases happen only through
  the `publish-mod` skill and its typed `aprobado` gate.
- Build the affected mod first. If the build fails, commit locally, do not push,
  and say so.
- Push shared submodules first (`RepoAPI`, `RepoKit`), then commit and push the
  pointer bump in each consumer.
- Never force-push, rewrite history or switch branches unless asked.
- End every turn that touched repositories with a status line from
  `RepoKit/scripts/check-submodule-drift.ps1`: repositories with uncommitted or
  unpushed work, and mods with commits after their last tag (ready to release).

## Instruction-file maintenance

- `REPO_MODS_WORKSPACE.md` is the single source of truth for workspace context.
- `CLAUDE.md`, `AGENTS.md`, and `GEMINI.md` are compatibility entry points.
  Keep them short and make them point here; do not duplicate the rules.
- A mod may have a local instruction file only for facts unique to that mod.
  It supplements this file and must not contradict it.
- Every agent must consider documentation maintenance part of the definition of
  done. Update this file and the other affected documents as part of the same
  task, not as an optional follow-up.
