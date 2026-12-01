# Done TODOs

Closed items, newest first. Details stay in `docs/todo/<id>.md` where one exists.

- #20 P3 NWNX faction ID mismatch (inferred in the NWNX audit). Done 2026-11-30: confirmed (NWNX uses repute.fac IDs, one
  above `STANDARD_FACTION_*`; `ai_ondeath.nss` and the henchman blueprints agree) and fixed in `on_mod_heartb`,
  `area_init`, `area_refresh`, `percep_advp1` and `inc_henchman` with `inc_faction_id.nss`. In-game test is #5.
- #19 P3 `on_mod_heartb.nss` `if (STANDARD_FACTION_DEFENDER)` always true. Done 2026-11-30: already replaced in
  `dd52c0db`, but by a comparison with the wrong IDs; corrected under #20.
- #18 P3 `eve_ranger.nss` set the dialog on `OBJECT_SELF` instead of the spawned ranger. Done 2026-11-30: uses
  `oEventCreature`. In-game test is in #5.
- #17 P3 `NWNX_Patch` not loaded. Done 2026-11-30: no action possible; it is a 1.69-era Community Patch plugin with no
  NWNX:EE equivalent, and the calls are inert (10.md).
- #16 P3 Militia never use their short bows. Done 2026-11-29: `inc_ai_bow`, commit `a341a850`; in-game test in #3.
- #15 P3 Repo audit follow-ups (2026-10-08). Done 2026-11-30: local `master` reconciled and pushed; seed-system docs
  and the loot-bag fix merged; `AndrodsEstate`/`CoreAndRuralNorth` and local `fix/horse-remount-guard` deleted;
  stale lines in `BUG_TRACKER.md`, `TEST_PLAN.md`, `CHANGES_AND_TEST_PLAN.md` and `BUGFIX_TESTING.md` fixed; root
  docs moved to `docs/`; `upstream` remote added; `pr/random-spellbook-slots` cut. What remains is #7 and #13.
- #14 P3 Adventurer party spawns show 5 creatures stacked at one spot. Done 2026-07-22: closed, by design (size 5 is the
  only valid party size once adventurer HD reaches 14).
