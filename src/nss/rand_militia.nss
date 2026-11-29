#include "nwnx_creature"
#include "inc_rand_equip"
#include "inc_rand_appear"
#include "inc_ai_bow"

// Bow switching (inc_ai_bow): defaults for militia placed in areas before the
// blueprint carried these variables. A value set on the creature wins.
const float MILITIA_BOW_ENGAGE_DISTANCE = 3.0;
const float MILITIA_BOW_NEXT_TARGET_DISTANCE = 3.0;

void main()
{
    RandomiseGenderAndAppearance();
    RandomiseCreatureSoundset_Average();
    int nRoll = Random(100);
    int nWeaponType = BASE_ITEM_SHORTSWORD;
    if (nRoll < 40)
    {
        nWeaponType = BASE_ITEM_CLUB;
    }
    else if (nRoll < 45)
    {
        nWeaponType = BASE_ITEM_HANDAXE;
    }
    else if (nRoll < 55)
    {
        nWeaponType = BASE_ITEM_LIGHTMACE;
    }
    else if (nRoll < 60)
    {
        nWeaponType = BASE_ITEM_SICKLE;
    }
    // 10% chance to go to t2 (high quality), 1% to roll a unique...
    object oMain = TryEquippingRandomItemOfTier(nWeaponType, 1 + (d10() == 10), 1, OBJECT_SELF, INVENTORY_SLOT_RIGHTHAND);

    if (GetLocalFloat(OBJECT_SELF, BOW_ENGAGE_DISTANCE_VAR) <= 0.0)
        SetLocalFloat(OBJECT_SELF, BOW_ENGAGE_DISTANCE_VAR, MILITIA_BOW_ENGAGE_DISTANCE);
    if (GetLocalFloat(OBJECT_SELF, BOW_NEXT_TARGET_DISTANCE_VAR) <= 0.0)
        SetLocalFloat(OBJECT_SELF, BOW_NEXT_TARGET_DISTANCE_VAR, MILITIA_BOW_NEXT_TARGET_DISTANCE);
}
