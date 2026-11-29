# Open Issues

## Bandit Outlaw displays as "Bandit" in-game

**Reported:** 2026-07-21. Hand-placed `bandit_outlaw` creatures (and possibly
other `bandit_*` types) show a nameplate of "Bandit" instead of their correct
blueprint name.

**Ruled out** (verified 2026-07-21):
- Not a source data problem — `bandit_outlaw.utc.json`'s `FirstName`
  (`id: 24586` + inline `"Bandit Outlaw"`) is identical in source, after a raw
  `nwn_gff` round-trip, and in the packed `.build/modules/TFN.mod`.
- Not the shared leftover strref — id 24586 resolves to `"Former Prisoner"`
  in `dialog.tlk` (leftover from cloning off a "Former Prisoner" quest NPC;
  21 blueprints share it, including `bandit`/`bandit_outlaw`/`bandit_mage`/
  `bandit_captain`/`bandit_leader`/`duergar_slave` and various prisoner/
  smuggler/named NPCs, all sharing Tag `m1q2_FormPris2W` too). If the engine
  preferred the strref over the inline override you'd see "Former Prisoner",
  not "Bandit" — so this isn't the active mechanism, though it's still a
  latent landmine worth cleaning up separately.
- Not a duplicate-tag `GetObjectByTag` bug — no script in `src/nss/`
  references `m1q2_FormPris2W` at all.
- The hand-placed creature record/respawn mechanism (`area_init.nss`
  records `creature_resref<N>`/position at module load;  `area_refresh.nss`
  recreates from that data on refresh) looks structurally sound and neither
  file is part of any pending change.

**Status (2026-07-22):** user will test the DM-spawn-by-resref repro above to
confirm before further work.

---

## ~~Adventurer party spawns show 5 creatures stacked at one spot~~ — closed, by design

**Reported:** 2026-07-22. Expected 1, maybe 2, adventurers per spawn location;
seeing 5 in the same spot.

**Status (2026-07-22): closed — confirmed by design, not a bug.** Kept the
investigation notes below for reference in case it resurfaces.

**Confirmed code defect** (`eve_advparty.nss:76-98`): party size is picked by
building a `jPossibilities` array of the sizes (1-5) still valid at the
current `nAdventurerHD` (each capped so no member's HD would exceed 12),
shuffling it, and taking element 0. Sizes 1-4 all have an upper-HD gate
(`nAdventurerHD+3 <= 12`, `+2 <= 12`, `<= 12`, `-1 <= 12`) but **size 5's
check only has a lower bound** (`nAdventurerHD-2 >= 3`, no upper limit) - a
deliberate choice per the code's own comment ("they'll all end up capped to
12 anyway, so no reason to check the high end for this one"). Once
`nAdventurerHD` reaches 14 (reachable via `eve_advparty.nss:58`'s escalation
loop, `while (Random(100)<30 && nAdventurerHD<14) nAdventurerHD++`), sizes
1-4 all fail their gates and size 5 is the *only* array entry left - not
more likely, but deterministic.

**Ruled out as the common-case explanation:** `area_refresh.nss:235-251`
fires the area's random event exactly once per refresh (not per-PC), so this
isn't duplicate per-player triggering. And the dominant trigger path,
`eve_wilderness.nss` (18 areas dispatch to it, all CR 4-6), starts
`nAdventurerHD` low enough that reaching HD 14 via the escalation loop is
statistically rare (~9 consecutive 30% rolls). Only 2 areas in the whole
module are high-CR enough to hit this directly by default
(`iceflow_dragon` CR 15, `ud_maker4` CR 14) - neither currently wires
`eve_advparty` as a direct area event.

**Next step:** need the specific area/zone where this was observed, to tell
whether it's the confirmed high-HD code path (matches a high-CR area) or a
separate, not-yet-found mechanism (e.g. if this happened in a CR 4-6
wilderness area, the size-5 gate isn't the explanation and something else is
going on).

---

# Repo cleanup follow-ups

From the 2026-10-08 repo audit. Pending work was committed to two local
branches, `git fetch --prune` and `git worktree prune` were run, and `.swamp/`
is ignored locally via `.git/info/exclude` (not committed). What is left:

## Where the moved work lives

- `fix/random-spellbook-dropped-slots` (2 commits off `origin/master`):
  `5bdcb391` Resistance fallback in `inc_rand_spell.nss`; `c96260e7` Spellbook
  Test Lever fixture. Pushed to the fork (`origin`) on 2026-10-08; no PR opened.
- `docs/seed-system-and-bug-tracker` (2 commits off `origin/master`): `e0914fcd`
  `SEED_SYSTEM.md` + `EVENT_SYSTEM.md` pointer; `489d5ec3` `docs/BUG_TRACKER.md`
  + `docs/TEST_PLAN.md`. Local only, not pushed.
- Those files exist in the working tree only while one of the two branches is
  checked out. `fix/death-effect-loot-bag` (PR #1) is untouched.

## Not done: deletions blocked by the session's permission layer

- [ ] Delete local branches `fix/horse-remount-guard` (dd7733c7, upstream PR
  #877 merged), `fix/spectreclaw-unused-var` (a1bc3976, PR #878 closed) and
  `fix/mer-ravyn-unused-var` (323d7398, PR #879 closed). `-D` is needed: none
  is merged by ancestry.
- [ ] Delete fork branches whose upstream PRs are merged or closed:
  `MacOSsupport`, `Beautification`, `BeggarsNest`, `Core`, `climbsmithy`,
  `Climb`, `City_Core` (merged) and `AndrodsEstate`, `CoreAndRuralNorth` (PRs
  #385/#386 closed; the Androd's content appears to have been re-landed via
  #400, not diffed). Tips on 2026-10-08: AndrodsEstate 2874d259, Beautification
  e3e1524d, BeggarsNest 2e1c96dc, City_Core baa6be00, Climb d0bfbc4f, Core
  d39ad24e, CoreAndRuralNorth 878f1c27, MacOSsupport 9abfa540, climbsmithy
  0a6dad58. No open PR uses any of them.
- [ ] Optional: the fork still has `fix/spectreclaw-unused-var` and
  `fix/mer-ravyn-unused-var` too (their PRs are closed).

## Upstream sync and PR hygiene

- [ ] Add an `upstream` remote (`The-Frozen-North/tfn-module`; none is
  configured) and cut tracker items 4-20 (17 fixes, all "not yet opened" in
  `docs/BUG_TRACKER.md`) as narrow branches from its head. On 2026-10-08
  upstream master was 2 commits past `9e66db1b`, including #877.
- [ ] Reconcile local `master` with `origin/master`: 2 ahead (the "How are you
  trained?" add + revert) and 1 behind (`ff61290d`, `.gitignore` +`.DS_Store`).
  It sorts itself out once PR #1 merges; otherwise reset it.
- [ ] PR #1 (`fix/death-effect-loot-bag`) also carries `8d0e7717` + `952fcd50`
  ("How are you trained?" add + revert). The revert only removes the 12 dialog
  lines, so `hen_chk_classes.nss` (+8) and a new `CTOKEN_HENCHMAN_CLASSES`
  constant in `inc_ctoken.nss` (+2) stay in the PR. Accept that, or cherry-pick
  `decd4e86` alone onto `origin/master` for a PR that is only the loot-bag fix.
- [ ] Push `docs/seed-system-and-bug-tracker` when ready.
- [ ] `fix/random-spellbook-dropped-slots` is on the fork but carries the dev
  lever (`c96260e7`) on top of the fix (`5bdcb391`). For an upstream PR, cut a
  branch from upstream's head with `5bdcb391` only, so the lever and the
  `_test.git.json` change stay fork-side.

## Spellbook fix (BUG_TRACKER item 21)

- [ ] Thread `nFallbackLevel` through the ~35 remaining call sites: the Bard
  branch (levels 0-6) in `_RandomSpellbookPopulateArcane()` and all of
  `_RandomSpellbookPopulateDivine()`.
- [ ] Verify in-game with the Spellbook Test Lever (dev server; run
  `seed_rand_spells.nss` first). The fallback registers Resistance, a level-0
  spell, at the slot's level N for Sorcerer/Bard; confirm their known-spell
  lists accept that and that it can be cast. Compile-checked only so far.

## Docs

- [ ] `docs/BUG_TRACKER.md`: item 1 -> PR #877 merged; items 2-3 -> PRs
  #878/#879 closed unmerged (decide: drop or reopen).
- [ ] `docs/TEST_PLAN.md` calls the "How are you trained?" add + revert a net
  no-op; 10 lines remain (see PR #1 above).
- [ ] `CHANGES_AND_TEST_PLAN.md` header says nothing has been committed since
  `9e66db1b`; that is stale (`34846c33`, `dd52c0db`). `docs/TEST_PLAN.md` still
  relies on its bug/fix table, so fix the header or fold the table into
  `docs/BUG_TRACKER.md` rather than deleting it.
- [ ] `BUGFIX_TESTING.md` intro still says the fixes are "in the working tree
  (18 modified scripts)".
- [ ] Consider moving the root-level system docs (`EVENT_SYSTEM.md`,
  `SPAWN_SYSTEM.md`, `SEED_SYSTEM.md`, `BUGFIX_TESTING.md`, this file) under
  `docs/` and fixing their cross-links.

## .gitignore

- [ ] `override/*` and `*.ini` ignore 256 files that are tracked (254 in
  `override/`, 2 in `presets/`), so new files there are silently ignored and
  need `git add -f`. Add negation rules (diverges from upstream's file) or just
  remember `-f`.

## Optional / low value (mostly upstream-owned)

- [ ] `.build/` (214 MB) and `.nasher/` (314 MB) are regenerable caches (swamp
  model `thefrozennorth-build`, run from `~/git`). Delete only if disk space
  matters; the next build is a full rebuild.
- [ ] `src/bak/`: 21 dead toolset `.bak` files (728 KB). Nasher only packs
  `src/**/*.{nss,json}` and 16 of them are not referenced anywhere.
- [ ] 7 byte-identical copies of base scripts in `src/nss/`: `nw_c2_default5`,
  `nw_ch_action_17`, `nw_ch_gomelee`, `nw_ch_goranged`, `nw_o0_levelup`,
  `nw_od_feedback7`, `x0_ch_hen_combat`.
- [ ] History holds 12+ versions of an 85 MB
  `seeded_database/tmapsolutions.sqlite3` (no longer in the tree). Purging means
  rewriting history and diverging from upstream, so leave it. Going forward
  `seeded_database/tmapsolutions.txt` (65 MB, 7 revisions) is the growth risk:
  commit reseeds only when the generator changes.

---

# Performance profiling and NWScript optimization

## Analytics stack (set up 2026-10-10)

- [ ] Get metrics flowing. The stack is up (`docker-compose -p tfn-analytics -f
  server/docker-compose-analytics.yml up -d`; InfluxDB `:8086`/`:8089/udp`,
  Grafana http://localhost:3000, admin password in `config/grafana.env`; all
  these files are gitignored). It joins the external `server_default` network
  so `server_tfndev-server_1` resolves `influxdb`. After 7 hours the `metrics`
  DB is still empty: the server's Metrics/Profiler plugins most likely resolved
  `influxdb` at startup (before it existed). Restart `server_tfndev-server_1`
  (runs from `/home/tfn/the-frozen-north/server`, not readable by this user;
  check for players first), then confirm with `SHOW MEASUREMENTS` on `metrics`.
- [ ] Change the default Grafana password if the port is reachable externally.
- [ ] `server/docker-compose-with-analytics-template.yml` is malformed
  (`influxdb`/`grafana` are not nested under `services:`); fix it or replace it
  with `server/docker-compose-analytics.yml`'s layout.
- [ ] Capture a quiet baseline and a busy period; export top scripts by time and
  count (`Script_Data`), tick time (`Server_Performance`) and slow queries
  (`SQL_Data`).

## Candidate optimizations (unmeasured; verify with profile data first)

- [ ] `ai_onheartb.nss`: skip the `GetFirstPC` loop when the area has no PCs;
  cache the Familiar/Companion/Keen Sense/Blindsight feat checks at spawn; skip
  the torch block for creatures with no torch.
- [ ] `area_hb.nss`: avoid the per-beat full `GetFirstObjectInArea` scan when
  empty; cache linked-area objects; compute the Neverwinter/Luskan name check
  once; compute "player in invalid area" once per module heartbeat.
- [ ] `on_mod_heartb.nss:360-371`: cache the 12 `GetObjectByTag` henchman lookups.
- [ ] `inc_ai_combat.nss` (~675-683, 1290-1329): one `GetNearestCreature` per
  round instead of repeated identical queries; `70_inc_ai.nss:107` loops
  `GetNearestPerceivedEnemy` with rising `nth`.
- [ ] Audit SQLite call sites for transactions, reused prepared statements,
  indexes, and none inside heartbeats.
- [ ] Audit self-rescheduling `DelayCommand` chains and unbounded `while` loops
  (226 files) for TMI risk.
- Third-party files (`nw_*`, `x0_*`, `j_*`, `nwnx_*`) are off limits; edit only
  local `ai_*`, `70_*` and area scripts.

---

# NWNX audit findings (2026-10-19)

From the NWNX feature survey (four read-only agent passes over the `src/nss`
scripts that use NWNX). Line cites come from the agents. Eight were
spot-checked and matched, the rest were not re-verified. Items marked
(inferred) are unconfirmed. Nothing here has been run in game.

## Plugin mismatches (config vs. scripts)

- [ ] `NWNX_Patch` is not loaded (not in `config/common.env`), but
  `70_inc_spells.nss` and `70_inc_switches.nss` call it through the legacy
  `NWNX!PATCH` protocol. Those calls do nothing. Either enable the plugin or
  remove the calls.
- [ ] `on_pubsub.nss` uses the Redis plugin, which is not loaded. The script
  does nothing as configured.
- [ ] `on_mod_load.nss:443-444` subscribes the handlers `on_request_buya` and
  `on_request_sella`, but neither script exists in the repo. Add the scripts or
  drop the subscriptions.
- [ ] `array_example.nss` uses `NWNX_Data` (skipped). Harmless, since
  `nwnx_data.nss` is a local shim over the pure-NWScript `inc_array`. Optional
  cleanup only.
- [ ] CombatModes, Tracking, Profiler, Metrics_InfluxDB and ServerLogRedirector
  are enabled but no module script calls them. Confirm they are wanted.
  (Profiler and Metrics are already skipped in the dev compose files.)

## Probable script bugs

- [ ] `on_mod_heartb.nss:171`: `if (STANDARD_FACTION_DEFENDER)` is always
  true. It tests the constant, not a comparison. Find the intended condition.
- [ ] `eve_ranger.nss:27` sets the dialog on `OBJECT_SELF` instead of the
  spawned ranger.
- [ ] Faction ID mismatch (inferred): these compare NWNX faction IDs against
  `STANDARD_FACTION_*` constants, which look off by one. Check each against
  `NWNX_Creature_GetFaction` / `GetStandardFactionReputation` semantics:
  - `inc_henchman.nss:448`
  - `percep_advp1.nss:10`
  - `area_init.nss:327`
  - `area_refresh.nss:275`

## Other findings from this session

- [ ] Militia never use their short bows. The bow sits in the pack and `range`
  is never set by `ai_onspawn.nss:158-161` (it only checks the right-hand
  item). The torch block in `ai_onheartb.nss:103-134` forces `EquipMelee()` on
  heartbeat, so even a manual swap is undone within about 6 s. The same
  pattern affects `guard_thunder`, `blklakeguard`, `nwguard` and `nw9`. The
  hired-militia `j_ai_*` path was not traced. Options: equip the bow in the
  blueprint's right hand, or make `ai_onspawn` set `range` when a ranged weapon
  is in the pack. Derived from code reading, not seen in game.
- [ ] Bard, Paladin and Ranger entries in `seeded_database/randspellbooks.txt`
  have empty books. Paladin/Ranger are verified (the slot loop breaks at level
  0). Bard is by code reading only (the dispatcher sends type 200 down the
  divine path). Confirm whether that is intended.

---

# Turn-key server bundle: GitHub Actions release

The bundle builder (`package/package.sh`, `package/bundle/`) exists and builds
`dist/tfn-server-<date>-<hash>.zip` locally (37 MB; a `.7z` is 14 MB). Not yet
committed. Untested: starting the real container with it, and the Windows
`start.bat`/`setup.ps1` scripts. What is left to publish it from CI:

## Script tweaks

- [ ] `package/package.sh`: `SOURCE.txt` hardcodes
  `https://github.com/The-Frozen-North/tfn-module`. Use
  `https://github.com/$GITHUB_REPOSITORY` when set (fork releases must link to
  the fork's source for the AGPL), falling back to the current URL locally.
- [ ] `package/package.sh`: take the bundle name from the tag (e.g.
  `tfn-server-v1.2.zip`, via an optional version argument or `$GITHUB_REF_NAME`)
  instead of date + hash. Keep date + hash as the local default.
- [ ] Optionally also build the `.7z` there (`7z a -mx=9`) as a smaller second
  asset.

## Workflow (`.github/workflows/release.yml`)

- [ ] Triggers: push of a `v*` tag, plus `workflow_dispatch`. Not on every
  push (the build takes about 2 minutes).
- [ ] Job on `ubuntu-latest`, `permissions: contents: write`: `actions/checkout`
  (shallow clone is enough), run `package/package.sh`, then publish with
  `gh release create "$GITHUB_REF_NAME" dist/*.zip --generate-notes` (or
  `softprops/action-gh-release`). Release assets may be up to 2 GiB.
- [ ] Decide where releases live: the fork (`origin`) can have it right away;
  upstream needs the workflow and `package/` merged there first.
- [ ] Optional: a PR check that builds the bundle and uploads it as a
  temporary artifact (catches packaging breakage; about 2 min per PR).
- [ ] Limit: CI can only build the package, not start the container, so a
  broken release is still possible until someone runs the bundle on a real
  machine. Do that before tagging.

## Open decisions

- [ ] `database/` ships prebuilt, so unzipping a newer bundle over an existing
  install overwrites runtime data. README says to keep that folder; decide
  whether updates should skip it by design (e.g. ship databases only on a
  fresh install).
- [ ] The Discord webhook fills both `DiscordSecret` and
  `DiscordBugReportSecret` in `override/env.2da`; add a separate bug-report
  prompt if wanted.
- [ ] Commit `package/` and the `dist/` line in `.gitignore` (a feature branch
  off upstream head if this should go upstream).

---

## Wizard spellbooks seeded for a higher caster level than the blueprint

**Reported:** 2026-11-07. Server log shows `Failed to set mem spell <id> at
level <n> index <k> for <name> (<resref>, class 10, <m> slots at that level)`,
e.g. `fane` and `valley_key_mage` (spell 172, level 4, index 2) and an earlier
level 5 index 1 warning.

**Findings:**
- Both blueprints are level 8 wizards (2 level-4 slots, 0 level-5 slots).
- All 20 stored books per creature (`randspellbooks.sqlite3`, `<resref>_rsb_10_N`)
  have 3 level-4 spells; `fane` also has 2 level-5 spells. They were seeded
  for roughly a level 9-10 caster.
- Harmless: `LoadSpellbook` (`inc_rand_spell.nss`) drops the surplus spells.
  Failures at index > 0 don't trigger the retry loop; only index 0 does.
- The log line now includes creature name, resref, class and slot count.

**Considering (not decided):**
1. Clamp `LoadSpellbook` to `GetMemorizedSpellCountByLevel` so surplus spells
   are skipped silently. Same end result, no warnings. Keep logging for
   index-0 failures, since those drive the retry loop.
2. Reseed these creatures' books at the blueprint's real caster level. First
   find out how seeding picks the level, and why it disagrees with the blueprint.
3. Leave as is; accept the warnings.

# Combat AI fixes (2026-11-29): in-game tests

From the combat script survey. All compile; none tested in game yet. Files in
`src/nss/`.

- [ ] **Archers return to their bow after being hit in melee** (`ai_onattacked`).
  Melee an archer enemy until it switches to its melee weapon, then back off
  past 3 m. Within about a round it should switch back to the bow. Before: the
  `melee_attacked` flag was never cleared, so it stayed melee forever.
- [ ] **Damage switches targets** (`ai_ondamaged`). While an enemy fights one
  PC, have a second PC deal more damage at range. About 1 in 4 hits it should
  turn on the second PC. Before: it never switched, and damage was not
  recorded while it had a target.
- [ ] **Stealthy creatures react to new enemies after a fight** (`ai_run`).
  Fight a hiding creature (rogue, goblin) until combat ends (leave or go
  invisible), let it go back into stealth, then return with another PC. It
  should attack the new PC. Before: it kept the old target and ignored new
  enemies.
- [ ] **Archers go melee at close range** (`inc_ai_combat`
  `gsCBTalentAttack`). Stand next to an enemy archer that carries a melee
  weapon: it should switch to melee. A creature with only a melee weapon at
  range should use melee abilities, not ranged ones.
- [ ] **Corpses are not heal or aid targets** (`gsCBGetCreatureAtLocation`).
  Kill an enemy next to an enemy cleric: the cleric should not cast heals or
  restorations on the corpse.
- [ ] **Undead and animals no longer heal themselves** (`ai_run`). A damaged
  undead caster out of combat should not cast cure spells on itself (they
  harmed it). Creatures with the heal action (e.g. human clerics) still heal.
- [ ] **Sleep and petrify are detected at once** (`gsC2GetHasEffect`). Sleep an
  enemy: it should stop battle cries and not answer shouts right away. Before:
  the check could be up to 6 s stale and missed extraordinary effects.
- [ ] **Allies come to help** (`ai_onconverse`, reinforcement). Fight a group
  so it is outnumbered, with more of its allies idle 10-30 m away in sight of
  the fighters. The idle allies should run over and join in. Before: only
  allies already fighting could answer. Note: friendly NPCs (guards) are
  pulled back by the heartbeat when more than 5 m from their post outside
  combat, so they may turn back if they don't reach the fight first.
- [ ] **No change in behaviour from the heartbeat PC check** (`ai_onheartb`).
  Creatures still clear their reputation with PCs a few heartbeats after
  losing sight of them. The check now skips PCs in other areas first.
- [ ] **Militia use their bows** (`inc_ai_bow`, committed a341a850). Militia
  shoot enemies 3 m or more away and switch to melee closer than that, both
  before and after being hired.

# Guards answering a call for help are pulled back to their post

**Added 2026-11-29**, from the reinforcement fix (`ai_onconverse` case 10003,
commit d59cd169). An idle ally now runs toward a caller that is fighting, but
`ai_onheartb` sends any creature that is out of combat and not attacking or
casting back to its spawn point once it is more than 5 m away (2.5 m for
merchants). Hostile creatures (defender reputation 10 or lower) and herbivores
get 50 m. So a friendly guard running to a fight can be turned around by its
next heartbeat if it hasn't reached the fight (and entered combat) yet, and
can be pulled out again whenever it drops out of combat between targets.

First confirm it is a real problem in game (see the "Allies come to help" test
in the Combat AI section above). If it is, a mitigation that lets the guard
reach the fight and stay in contact:

- [ ] When a creature answers a reinforcement call, set a local such as
  `reinforcing_until` (current time + about 30 s) and the caller as
  `reinforcing_target`.
- [ ] In `ai_onheartb`, skip the return-to-spawn check while
  `reinforcing_until` is in the future, or while the caller is still alive, in
  the same area and in combat. Refresh the timer each time the caller asks
  again, so the guard keeps contact for the length of the fight.
- [ ] Keep a hard limit so guards can't be dragged across the map: for
  example, ignore the call when the caller is more than 30 m from the guard's
  spawn point, and clear the flag once the guard is further than that.
- [ ] When the fight ends (no caller in combat, timer expired), clear the
  locals; the normal heartbeat then walks the guard back to its post.
- [ ] Test: guard 15-25 m from a fight it can see, more than 5 m from its post;
  it should run in, fight until the enemies are dead, then return to its post.
