# The Frozen North — The Seed System

How the module precomputes its world offline, what lives in each of the six
seeded databases, and how to run a reseed without destroying anything.

Companion to `EVENT_SYSTEM.md` (which maps the whole machine and summarises
seeding as "Layer 1" in §1a) and `SPAWN_SYSTEM.md` (the step-by-step recipe for
adding a spawn). This document is the deep dive on Layer 1 alone. File
references are `path:line` into `src/nss/` unless stated otherwise.

The one-sentence version:

> **Seeding writes data; events read it.** Anything too expensive to compute
> while players are connected gets computed once on a throwaway server, stored
> in a SQLite campaign database, dumped to a text file, and committed.

---

## 1. Why seeding exists

A play server has to spawn a boss, roll its loot, and hand a player a treasure
map inside a single script call. It cannot afford to walk 500 item blueprints or
run an all-pairs shortest-path search. So all of that happens ahead of time, on
a **seed server** — a normal server run whose only job is to fill six databases
and then shut itself down.

The results ship with the repo as SQL dumps in `seeded_database/`. Live servers
load them and refuse to boot without them (§10).

| Database | Dump size | Written by | Rough cost |
|---|---|---|---|
| `spawns` | 34 KB | `seed_area_spawns.nss` | ~1 min |
| `treasures` | 4.8 MB | `seed_treasure.nss` | minutes |
| `randspellbooks` | 840 KB | `seed_rand_spells.nss` *(disabled)* | — |
| `prettify` | 3.3 MB | per-area `prettify_script` | ~40 min |
| `tmapsolutions` | 68 MB | `seed_treasuremap.nss` | ~4 hours |
| `areadistances` | 3.3 MB | `PrepareAreaTransitionDB` | ~7 min |

A full reseed from scratch is on the order of **five hours**, almost all of it
treasure maps. In practice most reseeds are far shorter, because three of the
six stages hash-check their inputs and skip work that hasn't changed (§7, §8,
§9) — which is also why the run script carefully *restores* the old databases
before starting rather than beginning from nothing.

---

## 2. Running a seed

`linux_run_server_dev_seed.sh` (and the `macos_`/`win_` equivalents). Every step
in it is load-bearing:

```
 1. rm .build/database/*.sqlite3
       sqlite LOADS a dump INTO an existing database rather than replacing it.
       Skipping this merges the old and new data together.

 2. sqlite3 .build/database/<db>.sqlite3 < seeded_database/<db>.txt
       Restore the committed dumps FIRST. Several stages compare hashes against
       existing rows and skip recomputation -- starting empty means paying the
       full ~5 hours and, for treasure maps, rerolling every player's maps.

 3. docker-compose -f docker-compose-dev-seed.yml up
       NWN_SERVERNAME="The Frozen North DEV SEED"
       ^^^^ the literal substring "SEED" in the server name is the trigger.

 4. (the server seeds, logs a summary, and shuts ITSELF down)

 5. sqlite3 database/<db>.sqlite3 .dump > seeded_database/<db>.txt
       Dumps overwrite the committed text files.

 6. python3 tools/replace_database_migration_numbers.py
       Pins the two `migrations` rows to the constant timestamp 1234567890,
       so a reseed that changed nothing produces no git diff.
```

Step 6 is what keeps `git status` honest. Without it every reseed would rewrite
the migration timestamps and show all six 80 MB files as modified regardless of
whether any content actually changed.

Note that `docker-compose-dev-seed.yml` also disables the profiler and InfluxDB
metrics and turns the log level up to 6 — a seed run is expected to be watched
through the log, since it has no players and no other output.

---

## 3. The stage machine

`on_mod_load.nss` is the module's `OnModuleLoad`. It raises the instruction
limit to 52M first (`:284`) so nothing TMIs, then forks:

```
 on_mod_load main()
   |
   +-- server name contains "SEED"?  (:293)
   |      |
   |      +-- rewrite EVERY area tag to its resref
   |      +-- SeedMonitor()          (:131)
   |      +-- return  (normal boot never happens on a seed server)
   |
   +-- otherwise: validate the seeded DBs (:333, :341), then normal boot
```

**The tag rewrite comes first, and it matters.** Its comment at `:296` explains
why: objects stored into a campaign database bake in whatever tag they had at
save time. If seeding ran with toolset tags and runtime used resrefs, every
`GetObjectByTag` lookup against a restored object would miss.

### The `seed_stage` / `seed_complete` protocol

`SeedMonitor()` is a self-ticking state machine. It reschedules itself every
second (`DelayCommand(1.0, SeedMonitor())`, `:278`) and only advances when the
current stage has raised the `seed_complete` module local:

```nwscript
int nStage    = GetLocalInt(GetModule(), "seed_stage");
int nComplete = GetLocalInt(GetModule(), "seed_complete");
if (nComplete)
{
    SetLocalInt(GetModule(), "seed_stage", nStage+1);
    ...
}
```

Stages come in two flavours, and the difference is the whole reason the
protocol exists:

- **Synchronous stages** (0, 3, 5) run to completion inside one script call and
  set `seed_complete` on the way out.
- **Asynchronous stages** (1 treasures, 2 spellbooks) *clear* `seed_complete`
  before launching, then raise it from their own tail — potentially many
  `DelayCommand` hops later. `SeedMonitor` just keeps ticking until they do.

Stage 4 (treasure maps) is synchronous but never clears the flag, so the monitor
advances on its next tick after `ExecuteScript` returns.

| Stage | Gate constant (`:24-32`) | Produces |
|---|---|---|
| 0 | `SEED_SPAWNS = 1` | trap points in `spawns`; area tags = resrefs |
| 1 | `SEED_TREASURES = 1` | the loot tables in `treasures` |
| 2 | `SEED_SPELLBOOKS = 0` | `randspellbooks` — **currently off** |
| 3 | `SEED_PRETTIFY_PLACEABLES = 1` | decorative placeable positions |
| 4 | `SEED_TREASUREMAPS = 1` | map puzzles + NUI drawings |
| 5 | `SEED_AREA_CONNECTIONS = 1` | the area-distance graph |

Setting a gate to `0` skips that stage entirely and leaves the existing database
untouched — which is how you reseed just treasures without paying four hours for
treasure maps. The constants carry their own cost estimates in comments.

When the stage counter runs past 5, `SeedMonitor` logs a per-stage summary of
what was and wasn't seeded and calls `NWNX_Administration_ShutdownServer()`
(`:274`). Docker exits, and the run script moves on to dumping.

---

## 4. Stage 0 — spawns

`seed_area_spawns.nss`, executed once per area.

Despite the name, **the only thing this stage stores is trap placement points.**
It walks the area tile grid at 10m intervals (`fMultiplier = 5.0` gives centres
at 5, 15, 25…), and at each tile centre:

1. spawns an `_area_validator` creature (`:54`) — the engine drops it onto the
   nearest walkable spot, so comparing where it *landed* against where it was
   *asked to go* is a walkability test
2. keeps the point only if it is ≥3m from the nearest door, the validator moved
   less than 2m, and the result is above `z = -2.0` (`:79`)
3. appends it to a CSV under the key `<arearesref>_traps` as a
   `#X#..#Y#..#Z#` encoded vector (`:83`)
4. destroys the validator

The entire loop is wrapped in `if (bTrapped)` (`:38`), keyed off the area's
`trapped` local, with a comment noting that it otherwise "does nothing except be
really slow and waste electricity."

`area_init.nss:638` reads the list back at boot to place traps.

> **Two things worth knowing about this stage.**
>
> The diagnostic at `:104` counts `<arearesref>_spawn<N>` keys — but nothing in
> `src/nss` writes those keys. The only `SetCampaignString("spawns", ...)` in
> the tree is the `_traps` one at `:83`, so those counters always read zero.
> Creature spawn *points* are area local variables rebuilt by `area_init` on
> every single boot, not seeded data. See `SPAWN_SYSTEM.md`.
>
> The stage's second job — setting every area tag to its resref — is arguably
> more important than its first, and is done again up front in `on_mod_load`
> (§3).

The stage also fires each area's own `init_script` local if it has one (`:95`),
which is the hook for area-specific seeding work.

Finally `SeedMonitor` stamps `SetCampaignInt("spawns", "finished", 1)`
(`on_mod_load.nss:175`) — the flag live servers check before booting.

---

## 5. Stage 1 — treasures

The big one, and the reason most people open this document. `seed_treasure.nss`
is 1434 lines and builds every loot table in the module.

### 5a. The container model

`treasures` does not store item rows. It stores **serialised placeable
containers**, each of which *is* one loot table.

`CreateTreasureContainer` (`:390`) spawns `_treas_container` placeables into the
`_TREASURE` system area on a grid — x by tier, y by category row — and tags them
by concatenation:

```
  _<Type><Rarity>T<tier>[NonUnique]

  _MeleeCommonT1        _ArmorRareT4NonUnique      _ScrollsT3
  _RangeUncommonT2      _ApparelCommonT5           _PotionsT1
  _MiscConsT2           _JewelsT5
```

Roughly 29 containers per tier × 5 tiers get created up front (`:838-882`).
Not every combination is meaningful — Scrolls, Potions, Misc, MiscCons and
Jewels have no rarity axis.

### 5b. Where the items come from

**First, the database is destroyed** (`:832`). This is deliberate and the
comment says why: if an item were removed from a seed chest, nothing would ever
delete the old row, and the item would keep appearing in loot forever.

Then a staging container, `_TreasureDistribution`, is filled from four sources:

1. **Hand-built seed chests** — `_MeleeSeed`, `_RangeSeed`, `_ArmorSeed`, copied
   in by `CopySeedContainerToDistribution` (`:367`). These are edited in the
   toolset and are how a builder adds a plain mundane item.

2. **The palette, by brute force** — `CreateTypeLoot` (`:398`) tries resrefs
   `weapon1` … `weapon499` and copies whatever resolves. Same for `armor`,
   `apparel`, `misc`. There is no manifest; **the naming convention *is* the
   manifest.** A new item named `weapon500` would be silently ignored.

3. **Procedural families** in `SeedTreasurePart2` (`:946`) —
   `PopulateChestWeapon` / `PopulateChestArmor` take a base chest and stamp out
   variants by model and colour swap plus item properties: High Quality, +1/+2/
   +3, Cold Iron, Blessed, and Composite ranged. Also ~350 explicit
   `CreateStagingScroll` calls, potions `potion1`…`potion89` binned by gold
   value, 44 traps read out of `traps.2da` and binned by `SetDC`, and hand-
   assigned gems.

4. **Manual one-offs** — the six stat manuals into `_MiscT5`, and poisons that
   get their first item property stripped and replaced with a charged
   cast-spell property so they can be used more than once (`AddPoisonToContainer`).

The work is split across two script invocations by
`DelayCommand(2.0, SeedTreasurePart2())` (`:943`) purely to stay under the
instruction limit.

### 5c. The classifier

`DistributeTreasureToStores` (`:445`) is the heart of the system. It runs once
per item in the staging container and decides which table that item belongs in.

```
  identify the item            (so GetGoldPieceValue is truthful)
  wands/rods -> 50 charges     (so value doesn't depend on stock charges)
  InitializeItem()             (weight reduction + AC value modifiers)
      |
      +-- CAN DESTROY THE ITEM if it evaluates to zero cost --> bail out
      |
  value > MAX_VALUE (22000)?   --> copy to _overvalue, log, destroy
  tier > 5?                    --> copy to _overvalue, log, destroy
      |
  tier  x  type  x  rarity  x  uniqueness
      |
  CopyItemToExistingTarget(oItem, GetObjectByTag("_"+sType+sRarity+sTier+sNonUnique))
```

The `_overvalue` chest is a diagnostic dumping ground: anything landing there is
a content bug, and it is logged with resref and value.

**Tier** comes from `GetItemTier` (`inc_treasure.nss:52`). Thresholds are on
gold value, but the multipliers are applied *first*, which is why a 300gp scroll
is not tier 2:

| | Value floor | Notes |
|---|---|---|
| T5 | 16000 | |
| T4 | 7000 | |
| T3 | 2000 | |
| T2 | 175 | scrolls use their own floor of 500 |
| T1 | — | everything else |

| Multiplier | Applies to |
|---|---|
| ×6 | spell scrolls |
| ×5 | `misc*` resrefs (junk and art), except `BASE_ITEM_LARGEBOX` |
| ×2 | wands and rods |

Two adjustments sit on top: an **unidentified** non-scroll item that lands in T1
is bumped to T2 ("too much magic gear encountered at low level"), and enchanted
**full plate** (base AC 8) counts one tier higher than its value suggests.

**Type** is decided by resref prefix first, then base item type: `Misc`,
`Scrolls`, `Apparel`, `Armor`, `Melee`, `Range`, `MiscCons`. Wands and rods are
force-routed to `MiscCons` regardless of anything else, as are `Misc` items that
`GetIsItemConsumableMisc` recognises (healer's kits, thieves' tools, anything
with a limited-use cast-spell property).

**Rarity** is a hardcoded base-item switch — there is no data file, so this
table is the reference:

| | Common | Uncommon | Rare |
|---|---|---|---|
| **Melee** | bastard sword, battleaxe, club, dagger, longsword, shortsword, warhammer, light mace, handaxe, quarterstaff | gloves, light flail, light hammer, halberd, shortspear, greatsword, greataxe, heavy flail, dwarven waraxe, morningstar | dire mace, double axe, rapier, scimitar, katana, kama, scythe, two-bladed sword, whip, trident, kukri, sickle, magic staff |
| **Range** | longbow, shortbow, dart, arrow | heavy/light crossbow, throwing axe, bolt | sling, shuriken, bullet |
| **Armor** | body AC 1–2, small shield, helmet | body AC 3–5 | body AC 0 and 6–8, tower shield |
| **Apparel** | belt, boots, bracer, cloak, gloves | ring | amulet |

**Uniqueness** marks an item `NonUnique` if it is tagged `non_unique`, carries
the `non_unique` local, *or* has a resref not starting `armor`/`weapon`/
`apparel`. That last clause is what routes every vanilla `nw_` item into the
non-unique tables — which matters because creatures dropping their own equipment
need to run through the same +1/+2/+3 tiering as everything else.

### 5d. The second index, and persistence

`CreateContainersForItemTypesByTier` (`:729`) walks all of Armor / Range / Melee
/ Apparel / Scrolls × 3 rarities × 5 tiers × unique/non-unique and copies every
item a **second** time into per-base-item containers:

```
  _BaseItem<n>T<tier>[AC<n>][NonUnique]
```

created on demand and living in the `_TREASUREBASEITM` area. Bracers are merged
into gloves ("one happy union of hand socks"). This is the index for lookups
that need "a tier 3 longsword" rather than "a tier 3 rare melee weapon".

`CountItemsThroughTiers` (`:681`) then does the actual persisting. For every
placeable in `_TREASURE` it:

- counts the inventory, and **destroys the container if it is empty** — which is
  why the runtime lookup needs a fallback path (§5e)
- stamps the count into the container's `item_count` local, description and name
- calls `StoreCampaignObject("treasures", tag, container)`

A failed store is treated as fatal: it logs and calls
`NWNX_Administration_ShutdownServer()` (`:716-721`) rather than let a partially
built loot database get dumped and committed.

Finally (`:1426-1430`):

```nwscript
SetCampaignInt("treasures", "finished", 1);
SetCampaignInt("treasures", "fingerprint_time", SQLite_GetTimeStamp());
```

`finished` gates server boot. `fingerprint_time` is a reseed stamp — each PC
stores the value that was current when their items were last checked, and
`inc_itemupdate.nss:606` compares the two to decide whether a player's gear (and
`:618`, their house storage) needs revalidating after a reseed changed item
definitions.

### 5e. The round trip at runtime

Worth reading alongside the above, because it is the mirror image:

```
 BOOT   on_mod_load:690+   LoadTreasureContainer / LoadTreasureContainerByBaseItem
                           -> RetrieveCampaignObject back into _TREASURE
                              and _TREASUREBASEITM at the same grid coordinates
        on_mod_load:753    treasure_ready = 1

 PLAY   inc_lootselect.nss
          roll loot type      (potions 12, jewels 7, scrolls 6, melee 5, ...)
          roll tier           (base weight x a sigmoid on area CR;
                               midpoints T3=7, T4=10, T5=13)
          roll rarity + uniqueness
          SelectLootStorageChest (:897) rebuilds the SAME tag string
              -> falls back to the NonUnique chest if the unique one
                 doesn't exist (it was destroyed for being empty)
          pick a random item out of it and copy it to the target
```

The tag string is the entire interface between the two halves. Nothing else is
shared, which is why a typo in a type or rarity name fails silently as an empty
chest rather than a compile error — `SelectLootStorageChest` logs
`wanted to get an item from nonexistent chest:` when that happens.

---

## 6. Stage 2 — random spellbooks

`seed_rand_spells.nss`. **Currently disabled** (`SEED_SPELLBOOKS = 0`), but the
committed `randspellbooks.txt` is from when it last ran.

The problem it solves: NWN generates a caster's spell selection at spawn time,
which is expensive and non-deterministic. So the seeder precomputes spellbooks
per creature blueprint and per level.

```
 main()
   scan EVERY creature blueprint via NWNX_Util_GetFirstResRef/GetNextResRef
   keep the ones whose VarTable has BOTH `seed_spellbook` and `spawn_script`
   |
 SpellbookSeedLoop()
   for each collected resref:
       spawn it in the _ENCOUNTERS area
       poll once a second for `seed_spellbook_complete` on the creature
       (300-tick timeout, warns and moves on)
       destroy it, next
   |
 SeedAdventurers()
   same again for every adventurer path x level 12 down to 1,
   abandoning a path early once a creature reports `noncaster`
   -> seed_complete = 1
```

The polling loop with a timeout is the pattern to notice: the creature signals
its own completion from its spawn script, so the seeder never has to know how
long a given spellbook takes.

---

## 7. Stage 3 — prettify placeables

Decorative clutter — rocks, plants, debris — placed procedurally rather than by
hand, so areas don't have hundreds of hand-positioned props in the toolset.

Driven from `SeedMonitor` (`on_mod_load.nss:202-245`), which for each area runs
its `prettify_script` local *only if* `DoesAreaNeedPrettifySeeding`
(`inc_prettify.nss:408`) says so. That check compares a stored per-area tile
hash against `GetAreaTileHash` (`:187`) — so an area whose tiles haven't changed
is skipped with `"tiles are unchanged, no need to reprettify"` in the log, and
`UpdatePrettifySavedHashForArea` (`:425`) records the new hash afterwards.

That hash check is what turns a 40-minute stage into a few seconds on a reseed
where only one area changed. It is also why step 2 of the run script (§2) has to
restore the old `prettify.sqlite3` first — an empty database means every hash
misses.

Placement candidates are validated by `CanPrettifiedPlaceableBePlacedAtLocation`
(`:250`) against surface material criteria, and stored via
`WritePrettifiedPlaceableLocationToDB` (`:453`) into the `placeables` table.
`LoadAllPrettifyPlaceables` (`:508`) recreates them at every boot.

The per-area `NWNX_Util_SetInstructionsExecuted(0)` reset at `on_mod_load.nss:211`
carries a good comment: this stage manages to TMI even with the limit already
raised to 52M.

---

## 8. Stage 4 — treasure maps

`seed_treasuremap.nss`. Read its header comment before touching anything here.

> ### Never delete `tmapsolutions.sqlite3`
>
> Treasure maps held by players store only a **puzzle ID** and an ACR. The
> location and the NUI drawing are looked up from this database. Delete it and
> every puzzle ID is reassigned — so every existing player map silently points
> somewhere else.
>
> This is why `linux_run_server_dev_seed.sh` restores the dump before the run
> instead of starting clean, and why this stage is written as a *reconciliation*
> rather than a generation.

For each area that `CanAreaHaveTreasureMaps` accepts, the stage re-examines
every stored puzzle and only redoes work when one of three things changed:

| Trigger | Response |
|---|---|
| area's min ACR changed | update `minacr`, recalculate the drawing |
| solution location no longer valid | relocate within the area; if no valid spot exists, delete the row |
| area tile hash moved | recalculate the drawing JSON, keep the location |

Then it tops the area up to its expected puzzle count —
`TREASUREMAP_SEED_DENSITY` (0.025) × width × height, minimum 1
(`inc_treasuremap.nss:31`). Areas that are no longer eligible get all their
puzzles deleted.

Two implementation details worth carrying forward if you edit this:

- The `while (1)` wrapper around the `SqlStep` loop exists because editing a row
  mid-iteration silently ends the query. The code restarts the whole scan every
  time it edits something, and breaks out only on a clean pass.
- There is a documented escape hatch for forcing a full rebuild of the drawings
  *without* moving any solutions — open the file externally and run:
  ```sql
  update treasuremaps set tilehash=0;
  ```
  Every area then looks like its tiles changed, so all JSON is regenerated while
  puzzle IDs and locations stay put.

---

## 9. Stage 5 — area connections

Two calls (`on_mod_load.nss:257-262`):

`InitialiseAreas()` (`:104`) runs `area_init` for every non-`_`, non-prefab
area. This is the same function normal boot uses — see `EVENT_SYSTEM.md` §4 and
`SPAWN_SYSTEM.md` — and it is what populates the `connection<N>` locals the next
step consumes.

`PrepareAreaTransitionDB` (`inc_areadist.nss:81`) then builds an all-pairs
shortest-path matrix over the area graph. It is a literal Floyd–Warshall,
commented with the Wikipedia pseudocode it follows line by line:

```
  build the |V| x |V| distance matrix, initialised to infinity
  fill in direct edges from each area's connection locals
      |
  hash the matrix  (NWNX_Util_Hash(JsonDump(jDist)), :169)
      |
      +-- hash matches `areadistshash`?  --> "Hashes match. Skip rebuilding
      |                                       DB this time!" and return
      |
  set self-distances to zero
  the k/i/j triple loop
  DELETE FROM areadists, then reinsert everything in one transaction
  store the new hash
```

The hash short-circuit at `:174-185` is the same pattern as prettify: the
expensive part is skipped entirely unless the area graph actually changed. The
constant `~7 minutes if changed else just ~1 minute of area_init loop` on the
gate constant refers exactly to this.

Runtime consumers query `areadists` for area-to-area distance
(`inc_areadist.nss:317`) and next-hop (`:346`) — used by wandering NPCs,
adventurer pathing, and anything that needs to know how far apart two areas are
in the world graph rather than in metres.

---

## 10. What a live server does with all this

Normal boot refuses to start on missing seed data (`on_mod_load.nss:333-350`):

```nwscript
if (GetCampaignInt("spawns", "finished") != 1)      // :333
{
    NWNX_Administration_SetPlayerPassword(GetRandomUUID());
    ... SendDiscordLogMessage("Cannot start server - ...");
    DelayCommand(60.0, NWNX_Administration_ShutdownServer());
    return;
}
else if (GetCampaignInt("treasures", "finished") != 1)   // :341
{ ... same ... }
```

Setting a random player password before shutting down is the important part —
it makes the broken server unjoinable rather than letting players in to a world
with no loot.

From there:

1. `LoadAllPrettifyPlaceables()` and the `LoadTreasureContainer*` loops restore
   the seeded objects (`:690-750`).
2. `BuildTreasureStagingToObjectsDB()`, then `treasure_ready = 1` (`:753`).
3. The module heartbeat is initially `mod_check_init`, which shouts
   "Initializing..." each beat and does nothing else until it sees
   `treasure_ready`. Then it restores the instruction limit and the real
   passwords, **swaps the heartbeat to `on_mod_heartb`**, fires the "server is
   ready" webhook and sets `init_complete`.

That heartbeat swap is the moment the server is actually open.

There is also a kill switch: `treas_taint.nss` sets `treasure_tainted` on the
module, and `inc_lootselect.nss:950-958` refuses to generate any loot at all
while either `treasure_ready` is unset or `treasure_tainted` is set, telling
connected players so rather than silently dropping nothing.

---

## 11. Notes and oddities

Observations recorded while documenting, not a to-do list. None of these are
known to cause a bug today:

- **`item_count` is write-only.** `seed_treasure.nss:712` sets it on every
  container and nothing in `src/nss` ever reads it. The runtime uses its own
  inventory walk cached in an `average_gold_value` local
  (`inc_lootselect.nss:924-944`).
- **Two unbounded loops carry a bound in their comment.** Both distribution
  passes (`seed_treasure.nss:932` and `:1409`) are preceded by
  `// stop at 2000, it could be an infinite loop at this point`, but neither
  loop checks `nCount` against anything.
- **`gen_treasure` is dead.** `on_mod_load.nss:820` is reachable only through
  `if (FALSE && ...)`; the `else` branch that just sets `treasure_ready`
  always wins.
- **The `spawns` DB is misnamed** — see the callout in §4.
- `EVENT_SYSTEM.md` §1a cites `on_mod_load.nss:291` for seed-mode detection;
  it is now `:293`. Line references in these documents drift — treat them as
  starting points and `grep` for the symbol.

---

## 12. Quick reference

**I changed some item blueprints.** Reseed with `SEED_TREASURES = 1` and every
other gate `0`. Minutes, not hours.

**I edited an area's tiles.** Prettify and treasure maps both hash-check tiles,
so run those two stages and let the hash checks skip everything else.

**I added or moved an area transition.** `SEED_AREA_CONNECTIONS = 1`.

**I added a new weapon/armor/apparel/misc blueprint.** Make sure the resref
follows `weapon<N>` / `armor<N>` / `apparel<N>` / `misc<N>` and that `N` is
under 500, or `CreateTypeLoot` will never find it.

**An item is showing up in the wrong tier.** Trace `GetItemTier`
(`inc_treasure.nss:52`) with the item's identified gold value, remembering the
scroll/wand/misc multipliers are applied before the thresholds.

**An item never shows up at all.** Check the seed log for `Overvalued Item` and
look in the `_overvalue` chest; check whether its container was destroyed for
being empty; check whether `InitializeItem` zeroed its cost.

**A player says their treasure map is wrong after an update.** Confirm nobody
deleted `tmapsolutions.sqlite3` (§8).
