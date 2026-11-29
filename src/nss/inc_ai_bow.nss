// inc_ai_bow: distance-based bow/melee switching for creatures that carry both
//
// Turned on per creature by a local float on it (militia.utc sets both):
//   bow_engage_distance      - use the bow against a target at least this far away
//                              (militia: 3m). Unset or 0: this include does nothing
//                              and the AI chooses weapons as before.
//   bow_next_target_distance - after the previous target died, use the bow if the
//                              next target is further than this (militia: 3m).
//                              Unset: bow_engage_distance.
//
// The choice sticks to the target, so a target hovering near a threshold doesn't
// make the creature swap every round: with the bow out it keeps shooting until the
// target is within BOW_MELEE_DISTANCE, and with the melee weapon out it keeps it
// until the target is at least bow_engage_distance away.
//
// Weapons come from the locals ai_onspawn stores: "range_weapon", "melee_weapon"
// and "offhand". Used by both AIs a creature can run: the ai_* scripts (inc_ai_combat)
// and, once hired as a follower, the j_ai_* scripts (j_inc_generic_ai).
//
// Keep this file free of #includes so either AI can pull it in.

// Locals on the creature (set in the toolset)
const string BOW_ENGAGE_DISTANCE_VAR      = "bow_engage_distance";
const string BOW_NEXT_TARGET_DISTANCE_VAR = "bow_next_target_distance";

// With the bow out, switch to melee once the target is this close
const float BOW_MELEE_DISTANCE = 3.0;

// Internal state on the creature
const string BOW_TARGET_VAR = "bow_target";   // target the choice was made for
const string BOW_MODE_VAR   = "bow_mode";     // TRUE: bow chosen for BOW_TARGET_VAR

// TRUE if the creature uses this include (has a bow and an engage distance)
int GetBowAIEnabled(object oCreature = OBJECT_SELF)
{
    return GetLocalFloat(oCreature, BOW_ENGAGE_DISTANCE_VAR) > 0.0
        && GetIsObjectValid(GetLocalObject(oCreature, "range_weapon"));
}

// Equips the stored ranged weapon if it isn't already in hand
void BowEquipRanged()
{
    object oRange = GetLocalObject(OBJECT_SELF, "range_weapon");
    if (GetIsObjectValid(oRange) && GetItemPossessor(oRange) == OBJECT_SELF
        && GetItemInSlot(INVENTORY_SLOT_RIGHTHAND) != oRange)
    {
        ActionEquipItem(oRange, INVENTORY_SLOT_RIGHTHAND);
    }
}

// Equips the stored melee weapon (and offhand) if a ranged weapon or nothing is in hand
void BowEquipMelee()
{
    object oWeapon = GetItemInSlot(INVENTORY_SLOT_RIGHTHAND);
    if (GetIsObjectValid(oWeapon) && !GetWeaponRanged(oWeapon))
        return;

    object oMelee = GetLocalObject(OBJECT_SELF, "melee_weapon");
    if (!GetIsObjectValid(oMelee) || GetItemPossessor(oMelee) != OBJECT_SELF)
        return;
    ActionEquipItem(oMelee, INVENTORY_SLOT_RIGHTHAND);

    object oOffhand = GetLocalObject(OBJECT_SELF, "offhand");
    if (GetIsObjectValid(oOffhand) && GetItemPossessor(oOffhand) == OBJECT_SELF)
        ActionEquipItem(oOffhand, INVENTORY_SLOT_LEFTHAND);
}

// Chooses bow or melee against oTarget, queues the equip, and returns TRUE for the bow.
// Call once per combat round, before queueing the attack.
int BowChooseWeaponForTarget(object oTarget)
{
    float fDistance = GetDistanceToObject(oTarget);
    object oLast = GetLocalObject(OBJECT_SELF, BOW_TARGET_VAR);
    int bBow = GetLocalInt(OBJECT_SELF, BOW_MODE_VAR);

    if (oTarget != oLast)
    {
        // New target. Right after a kill the shorter "next target" distance applies.
        float fThreshold = GetLocalFloat(OBJECT_SELF, BOW_ENGAGE_DISTANCE_VAR);
        if (GetIsObjectValid(oLast) && GetIsDead(oLast))
        {
            float fNext = GetLocalFloat(OBJECT_SELF, BOW_NEXT_TARGET_DISTANCE_VAR);
            if (fNext > 0.0)
                bBow = fDistance > fNext;
            else
                bBow = fDistance >= fThreshold;
        }
        else
        {
            bBow = fDistance >= fThreshold;
        }
        SetLocalObject(OBJECT_SELF, BOW_TARGET_VAR, oTarget);
    }
    else if (bBow && fDistance < BOW_MELEE_DISTANCE)
    {
        bBow = FALSE;   // the target closed to melee
    }
    else if (!bBow && fDistance >= GetLocalFloat(OBJECT_SELF, BOW_ENGAGE_DISTANCE_VAR))
    {
        bBow = TRUE;    // the target moved out of reach
    }

    SetLocalInt(OBJECT_SELF, BOW_MODE_VAR, bBow);
    if (bBow)
        BowEquipRanged();
    else
        BowEquipMelee();
    return bBow;
}
