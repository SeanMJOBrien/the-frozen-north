# First-run configuration for The Frozen North server bundle (Windows).
# Writes only the env files: .env, config\server.env, override\env.2da, override\env_dm.2da. Run via start.bat.
$ErrorActionPreference = 'Stop'
Set-Location $PSScriptRoot

function Ask([string]$Prompt, [string]$Default = '') {
    $suffix = if ($Default) { " [$Default]" } else { '' }
    $reply = Read-Host "$Prompt$suffix"
    if ([string]::IsNullOrWhiteSpace($reply)) { return $Default }
    return $reply.Trim()
}
function Clean([string]$s) { return ($s -replace "[\r\n]", '') }
function Sanitize([string]$s) { return ($s -replace '[\r\n$"''\\#]', '') }
function TwoDaValue([string]$s) {
    $s = (Clean $s).Replace('"', '')
    if ($s -eq '') { return '****' }
    if ($s -match '\s') { return '"' + $s + '"' }
    return $s
}

Write-Host ''
Write-Host '=== The Frozen North server setup ==='
Write-Host 'Press Enter to accept the value in [brackets].'
Write-Host ''

$name     = Ask 'Server name' 'The Frozen North'
$port     = Ask 'UDP port players connect to' '5134'
$public   = Ask 'List on the public server list? (y/n)' 'n'
$playerPw = Ask 'Password players need to join (blank = none)'
$dmPw     = Ask 'DM password (blank = generate one)'
$adminName = Ask 'Admin player name (your NWN account/player name; blank = none)'
$adminKey = ''
if ($adminName) { $adminKey = Ask 'Admin public CD key (8 characters, shown in the NWN:EE main menu; blank = none)' }
$dmKeys   = Ask 'Public CD keys allowed to log in as DM (comma-separated, up to 4, blank = none)'
$webhook  = Ask 'Discord webhook URL for server log messages (blank = none)'

if ($port -notmatch '^\d+$' -or [int]$port -lt 1 -or [int]$port -gt 65535) {
    Write-Host "Invalid port '$port', using 5134."; $port = '5134'
}
$publicFlag = if ($public -match '^[Yy]') { '1' } else { '0' }
$generated = $false
if (-not $dmPw) {
    $chars = [char[]]'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789'
    $dmPw = -join (1..12 | ForEach-Object { $chars[(Get-Random -Maximum $chars.Length)] })
    $generated = $true
}

foreach ($dir in 'config', 'override') { New-Item -ItemType Directory -Force $dir | Out-Null }

$utf8 = New-Object System.Text.UTF8Encoding($false)
[IO.File]::WriteAllText("$PSScriptRoot\.env", "TFN_PORT=$port`nTFN_PLATFORM=linux/amd64`n", $utf8)

$serverEnv = @(
    "NWN_PUBLICSERVER=$publicFlag",
    "NWN_SERVERNAME=$(Sanitize $name)",
    "NWN_DMPASSWORD=$(Sanitize $dmPw)"
)
if ($playerPw) { $serverEnv += "NWN_PLAYERPASSWORD=$(Sanitize $playerPw)" }
[IO.File]::WriteAllText("$PSScriptRoot\config\server.env", ($serverEnv -join "`n") + "`n", $utf8)

$env2da = @(
    '2DA V2.0', '',
    '         Label                      Value',
    "0        AdminCDKey                 $(TwoDaValue $adminKey)",
    "1        AdminName                  $(TwoDaValue $adminName)",
    "2        DiscordSecret              $(TwoDaValue $webhook)",
    "3        DiscordBugReportSecret     $(TwoDaValue $webhook)",
    '4        SecondaryAdminCDKey        ****',
    '5        SecondaryAdminName         ****'
)
[IO.File]::WriteAllText("$PSScriptRoot\override\env.2da", ($env2da -join "`n") + "`n", $utf8)

$keys = @($dmKeys -split ',' | ForEach-Object { $_.Trim() } | Where-Object { $_ })
$dm2da = @('2DA V2.0', '', '         Value')
foreach ($i in 0..3) {
    $k = if ($i -lt $keys.Count) { $keys[$i] } else { '' }
    $dm2da += "$i        $(TwoDaValue $k)"
}
[IO.File]::WriteAllText("$PSScriptRoot\override\env_dm.2da", ($dm2da -join "`n") + "`n", $utf8)

Write-Host ''
Write-Host 'Settings saved. To change them later run: start.bat --reconfigure'
Write-Host "(The characters $ \"  \ # are removed from names and passwords.)"
Write-Host "  Server name:     $(Sanitize $name)"
Write-Host "  Port (UDP):      $port"
Write-Host "  Player password: $(if ($playerPw) { Sanitize $playerPw } else { '(none)' })"
Write-Host "  DM password:     $(Sanitize $dmPw)$(if ($generated) { '   (generated - write it down)' })"
