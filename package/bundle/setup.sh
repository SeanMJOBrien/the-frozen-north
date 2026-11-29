#!/bin/bash
# First-run configuration for The Frozen North server bundle.
# Asks a few questions, then writes only the env files: .env, config/server.env,
# override/env.2da and override/env_dm.2da.
# Sourced by start.sh; can also be run directly (or via: ./start.sh --reconfigure).
# Non-interactive use: preset TFN_SERVER_NAME, TFN_PLAYER_PASSWORD, TFN_DM_PASSWORD,
# TFN_ADMIN_NAME, TFN_ADMIN_CDKEY, TFN_DM_CDKEYS, TFN_PORT, TFN_PUBLIC, TFN_DISCORD_WEBHOOK.

cd "$(dirname "$0")" || exit 1

ask() { # ask VAR "prompt" "default"
    local var="$1" prompt="$2" default="$3" reply
    if [ -n "${!var+x}" ]; then return; fi
    if [ -n "$default" ]; then read -r -p "$prompt [$default]: " reply; else read -r -p "$prompt: " reply; fi
    printf -v "$var" '%s' "${reply:-$default}"
}

clean() { printf '%s' "$1" | tr -d '\r\n'; }

# env_file values are taken literally, so drop characters that docker compose may interpret.
sanitize() { printf '%s' "$1" | tr -d '\r\n$"'"'"'\\#'; }

# Format a value for a 2DA cell: **** when empty, quoted when it contains whitespace.
twoda_value() {
    local s; s="$(clean "$1")"; s=${s//\"/}
    if [ -z "$s" ]; then printf '****'
    elif [[ "$s" =~ [[:space:]] ]]; then printf '"%s"' "$s"
    else printf '%s' "$s"; fi
}

random_password() {
    LC_ALL=C tr -dc 'A-Za-z0-9' < /dev/urandom | head -c 12
}

echo
echo "=== The Frozen North server setup ==="
echo "Press Enter to accept the value in [brackets]."
echo

ask TFN_SERVER_NAME "Server name" "The Frozen North"
ask TFN_PORT "UDP port players connect to" "5134"
ask TFN_PUBLIC "List on the public server list? (y/n)" "n"
ask TFN_PLAYER_PASSWORD "Password players need to join (blank = none)" ""
ask TFN_DM_PASSWORD "DM password (blank = generate one)" ""
ask TFN_ADMIN_NAME "Admin player name (your NWN account/player name; blank = none)" ""
if [ -n "$TFN_ADMIN_NAME" ]; then
    ask TFN_ADMIN_CDKEY "Admin public CD key (8 characters, shown in the NWN:EE main menu; blank = none)" ""
else
    TFN_ADMIN_CDKEY=""
fi
ask TFN_DM_CDKEYS "Public CD keys allowed to log in as DM (comma-separated, up to 4, blank = none)" ""
ask TFN_DISCORD_WEBHOOK "Discord webhook URL for server log messages (blank = none)" ""

if ! [[ "$TFN_PORT" =~ ^[0-9]+$ ]] || [ "$TFN_PORT" -lt 1 ] || [ "$TFN_PORT" -gt 65535 ]; then
    echo "Invalid port '$TFN_PORT', using 5134."; TFN_PORT=5134
fi
case "$TFN_PUBLIC" in [Yy]*) public=1 ;; *) public=0 ;; esac
generated_dm=0
if [ -z "$TFN_DM_PASSWORD" ]; then TFN_DM_PASSWORD="$(random_password)"; generated_dm=1; fi

mkdir -p config override

# --- .env (read by docker compose for the port mapping and platform)
platform="linux/amd64"
{
    echo "TFN_PORT=$TFN_PORT"
    echo "TFN_PLATFORM=$platform"
} > .env

# --- config/server.env (passed to the server container)
{
    echo "NWN_PUBLICSERVER=$public"
    echo "NWN_SERVERNAME=$(sanitize "$TFN_SERVER_NAME")"
    echo "NWN_DMPASSWORD=$(sanitize "$TFN_DM_PASSWORD")"
    [ -n "$TFN_PLAYER_PASSWORD" ] && echo "NWN_PLAYERPASSWORD=$(sanitize "$TFN_PLAYER_PASSWORD")"
} > config/server.env

# --- override/env.2da (admin identity + Discord webhook)
{
    echo "2DA V2.0"
    echo
    echo "         Label                      Value"
    echo "0        AdminCDKey                 $(twoda_value "$TFN_ADMIN_CDKEY")"
    echo "1        AdminName                  $(twoda_value "$TFN_ADMIN_NAME")"
    echo "2        DiscordSecret              $(twoda_value "$TFN_DISCORD_WEBHOOK")"
    echo "3        DiscordBugReportSecret     $(twoda_value "$TFN_DISCORD_WEBHOOK")"
    echo "4        SecondaryAdminCDKey        ****"
    echo "5        SecondaryAdminName         ****"
} > override/env.2da

# --- override/env_dm.2da (whitelisted DM CD keys)
IFS=',' read -r -a dm_keys <<< "$TFN_DM_CDKEYS"
{
    echo "2DA V2.0"
    echo
    echo "         Value"
    for idx in 0 1 2 3; do
        key="$(printf '%s' "${dm_keys[$idx]-}" | tr -d '[:space:]')"
        echo "$idx        $(twoda_value "$key")"
    done
} > override/env_dm.2da

echo
echo "(The characters \$ \" ' \\ # are removed from names and passwords.)"
echo "Settings saved. To change them later run: ./start.sh --reconfigure"
echo "  Server name:     $(sanitize "$TFN_SERVER_NAME")"
echo "  Port (UDP):      $TFN_PORT"
pw="$(sanitize "$TFN_PLAYER_PASSWORD")"; echo "  Player password: ${pw:-(none)}"
if [ "$generated_dm" = 1 ]; then echo "  DM password:     $(sanitize "$TFN_DM_PASSWORD")   (generated - write it down)"
else echo "  DM password:     $(sanitize "$TFN_DM_PASSWORD")"; fi
