#include "nwnx_webhook"

// Log it to a description object that can be viewed if set for debug.
// Optionally, put it in the log as well regardless
void SendDebugMessage(string sMessage, int bLog = FALSE);

// Returns the player's name, level, and character
string PlayerDetailedName(object oPC);

// TRUE if the server is running in a development environment
// Only developers can set the necessary variable to do this on the "live" server
int GetIsDevServer();

// True if oPC is a developer, as defined in the env files
int GetIsDeveloper(object oPC);

string PlayerDetailedName(object oPC)
{
    return GetPCPlayerName(oPC)+" (L"+IntToString(GetHitDice(oPC))+" "+GetName(oPC)+")";
}

void AppendServerError(string sError)
{
    object oError = GetObjectByTag("_error");
    string sErrors = GetLocalString(oError, "errors");

    SetEventScript(oError, EVENT_SCRIPT_PLACEABLE_ON_HEARTBEAT, "error_hb");

    SetLocalString(oError, "errors", sErrors+"|"+sError);
}

void SendDebugMessage(string sMessage, int bLog = FALSE)
{
    if (bLog) WriteTimestampedLogEntry(sMessage);

    if (GetLocalInt(GetModule(), "debug_verbose") == 1) SendMessageToPC(GetFirstPC(), "** DEBUG: "+sMessage+" **");
}

int GetIsDevServer()
{
    if (GetLocalInt(GetModule(), "dev") != 0)
    {
        return 1;
    }
    return 0;
}

// env.2da rows that hold the admins' public CD keys; each admin's player name is on the next row
const int ENV_ADMIN_CDKEY_ROW = 0;
const int ENV_SECONDARY_ADMIN_CDKEY_ROW = 4;

// TRUE if sCDKey and sPlayerName match the admin whose CD key is on row nKeyRow of env.2da.
// An empty row (**** in the file) never matches.
int GetIsEnvAdmin(string sCDKey, string sPlayerName, int nKeyRow)
{
    string sAdminCDKey = Get2DAString("env", "Value", nKeyRow);
    string sAdminName = Get2DAString("env", "Value", nKeyRow + 1);

    if (sAdminCDKey == "" || sAdminName == "")
        return FALSE;

    return sCDKey == sAdminCDKey && sPlayerName == sAdminName;
}

int GetIsDeveloper(object oPC)
{
    string sPCCDKey = GetPCPublicCDKey(oPC);
    string sPCName = GetPCPlayerName(oPC);

    // Each admin is checked on its own, so an empty first admin does not hide the second one
    if (!GetIsEnvAdmin(sPCCDKey, sPCName, ENV_ADMIN_CDKEY_ROW)
        && !GetIsEnvAdmin(sPCCDKey, sPCName, ENV_SECONDARY_ADMIN_CDKEY_ROW))
        return FALSE;

    SendMessageToPC(oPC, "Your Public CD Key --> " + sPCCDKey);
    SendMessageToPC(oPC, "Your PC Player Name --> " + sPCName);
    return TRUE;
}

void SendDiscordLogMessage(string sMessage)
{
// TODO: Refactor to include "inc_webhook" and use the same constant instead of a "magic number"
    string sDiscordKey = Get2DAString("env", "Value", 2);

    if (sDiscordKey == "") return;

    if (GetLocalInt(GetModule(), "dev") == 0)
    {
        NWNX_WebHook_SendWebHookHTTPS("discordapp.com", sDiscordKey, sMessage);
    }
    else
    {
        // Try anyway
        NWNX_WebHook_SendWebHookHTTPS("discordapp.com", sDiscordKey, sMessage);
        // But the log is good
        WriteTimestampedLogEntry("Webhook message: " + sMessage);
    }
}

//void main(){}

