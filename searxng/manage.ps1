#Requires -Version 5.1
<#
.SYNOPSIS
    Convenience wrapper around Docker Compose for the SearXNG stack on Windows.

.DESCRIPTION
    Manages the SearXNG + Valkey Docker Compose stack. Mirrors the behaviour of
    manage.sh for Windows users.

    start and restart abort with an error if the SearXNG secret key has not been
    replaced - the stack will not start with the default placeholder key.

.PARAMETER Command
    The management command to run. Defaults to 'start' if omitted.

    start      Start SearXNG and Valkey containers
    stop       Stop containers
    restart    Restart containers (apply config changes)
    logs       Follow container logs (Ctrl-C to exit)
    ps         Show running containers and port bindings
    pull       Pull latest Docker images
    update     Pull latest images and restart
    clean      Stop and remove all containers and volumes (irreversible)
    secret-key Generate a random secret key

.EXAMPLE
    .\manage.ps1 start

.EXAMPLE
    .\manage.ps1 logs

.EXAMPLE
    .\manage.ps1 secret-key
#>
[CmdletBinding()]
param(
    [ValidateSet('start', 'stop', 'restart', 'logs', 'ps', 'pull', 'update', 'clean', 'secret-key')]
    [string]$Command = 'start'
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
Set-Location $ScriptDir

function Write-Err($msg) { Write-Host "ERROR: $msg" -ForegroundColor Red }
function Write-Warn($msg) { Write-Host "WARNING: $msg" -ForegroundColor Yellow }

function Die($msg) {
    Write-Err $msg
    exit 1
}

# Abort unless settings.yml exists with a real secret key.
# settings.yml is gitignored and generated from settings.yml.example by setup,
# so a fresh clone has no settings.yml until setup runs.
function Assert-SecretKey {
    $settings = Join-Path $ScriptDir 'core-config\settings.yml'
    if (-not (Test-Path $settings)) {
        Write-Err 'settings.yml not found at:'
        Write-Host "         $settings" -ForegroundColor Red
        Write-Host '       It is generated from settings.yml.example on first setup.' -ForegroundColor Red
        Write-Host '       Run .\setup.ps1 from the repository root first.' -ForegroundColor Yellow
        exit 1
    }
    $content = Get-Content $settings -Raw
    if ($content -match 'CHANGE_ME_GENERATE_A_RANDOM_KEY') {
        Write-Err 'settings.yml still contains the default placeholder secret_key.'
        Write-Host '       A known secret key allows session tokens to be forged.' -ForegroundColor Red
        Write-Host '       Generate a new one:' -ForegroundColor Red
        Write-Host '         .\manage.ps1 secret-key' -ForegroundColor Yellow
        Write-Host "       Then replace CHANGE_ME_GENERATE_A_RANDOM_KEY in:" -ForegroundColor Red
        Write-Host "         $settings" -ForegroundColor Yellow
        exit 1
    }
}

# Verify docker compose is available.
if (-not (Get-Command 'docker' -ErrorAction SilentlyContinue)) {
    Die 'docker not found. Install Docker Desktop for Windows: https://docs.docker.com/desktop/install/windows-install/'
}

switch ($Command) {
    'start' {
        Assert-SecretKey
        Write-Host 'Starting SearXNG...'
        & docker compose up -d
    }
    'stop' {
        Write-Host 'Stopping SearXNG...'
        & docker compose down
    }
    'restart' {
        Assert-SecretKey
        Write-Host 'Restarting SearXNG...'
        & docker compose down
        & docker compose up -d
    }
    'logs' {
        & docker compose logs -f core
    }
    'ps' {
        & docker compose ps
    }
    'pull' {
        Write-Host 'Pulling latest images...'
        & docker compose pull
    }
    'update' {
        Assert-SecretKey
        Write-Host 'Updating SearXNG...'
        & docker compose pull
        & docker compose up -d
    }
    'clean' {
        Write-Host 'Stopping and removing all data...' -ForegroundColor Yellow
        $confirm = Read-Host 'This will delete all SearXNG data. Type YES to confirm'
        if ($confirm -ne 'YES') { Write-Host 'Cancelled.'; exit 0 }
        & docker compose down -v
    }
    'secret-key' {
        $rng  = [System.Security.Cryptography.RandomNumberGenerator]::Create()
        $buf  = New-Object byte[] 32
        $rng.GetBytes($buf)
        $rng.Dispose()
        Write-Host (($buf | ForEach-Object { '{0:x2}' -f $_ }) -join '')
    }
}

exit $LASTEXITCODE
