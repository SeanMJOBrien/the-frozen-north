# Bug Tracker

Numbered list of known bugs, their origin, and current status. Written 2026-09-27 for
later review — not a substitute for the commit history, just a working checklist while
these get split into individual upstream PRs.

## From commit `dd52c0db` ("Fix bandit race randomization, henchman cloak flicker, and
18 other gameplay bugs")

Each of these was already fixed on local `master`, bundled together in one commit. The
plan is to re-land each as its own narrow PR against `The-Frozen-North/tfn-module`
(remote `upstream`), each branched from `upstream/master`, so they're reviewable
independently. Upstream's head on 2026-11-30: `de30ad3e` (merge of PR #881).

1. **`inc_horse.nss`** — `RemoveMount()` had no "already mounted" guard; a henchman's
   per-heartbeat mount check re-ran it every ~6s whenever its master wasn't mounted,
   re-triggering a cloak-visibility workaround and making the cloak flicker.
   **Status: ✅ merged upstream, PR [#877](https://github.com/The-Frozen-North/tfn-module/pull/877)**
2. **`is_spectreclaw.nss`** — unused local `nSpellID`. No behavior change.
   **Status: closed unmerged, PR [#878](https://github.com/The-Frozen-North/tfn-module/pull/878).**
   Dropped: no behavior change, not worth reopening.
3. **`mer_ravyn.nss`** — unused local `bNonUnique`. No behavior change.
   **Status: closed unmerged, PR [#879](https://github.com/The-Frozen-North/tfn-module/pull/879).**
   Dropped: no behavior change, not worth reopening.
4. **`inc_xp.nss`** — `GetPartyXPValue()` re-declared a local `fMultiplier` that shadowed
   its own parameter, silently forcing every custom XP multiplier to 1.0.
   **Status: not yet opened**
5. **`seed_treasure.nss`** — stack size set on a stale item reference (`oNewItem`
   instead of `oNewItemStaging`) in `PopulateChestWeapon()`.
   **Status: not yet opened**
6. **`inc_party.nss`** — the dev loot-debug fallback path (no real party members in
   range) read level from a stale/invalid `oMbr` instead of the `oDev` object fetched
   for that exact purpose, dragging party-average-level math to 0.
   **Status: not yet opened**
7. **`inc_loot.nss`** — `GetPersonalLootForPC(..., bCreateIfMissing=FALSE)` ignored the
   parameter, creating loot containers as a side effect of read-only queries.
   **Status: not yet opened**
8. **`70_inc_itemprop.nss`** — negative Fort/Will/Reflex save-penalty magnitudes were
   passed straight (negative) into `ItemPropertyReducedSavingThrow`, which expects a
   positive magnitude. Needs `abs()` at 3 call sites.
   **Status: not yet opened**
9. **`enter_maker4.nss`** — inverted trap-respawn condition (De Morgan's-law slip:
   `!(A || B)` written where `!A || !B` was intended).
   **Status: not yet opened**
10. **`j_ai_ondeath.nss`** — `FloatingTextStringOnCreature` called against an invalid
    master object when a henchman-AI creature has no master.
    **Status: not yet opened**
11. **`refresh_maker2.nss`** — a `DelayCommand` inside a loop was hardcoded to always
    target `oWPOctagon` instead of the loop's own `oTest`, so all traps spawned at one
    waypoint.
    **Status: not yet opened**
12. **`ai_onspawn.nss`** — pickpocket flag/XP were set even when no lootable item was
    actually generated.
    **Status: not yet opened**
13. **`inc_treasuremap.nss`** — two bugs: SQL used `<=` instead of `=` on the puzzle-id
    match; a dig-message `if` should have been `else if`.
    **Status: not yet opened**
14. **`inc_lootselect.nss`** — two bugs: missing parens around a `&` bitmask check
    (`nLootType & (A+B) > 0` evaluated as `nLootType & 1`); missing null-item guard
    before rarity selection.
    **Status: not yet opened**
15. **`on_mod_heartb.nss`** — two bugs: `if (STANDARD_FACTION_DEFENDER)` is a bare enum
    constant (always truthy), so every creature was treated as friendly for revive
    logic; `DestroyObject()` called on a possibly-invalid store object.
    **Correction (2026-11-30):** the `dd52c0db` fix compared `NWNX_Creature_GetFaction()`
    against `STANDARD_FACTION_*`, which are one lower than NWNX (repute.fac) faction IDs,
    so it matched hostile and missed defender creatures. Fixed on `master` with
    `inc_faction_id.nss`; the same mismatch was fixed in `area_init.nss`,
    `area_refresh.nss`, `percep_advp1.nss` and `inc_henchman.nss`. Upstream's version
    is still `if (STANDARD_FACTION_DEFENDER)` (always true), so the upstream PR must use
    the NWNX IDs.
    **Status: not yet opened**
16. **`inc_adventurer.nss`** — `SelectAdventurerPath()`'s weighted-random walk had a
    wrong loop-exit condition, biasing which class path got picked.
    **Status: not yet opened**
17. **`70_mod_polymorph.nss`** — item ability bonuses were computed by re-passing the
    base struct instead of chaining the running total across ~10 equipment slots, so
    only the last-equipped item's bonus survived polymorph.
    **Status: not yet opened**
18. **`on_client_ent.nss`** — two bugs: base race stored on the module object instead
    of the entering PC (shared/clobbered across all players); `ON_MELEE_ATTACKED` and
    `ON_SPELLCASTAT` event-script handlers were swapped.
    **Status: not yet opened**

### Bigger / needs its own test plan, not a narrow one-liner

19. **`pptreas_open.nss`** — pickpocket-chest quantity rolls were structured so ~76% of
    opens gave 4 items and the "2" and "3" outcomes were unreachable; rewritten as
    nested `if (roll <= chance)` for a clean uniform 25/25/25/25 split across 1–4
    items. Verified by hand (range math re-checked 2026-09-26). Self-contained to one
    file but a real logic rewrite — PR should include a roll-sampling test plan.
    **Status: not yet opened**

### Must ship together (coupled files)

20. **`rand_bandit.nss` + `inc_rand_appear.nss`** — every `bandit_*` blueprint kept a
    static, blueprint-baked Race. Adds `RandomiseCreatureRacialType()` (gated to
    `bandit*` resrefs, excludes `duergar_slave`) plus a new `SetRacialTypeAndAppearance()`
    helper in `inc_rand_appear.nss` that updates the visual body model, not just the
    mechanical race field; race is now rolled before gender/appearance so head/portrait
    indices stay in range for the final race. These two files call into each other and
    must land as one PR, not split further. More of a small feature than a one-line fix.
    **Status: not yet opened**

## Newly identified: random spellbook assignment (`inc_rand_spell.nss`)

Found while examining the "Dev Random Wizard" (`testrandomcreatu.utc`, tag
`TestRandomCreature`) dev-seeding creature's spellbook mechanism.

21. **`inc_rand_spell.nss` — wasted spell slots when a level's weighted candidate pool
    sums to zero.** In every `while (nLeft > 0)` slot-filling loop (there are ~45 of
    these across the arcane and divine population functions), `nLeft--` happens
    unconditionally after each call to `_AddSpellFromTempArrays()`, even when that call
    found no valid candidate (`nWeightSum == 0` — e.g. every candidate for that level
    was feat-gated or already known) and therefore added nothing. The slot is silently
    dropped rather than retried or backfilled, leaving that level's spellbook shorter
    than its available slot count. This does **not** cause a level to be skipped
    entirely — level-by-level coverage 1–9 was verified structurally sound (see below)
    — but it can make an individual level's book thinner than intended on an unlucky
    weighting.
    **Status: partially fixed**, committed as `5bdcb391` on branch
    `fix/random-spellbook-dropped-slots` (not in `master`). Local branch `pr/random-spellbook-slots`
    carries that commit alone on `upstream/master`, for an upstream PR.
    Fix applied only to the 10 call sites in the Wizard/Sorcerer (non-bard) arcane
    branch, since that's the path "Dev Random Wizard" (and any Wizard/Sorcerer) uses.
    **Follow-up still needed:** the same `nFallbackLevel` argument should be threaded
    through the remaining ~35 call sites — the Bard branch (levels 0–6) in
    `_RandomSpellbookPopulateArcane()`, and all of `_RandomSpellbookPopulateDivine()`
    (Cleric/Druid/Paladin/Ranger) — for full coverage. Left out of this pass because
    those branches haven't been individually read/verified yet, and a 4241-line file is
    not somewhere to bulk-edit blind.

No other defect was found in the spellbook system: `_GetAvailableSpellSlots()` confirms
nonzero base slots at every level 0–9 for a 20th-level Wizard (checked `CLS_SPGN_WIZ.2da`
row 19 directly: `SpellLevel0..9 = 4,4,4,4,4,4,4,4,4,4`), and both
`_RandomSpellbookPopulateArcane()`'s non-Bard branch and `LoadSpellbook()`'s read-back
loop (`for i=0..9`) explicitly cover every level 1–9.
