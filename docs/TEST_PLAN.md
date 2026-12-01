# The Frozen North Test Plan — 2026 Changes

## Scope

Covers all 4 commits in this repository dated 2026-01-01 through 2026-08-08
(`git log --since=2026-01-01`, HEAD `952fcd50`, oldest `34846c33`), spanning
2026-07-23 to 2026-07-31.

Grouping method: `34846c33` (dev Bug Tester NPC + verification scripts) and
`dd52c0db` (the 20 gameplay-bug fixes those scripts verify) are one
combined lifecycle — the tester infrastructure and the fixes it checks are
tested together per-fix rather than as two separate passes. `8d0e7717`
("Add 'How are you trained?' dialogue line") and `952fcd50` ("Revert" the
same) are flagged as needing no test: the revert removed the 12 dialog lines,
leaving 10 unused lines behind (see Non-behavioral changes). This produced **9
test cases** across **6 feature areas**, covering all 20 gameplay fixes
from `dd52c0db` (14 wired into the Bug Tester dialog, 6 manual/compile-only)
plus the tester infrastructure itself.

**Pre-existing docs used as primary source, not duplicated:**
`BUGFIX_TESTING.md` (full walkthrough, prerequisites, and exact pass/fail
criteria per Bug Tester dialog option) and `CHANGES_AND_TEST_PLAN.md` (the
file-by-file bug/fix table this plan's groupings are drawn from — note that
document was written as an uncommitted-work-in-progress summary and predates
`dd52c0db`'s actual commit, so some of its "still open" deployment/build
notes may be stale; the bug/fix table itself matches the committed diff).
This plan is the cross-cutting index in the same numbered format as the
other repos in this pass; consult `BUGFIX_TESTING.md` for the authoritative
per-test setup/prerequisites if this plan's summary is insufficient.

## Test Strategy

No automated unit-test framework. Verification is two-phase:

**Phase 1 — Compile check (mandatory):**
```sh
./tools/linux/nasher/nasher pack -y \
  --erfUtil:"$PWD/tools/linux/neverwinter/nwn_erf" \
  --gffUtil:"$PWD/tools/linux/neverwinter/nwn_gff" \
  --tlkUtil:"$PWD/tools/linux/neverwinter/nwn_tlk" \
  --nssCompiler:"$PWD/tools/linux/nwnsc/nwnsc" \
  --nssFlags:"-lowqey -i $PWD/.build/include-shims -i $PWD/nwn-base-scripts"
```
Confirm all ~2110 scripts compile clean (this was the observed baseline
when `CHANGES_AND_TEST_PLAN.md` was written). `.build/` is gitignored — safe
to rerun any time. Do NOT run `linux_nasher_install.sh` for a routine
compile check: per `CHANGES_AND_TEST_PLAN.md`, that script additionally
wipes and reseeds every campaign database and deletes `.build/modules`
first.

**Phase 2 — In-game verification, via the dev Bug Tester NPC where
possible:**
1. Deploy the freshly packed `.build/modules/TFN.mod` to whichever server
   you actually test against (this repo's own dev server via
   `linux_run_server_dev.sh`, or a separate deployment — confirm which one
   before testing; `CHANGES_AND_TEST_PLAN.md` §0 documents a prior mix-up
   where a stale/wrong build was tested against).
2. Log in as DM, spawn `dev_bugtest` (`dm_spawncreature dev_bugtest`), and
   talk to it — 13 dialog options, each runs one automated in-game check
   and prints PASS/FAIL (one is log-only; see `BUGFIX_TESTING.md` for the
   exact per-test criterion). A town area near mixed-faction NPCs, next to
   a seeded ammo chest, with no other PCs within 20m, satisfies most
   prerequisites at once.
3. For the 6 fixes not wired into the tester (manual/compile-only
   verification) and the 1 fix (`rand_bandit.nss`) that postdates the
   tester doc, follow the manual steps in the relevant test case below.

Test cases are numbered TC-001..TC-009. Each lists: title, related
commit(s), preconditions, steps, expected result.

---

## Test Case Spec

### Area 1 — Dev testing infrastructure

**TC-001 — Bug Tester NPC and dialog wiring**
Related commit: `34846c33`
No test needed as an independent behavior check — this commit is the test
infrastructure itself (`dev_bugtest.utc.json`/`.dlg.json`, 13
`dlg_tst_*.nss` scripts). Its correctness is exercised implicitly by
successfully running TC-002 through TC-005 below (each dialog option must
fire and report PASS for the fixes it targets); no separate test is
meaningful in isolation. Confirm only that the NPC/dialog is dev-only and
excluded from shipped areas before any release build, per
`BUGFIX_TESTING.md`'s own flag on this.

### Area 2 — Player state, faction, and combat-event wiring

**TC-002 — Per-PC race storage and un-swapped combat event handlers**
Related commit: `dd52c0db` (`on_client_ent.nss`)
Steps:
1. With 2+ PCs connected simultaneously, confirm each PC's stored race is
   independent (previously stored on the module, shared across all PCs —
   the last PC to trigger the check would silently overwrite every other
   PC's stored value).
2. Confirm `ON_MELEE_ATTACKED` fires melee-attack handling and
   `ON_SPELLCASTAT` fires spell-targeted handling (previously swapped).
Use Bug Tester dialog option per `BUGFIX_TESTING.md` for the automated
portion of both checks.

**TC-003 — Faction-based revive logic and invalid-store guard**
Related commit: `dd52c0db` (`on_mod_heartb.nss`)
Steps:
1. Confirm revive logic on heartbeat correctly distinguishes
   `STANDARD_FACTION_DEFENDER` creatures from others — the prior
   `if (STANDARD_FACTION_DEFENDER)` was a constant-truthy comparison that
   always evaluated true, treating every creature as friendly.
2. Trigger the path that calls `DestroyObject()` on a store object in a
   state where the store may already be invalid; confirm no error/crash
   now that it's guarded with `GetIsObjectValid()`.
Expected: only commoner, merchant and defender creatures (NWNX faction IDs
2, 3 and 4) get revive treatment; no invalid-object destroy errors in the log.
Note (2026-11-30): the `dd52c0db` version of this check compared NWNX faction
IDs against the `STANDARD_FACTION_*` constants, which are one lower, so it
matched hostile and missed defender creatures. Fixed with `inc_faction_id.nss`;
retest.

### Area 3 — Item properties, polymorph, and equipment

**TC-004 — Polymorph running-total item bonuses; negative save-penalty
magnitude**
Related commits: `dd52c0db` (`70_mod_polymorph.nss`, `70_inc_itemprop.nss`)
Steps:
1. Equip 2+ items each granting an ability-score bonus while polymorphed;
   confirm all equipped items' bonuses apply cumulatively (previously only
   the last-equipped item's bonus survived, since each slot recomputed
   from the base struct instead of chaining from a running total).
2. Apply an item/spell effect with a negative Fortitude/Will/Reflex save
   modifier; confirm the resulting `ItemPropertyReducedSavingThrow` uses
   the correct positive magnitude (`abs(Fort/Will/Reflex)`) rather than
   passing the raw negative value into a function expecting magnitude.
Expected: cumulative polymorph bonuses from all equipped items; correctly-
sized reduced-saving-throw properties for negative penalties.

### Area 4 — Loot, treasure, and pickpocket systems

**TC-005 — Loot-type bitmask precedence, pickpocket-chest quantity odds,
container creation gating, treasure-map puzzle matching, and stack-size
target**
Related commit: `dd52c0db` (`inc_lootselect.nss`, `pptreas_open.nss`,
`inc_loot.nss`, `inc_treasuremap.nss`, `seed_treasure.nss`)
Steps:
1. Confirm loot selection correctly treats `nLootType & (MELEE+RANGE)` as
   a proper masked-bitwise-then-compare (previously `& (MELEE+RANGE) > 0`
   parsed as `& (MELEE+RANGE > 0)`, i.e. effectively `& 1`).
2. Open a pickpocketed chest 30+ times; confirm the item-count outcomes
   (2/3/4 items) are reachable in roughly their intended proportions
   instead of ~76% "4 items" with "2" and "3" unreachable.
3. Call the loot-container lookup with `bCreateIfMissing=FALSE` on a
   container with no existing loot; confirm no container is created as a
   side effect of the read-only query.
4. Trigger a treasure-map dig at a location matching one specific puzzle
   id; confirm the SQL match uses `=` (not `<=`) so only the correct
   row/puzzle is matched, and confirm the dig-message branch (`if` ->
   `else if`) doesn't double-fire.
5. Generate seeded treasure via `seed_treasure.nss`; confirm the item
   stack size is set on the actual final item (`oNewItemStaging`), not a
   stale reference (`oNewItem`).
Expected: all five behaviors match as described, verified per-item via the
corresponding Bug Tester dialog options (`BUGFIX_TESTING.md` #4-6, #9-10,
#8).

### Area 5 — XP, party math, and AI/spawn edge cases

**TC-006 — XP multiplier shadowing, adventurer-path weighting, party-level
debug read, henchman-AI death guard, pickpocket-flag gating**
Related commit: `dd52c0db` (`inc_xp.nss`, `inc_adventurer.nss`,
`inc_party.nss`, `j_ai_ondeath.nss`, `ai_onspawn.nss`)
Steps:
1. Call `GetPartyXPValue()` with a custom `fMultiplier` argument; confirm
   it's actually applied (previously shadowed by a local re-declaration
   and silently forced to 1.0 regardless of the argument).
2. Roll `SelectAdventurerPath()` many times; confirm the class-path
   distribution matches its intended weights rather than being skewed by
   the off-by-boundary loop (now matches its already-correct sibling
   function's subtract-then-break pattern).
3. Trigger the dev loot-debug path in `inc_party.nss`; confirm
   party-average-level reads from the correct object instead of an invalid
   one that dragged the average to 0.
4. Kill a henchman-AI creature that has no master; confirm no error from
   floating text targeting an invalid master object (`GetIsObjectValid()`
   guard).
5. Spawn a creature via `ai_onspawn.nss` in a case where no lootable item
   is actually generated; confirm the pickpocket flag/XP are NOT set
   (previously set unconditionally regardless of whether an item existed).
Expected: all five match as described, per Bug Tester dialog options
#7, #12, #13 plus manual confirmation for #6/#11 style checks not
distinctly separated in the dialog.

### Area 6 — Bandit race randomization and mount/cloak flicker (post-dates
tester dialog; manual verification)

**TC-007 — Bandit race randomization across all bandit* blueprints**
Related commit: `dd52c0db` (`rand_bandit.nss`, `inc_rand_appear.nss`) — not
wired into the Bug Tester dialog (postdates that doc per
`CHANGES_AND_TEST_PLAN.md` §2 note on fix #14).
Preconditions: DM access to `dm_spawncreature`.
Steps:
1. Spawn 15-20 instances of `bandit_fighter` ("Bandit Thug"). Confirm race
   varies roughly evenly across Dwarf/Elf/Gnome/HalfElf/HalfOrc/Halfling/
   Human instead of 100% Dwarf (the blueprint-baked default).
2. Repeat for `bandit`, `bandit_captain`, `bandit_leader`, and
   `bandit_outlaw` (previously always Human) and `bandit_mage` (previously
   always Elf); confirm variation in each case.
3. Spawn several `duergar_slave` instances (shares `rand_bandit.nss` but is
   excluded via the `bandit`-resref-prefix check); confirm race is
   UNCHANGED from blueprint default — this is the regression check that
   the exclusion still works.
4. For a handful of the randomized bandits, confirm the head/portrait
   model is valid for the rolled race (no "missing head") — race is now
   rolled before `RandomiseGenderAndAppearance()`, specifically to avoid
   picking a head index valid for the old race but out of range for the
   new one.
Expected: uniform ~1-in-7 race distribution across all `bandit*` resrefs;
`duergar_slave` unaffected; no missing-head glitches after reroll.

**TC-008 — Henchman mount-state cloak flicker fix**
Related commit: `dd52c0db` (`inc_horse.nss`)
Steps:
1. Have a henchman follow a master who is NOT mounted, for several minutes
   (henchman-AI heartbeat calls `DetermineHenchmanMount()` roughly every 6
   seconds).
2. Confirm the henchman's cloak does not visibly flicker off and on
   (previously `RemoveMount()` had no "already dismounted" guard, so it
   re-ran every heartbeat and re-triggered a
   `SetHiddenWhenEquipped TRUE`-then-`FALSE` visibility fix that re-armed
   its own guard condition every call).
3. Confirm mounting/dismounting the master still correctly mounts/
   dismounts the henchman as before (regression check — the new
   `if (!GetIsMounted(oPC)) return;` guard must not break the legitimate
   dismount path).
Expected: no per-heartbeat cloak flicker while unmounted; normal mount/
dismount behavior otherwise unchanged.

### Area 7 — Trap makers (manual/compile-only verification)

**TC-009 — Trap respawn condition and per-waypoint trap targeting**
Related commit: `dd52c0db` (`enter_maker4.nss`, `refresh_maker2.nss`)
Steps:
1. Trigger the `maker4` puzzle-sling trap under conditions where it should
   NOT re-fire (already fired, sling still in its original area and not
   yet picked up); confirm it stays suppressed (previously the compound
   condition was effectively inverted, causing incorrect re-arm behavior
   in the general case — recheck the exact truth table against the diff
   before/after if the in-game behavior is ambiguous).
2. Trigger the `maker2` octagon trap sweep with multiple `maker2_trap`
   waypoints present; confirm each waypoint's own trap fires at its own
   location (`oTest`) rather than all of them firing at one shared
   waypoint (`oWPOctagon`) — the prior code had this hardcoded with a
   comment noting a deliberate-but-wrong workaround for a TMI (too-many-
   instructions) concern.
Expected: `maker4` doesn't re-fire when it shouldn't; every `maker2` trap
waypoint fires its own trap at its own location.

## Non-behavioral changes (no test needed)

- `is_spectreclaw.nss`, `mer_ravyn.nss` (`dd52c0db`) — unused-variable
  cleanup only, no behavior change per the commit message.
- `8d0e7717` + `952fcd50` (add then revert "How are you trained?" henchman
  dialogue line) — not quite net zero: the revert removed the 12
  `hen_*.dlg.json` dialog lines, but `git diff 8d0e7717~1 952fcd50` still shows
  `hen_chk_classes.nss` (+8) and a `CTOKEN_HENCHMAN_CLASSES` constant in
  `inc_ctoken.nss` (+2). Nothing references them, so no test is needed, but
  leave them out of upstream PRs.
