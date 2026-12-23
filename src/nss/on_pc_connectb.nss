// on_pc_connectb: NWNX_ON_CLIENT_CONNECT_BEFORE
//
// Logs the connecting IP. A client connecting as a DM is refused unless its public CD key
// is whitelisted in env_dm.2da or it is an admin in env.2da (CD key and player name).
// The DM password alone is not enough, except on a dev server, where this check is skipped.

#include "nwnx_events"
#include "inc_debug"

// Rows read from env_dm.2da (the setup scripts write rows 0-3)
const int ENV_DM_MAX_ROWS = 9;

// TRUE if sCDKey is on one of the rows of env_dm.2da
int GetIsWhitelistedDMCDKey(string sCDKey)
{
    if (sCDKey == "")
        return FALSE;

    int nRow;
    for (nRow = 0; nRow < ENV_DM_MAX_ROWS; nRow++)
    {
        if (Get2DAString("env_dm", "Value", nRow) == sCDKey)
            return TRUE;
    }
    return FALSE;
}

void main()
{
    string sIP = NWNX_Events_GetEventData("IP_ADDRESS");
    int nDM = StringToInt(NWNX_Events_GetEventData("IS_DM"));

    WriteTimestampedLogEntry("Connecting IP: "+sIP);

    if (nDM != 1)
        return;

    string sKey = NWNX_Events_GetEventData("CDKEY");
    string sName = NWNX_Events_GetEventData("PLAYER_NAME");

    // Dev servers ("DEV" in the server name, see on_mod_load) let anyone with the DM password in
    if (GetIsDevServer())
    {
        WriteTimestampedLogEntry("Dev server: DM CD key check skipped for "+sName);
        return;
    }

    if (GetIsWhitelistedDMCDKey(sKey)
        || GetIsEnvAdmin(sKey, sName, ENV_ADMIN_CDKEY_ROW)
        || GetIsEnvAdmin(sKey, sName, ENV_SECONDARY_ADMIN_CDKEY_ROW))
        return;

    WriteTimestampedLogEntry(sName+" attempted to connect as a DM without a whitelisted CD Key: "+sKey+" IP: "+sIP);
    WriteTimestampedLogEntry("WARNING: This may possibly mean an intruder has gained access to the DM password!");
    SendDiscordLogMessage("WARNING: "+sName+" (****"+GetStringRight(sKey, 4)+") attempted to connect as a DM with the correct password, but the CD Key was not whitelisted.");
    NWNX_Events_SetEventResult("Your CD key is not allowed to log in as a DM on this server.");
    NWNX_Events_SkipEvent();
}
