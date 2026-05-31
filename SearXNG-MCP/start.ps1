#Requires -Version 5.1
<#
.SYNOPSIS
    Run the SearXNG MCP server on Windows for standalone testing.

.DESCRIPTION
    Loads .env (if present) and runs the searxng-mcp entry point. Use this only
    to test the server by hand.

    Do NOT use this script as the MCP command in .mcp.json. MCP speaks
    newline-delimited JSON-RPC over stdio, and a PowerShell wrapper re-encodes
    that stream (BOM, UTF-16/UTF-8, CRLF), corrupting the protocol so the client
    cannot connect. setup.ps1 therefore points .mcp.json directly at
    .venv\Scripts\searxng-mcp.exe and supplies env vars via the env block.
#>
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path

# Load .env if present. Values are single-quoted by setup.ps1 for bash safety;
# strip outer quotes so PowerShell receives the raw value.
$envFile = Join-Path $ScriptDir '.env'
if (Test-Path $envFile) {
    foreach ($line in Get-Content $envFile) {
        if ($line -match '^\s*#' -or $line -match '^\s*$') { continue }
        if ($line -match "^([A-Za-z_][A-Za-z0-9_]*)=(.*)$") {
            $val = $Matches[2].Trim("'").Trim('"')
            [System.Environment]::SetEnvironmentVariable($Matches[1], $val)
        }
    }
}

$venvExe = Join-Path $ScriptDir '.venv\Scripts\searxng-mcp.exe'
if (-not (Test-Path $venvExe)) {
    Write-Error "searxng-mcp not found at $venvExe. Run setup.ps1 to install it."
    exit 1
}

& $venvExe
exit $LASTEXITCODE
