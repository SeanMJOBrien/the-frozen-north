// inc_faction_id: faction IDs as NWNX_Creature_GetFaction/SetFaction use them
//
// NWNX faction IDs are the row numbers in the module's repute.fac (src/fac/repute.fac.json),
// which start with the PC faction. They are not the STANDARD_FACTION_* constants, which
// ChangeToStandardFaction and GetStandardFactionReputation use and which start at Hostile:
//
//   faction    NWNX / repute.fac    STANDARD_FACTION_*
//   PC         0                    -
//   Hostile    1                    0
//   Commoner   2                    1
//   Merchant   3                    2
//   Defender   4                    3

const int NWNX_FACTION_ID_PC       = 0;
const int NWNX_FACTION_ID_HOSTILE  = 1;
const int NWNX_FACTION_ID_COMMONER = 2;
const int NWNX_FACTION_ID_MERCHANT = 3;
const int NWNX_FACTION_ID_DEFENDER = 4;

// TRUE if nFactionId (an NWNX faction ID) is Commoner, Merchant or Defender
int GetIsNWNXFactionIdPeaceful(int nFactionId)
{
    return nFactionId == NWNX_FACTION_ID_COMMONER
        || nFactionId == NWNX_FACTION_ID_MERCHANT
        || nFactionId == NWNX_FACTION_ID_DEFENDER;
}
