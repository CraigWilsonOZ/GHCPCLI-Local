#Requires -Version 5.1
<#
.SYNOPSIS
    Wire GitHub Copilot CLI to a local LLM backend on Windows.

.DESCRIPTION
    Sets the COPILOT_PROVIDER_* environment variables that the Copilot CLI reads
    at startup, then launches the unmodified copilot binary. All Copilot features
    work as normal, just powered by your local model.

    Supported backends: ollama, llamacpp, lmstudio

    The model MUST support tool use / function calling and have a context window
    of 32 768 tokens or higher. See docs/backends.md for verified working models.

.PARAMETER Backend
    Backend to use: ollama, llamacpp, or lmstudio.

.PARAMETER Model
    Model identifier to pass to the Copilot CLI.

.PARAMETER BaseUrl
    Provider base URL. Defaults are loaded from .env, falling back to:
      ollama   -> http://localhost:11434
      llamacpp -> http://localhost:28080/v1
      lmstudio -> http://127.0.0.1:1234/v1

.PARAMETER ApiKey
    Provider API key. Usually not needed for local backends.

.PARAMETER ListModels
    List models available on the selected backend, then exit.

.PARAMETER Online
    Clear COPILOT_OFFLINE, allowing Copilot to reach GitHub services.
    COPILOT_OFFLINE=true is the default.

.PARAMETER Yolo
    Auto-approve all tool calls without confirmation (passes --yolo).

.PARAMETER DryRun
    Print the environment that would be set without launching Copilot CLI.

.PARAMETER Resume
    Resume the last Copilot CLI session (passes --resume).

.PARAMETER MaxPromptTokens
    Set COPILOT_PROVIDER_MAX_PROMPT_TOKENS (default: 131072).

.PARAMETER MaxOutputTokens
    Set COPILOT_PROVIDER_MAX_OUTPUT_TOKENS (default: 65536).

.EXAMPLE
    .\copilot-local.ps1
    Interactive wizard - prompts for backend and model.

.EXAMPLE
    .\copilot-local.ps1 -Backend ollama -Model qwen3:14b

.EXAMPLE
    .\copilot-local.ps1 -Backend ollama -ListModels

.EXAMPLE
    .\copilot-local.ps1 -Backend llamacpp -BaseUrl http://127.0.0.1:28080/v1 -Model Qwen3-14B-Q4_K_M.gguf

.EXAMPLE
    .\copilot-local.ps1 -Backend ollama -Model qwen3:14b -DryRun
#>
[CmdletBinding()]
param(
    [ValidateSet('ollama', 'llamacpp', 'lmstudio', IgnoreCase = $false)]
    [string]$Backend,

    [string]$Model,
    [string]$BaseUrl,
    [string]$ApiKey,

    [switch]$ListModels,
    [switch]$Online,
    [switch]$Yolo,
    [switch]$DryRun,
    [switch]$Resume,

    [ValidateScript({ $_ -gt 0 })]
    [int]$MaxPromptTokens,

    [ValidateScript({ $_ -gt 0 })]
    [int]$MaxOutputTokens
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

# ---------------------------------------------------------------------------
# Colour helpers
# ---------------------------------------------------------------------------
function Write-Ok($msg)   { Write-Host "[ OK ] $msg" -ForegroundColor Green }
function Write-Info($msg) { Write-Host "[INFO] $msg" -ForegroundColor Cyan }
function Write-Warn($msg) { Write-Host "[WARN] $msg" -ForegroundColor Yellow }

function Die($msg) {
    Write-Host "[ERROR] $msg" -ForegroundColor Red
    exit 1
}

# ---------------------------------------------------------------------------
# Banner
# ---------------------------------------------------------------------------
function Show-Banner {
    Write-Host ''
    Write-Host '+===========================================================================+' -ForegroundColor Cyan
    Write-Host '|                                                                           |' -ForegroundColor Cyan
    Write-Host '|   COPILOT LOCAL   GitHub Copilot CLI x Ollama / llama.cpp / LM Studio     |' -ForegroundColor Cyan
    Write-Host '|  -----------------------------------------------------------------------  |' -ForegroundColor Cyan
    Write-Host '|   Run your AI coding assistant entirely offline, on your own hardware     |' -ForegroundColor Cyan
    Write-Host '|                                                                           |' -ForegroundColor Cyan
    Write-Host '+===========================================================================+' -ForegroundColor Cyan
    Write-Host ''
}

# ---------------------------------------------------------------------------
# Load .env from the script directory
# ---------------------------------------------------------------------------
$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$EnvFile   = Join-Path $ScriptDir '.env'

$cfg = @{
    DEFAULT_BACKEND        = 'llamacpp'
    DEFAULT_OLLAMA_URL     = 'http://localhost:11434'
    DEFAULT_OLLAMA_MODEL   = 'qwen3.6:35b'
    DEFAULT_LLAMACPP_URL   = 'http://localhost:28080/v1'
    DEFAULT_LLAMACPP_MODEL = 'Qwen3.6-35B-A3B-UD-Q4_K_M.gguf'
    DEFAULT_LMSTUDIO_URL   = 'http://127.0.0.1:1234/v1'
    DEFAULT_LMSTUDIO_MODEL = 'qwen/qwen3-8b'
}

if (Test-Path $EnvFile) {
    foreach ($line in Get-Content $EnvFile) {
        if ($line -match '^\s*#' -or $line -match '^\s*$') { continue }
        if ($line -match '^([A-Za-z_][A-Za-z0-9_]*)=(.*)$') {
            $cfg[$Matches[1]] = $Matches[2].Trim('"').Trim("'")
        }
    }
}

$DefaultBackend       = $cfg['DEFAULT_BACKEND']
$DefaultOllamaUrl     = $cfg['DEFAULT_OLLAMA_URL']
$DefaultOllamaModel   = $cfg['DEFAULT_OLLAMA_MODEL']
$DefaultLlamacppUrl   = $cfg['DEFAULT_LLAMACPP_URL']
$DefaultLlamacppModel = $cfg['DEFAULT_LLAMACPP_MODEL']
$DefaultLmstudioUrl   = $cfg['DEFAULT_LMSTUDIO_URL']
$DefaultLmstudioModel = $cfg['DEFAULT_LMSTUDIO_MODEL']

# Seed from environment variables when not supplied as parameters.
# NOTE: COPILOT_MODEL is intentionally NOT seeded here. This script exports
# $env:COPILOT_MODEL before launching copilot, and because a .ps1 runs in the
# same process, that value persists in the caller's session. Seeding from it
# would carry a previous run's model into the next run - e.g. selecting
# lmstudio interactively but inheriting the llamacpp model from a prior run.
# Use -Model to set the model explicitly; otherwise the per-backend default
# (from .env or the script fallback) is the source of truth.
if (-not $ApiKey          -and $env:COPILOT_PROVIDER_API_KEY)                    { $ApiKey          = $env:COPILOT_PROVIDER_API_KEY }
if (-not $MaxPromptTokens -and $env:COPILOT_PROVIDER_MAX_PROMPT_TOKENS)          { $MaxPromptTokens = [int]$env:COPILOT_PROVIDER_MAX_PROMPT_TOKENS }
if (-not $MaxOutputTokens -and $env:COPILOT_PROVIDER_MAX_OUTPUT_TOKENS)          { $MaxOutputTokens = [int]$env:COPILOT_PROVIDER_MAX_OUTPUT_TOKENS }
if (-not $MaxPromptTokens) { $MaxPromptTokens = 131072 }
if (-not $MaxOutputTokens) { $MaxOutputTokens = 65536 }

$OfflineMode = -not $Online

# ---------------------------------------------------------------------------
# HTTP helpers
# Invoke-RestMethod parses JSON responses automatically, returning typed
# objects. Invoke-WebRequest is used where only reachability matters.
# ---------------------------------------------------------------------------
function Invoke-Get([string]$Url) {
    return Invoke-RestMethod -Uri $Url -Method Get -TimeoutSec 10 -ErrorAction Stop
}

function Invoke-Post([string]$Url, [hashtable]$Body) {
    $json = $Body | ConvertTo-Json -Compress
    return Invoke-RestMethod -Uri $Url -Method Post `
        -ContentType 'application/json' -Body $json -TimeoutSec 10 -ErrorAction Stop
}

function Test-Reachable([string]$Url) {
    try {
        Invoke-WebRequest -Uri $Url -Method Get -TimeoutSec 3 -UseBasicParsing -ErrorAction Stop | Out-Null
        return $true
    } catch { return $false }
}

function TrimSlash([string]$Url) { $Url.TrimEnd('/') }

# Safe property getter. Set-StrictMode -Version Latest throws on any missing
# property access, so always go through PSObject.Properties for optional fields.
function Get-ObjProp($obj, [string]$name) {
    if ($null -eq $obj) { return $null }
    $p = $obj.PSObject.Properties[$name]
    return $(if ($null -ne $p) { $p.Value } else { $null })
}

# LM Studio uses context_length in some versions and max_context_length in
# others. Try both and return the string value, or '?' if neither is present.
function Get-LmCtx($obj) {
    $v = Get-ObjProp $obj 'context_length'
    if ($null -eq $v) { $v = Get-ObjProp $obj 'max_context_length' }
    return $(if ($null -ne $v) { "$v" } else { '?' })
}

# ---------------------------------------------------------------------------
# Model listing
# ---------------------------------------------------------------------------
function Write-TableHeader {
    Write-Host ''
    Write-Host ('{0,-45}  {1,-7}  {2}' -f 'MODEL', 'TOOLS', 'CONTEXT') -ForegroundColor White
    Write-Host ('{0,-45}  {1,-7}  {2}' -f ('-' * 45), '-------', '-------')
}

function Write-ToolsCol([string]$Val) {
    switch ($Val) {
        'yes'   { Write-Host ('{0,-7}' -f 'yes') -ForegroundColor Green  -NoNewline }
        'no'    { Write-Host ('{0,-7}' -f 'no')  -ForegroundColor Red    -NoNewline }
        default { Write-Host ('{0,-7}' -f '?')   -ForegroundColor Gray   -NoNewline }
    }
}

function Write-CtxCol($Ctx) {
    if ("$Ctx" -match '^\d+$') {
        $n = [int]$Ctx
        if     ($n -ge 65536) { Write-Host $Ctx -ForegroundColor Green  -NoNewline }
        elseif ($n -ge 32768) { Write-Host $Ctx -ForegroundColor Yellow -NoNewline }
        else                  { Write-Host $Ctx -ForegroundColor Red    -NoNewline }
    } else {
        Write-Host '?' -ForegroundColor Gray -NoNewline
    }
}

function List-OllamaModels {
    $tagsUrl = "$(TrimSlash $BaseUrl)/api/tags"
    Write-Info "Querying Ollama models from: $tagsUrl"

    $data   = Invoke-Get $tagsUrl
    $models = @($data.models)
    if (-not $models) { Write-Warn 'No models found.'; return }

    $showUrl = "$(TrimSlash $BaseUrl)/api/show"
    Write-TableHeader
    foreach ($m in $models) {
        $tools = '?'
        $ctx   = '?'
        try {
            $resp  = Invoke-Post $showUrl @{ model = $m.name }
            $tools = if ($resp.capabilities -contains 'tools') { 'yes' } else { 'no' }
            $ctx   = if ($resp.model_info.'llama.context_length') { $resp.model_info.'llama.context_length' } else { '?' }
        } catch {}
        Write-Host ('{0,-45}  ' -f $m.name) -NoNewline
        Write-ToolsCol $tools
        Write-Host '  ' -NoNewline
        Write-CtxCol $ctx
        Write-Host ''
    }
    Write-Host ''
}

function List-LlamacppModels {
    $modelsUrl = "$(TrimSlash $BaseUrl)/models"
    Write-Info "Querying llama.cpp models from: $modelsUrl"

    $data = Invoke-Get $modelsUrl
    $ids  = @($data.data | ForEach-Object { $_.id })
    if (-not $ids) { Write-Warn 'No models found.'; return }

    $toolsVal = 'no'
    $ctx      = '?'
    try {
        $baseNoV1 = (TrimSlash $BaseUrl) -replace '/v1$', ''
        $props    = Invoke-Get "$baseNoV1/props"
        $toolsVal = if ($props.chat_template_caps.supports_tools -eq $true) { 'yes' } else { 'no' }
        $ctx      = if ($props.default_generation_settings.n_ctx) { $props.default_generation_settings.n_ctx } else { '?' }
    } catch {}

    Write-TableHeader
    foreach ($id in $ids) {
        Write-Host ('{0,-45}  ' -f $id) -NoNewline
        Write-ToolsCol $toolsVal
        Write-Host '  ' -NoNewline
        Write-CtxCol $ctx
        Write-Host ''
    }
    Write-Host ''
}

function List-LmstudioModels {
    $modelsUrl = "$(TrimSlash $BaseUrl)/models"
    Write-Info "Querying LM Studio models from: $modelsUrl"

    $data    = Invoke-Get $modelsUrl
    $objects = @($data.data)
    if (-not $objects) {
        Write-Warn 'No models found - LM Studio only lists models that are currently loaded.'
        Write-Warn 'Load a model in LM Studio (Developer tab -> select model -> Load) then retry.'
        return
    }

    Write-TableHeader
    foreach ($obj in $objects) {
        $ctx = Get-LmCtx $obj
        Write-Host ('{0,-45}  ' -f $obj.id) -NoNewline
        Write-ToolsCol '?'
        Write-Host '  ' -NoNewline
        Write-CtxCol $ctx
        Write-Host ''
    }
    Write-Host '  (?) LM Studio does not expose tool use support via its API - check the model card.' -ForegroundColor Gray
    Write-Host ''
}

# ---------------------------------------------------------------------------
# Capability checks
# ---------------------------------------------------------------------------
function Check-CapsOllama {
    try { $resp = Invoke-Post "$(TrimSlash $BaseUrl)/api/show" @{ model = $Model } } catch { return }

    if ($resp.capabilities -contains 'tools') {
        Write-Ok 'Model supports tool use'
    } else {
        Write-Warn "Model '$Model' does not advertise tool use support."
        Write-Warn 'Copilot CLI requires function calling - choose a model that supports it.'
    }

    $mi  = Get-ObjProp $resp 'model_info'
    $ctx = Get-ObjProp $mi 'llama.context_length'
    if ($null -ne $ctx -and [int]$ctx -gt 0) {
        if ([int]$ctx -ge 32768) { Write-Ok "Context window: $ctx tokens" }
        else { Write-Warn "Context window is $ctx tokens - 32 768 or higher is recommended." }
    }
}

function Check-CapsLlamacpp {
    $baseNoV1 = (TrimSlash $BaseUrl) -replace '/v1$', ''
    try { $resp = Invoke-Get "$baseNoV1/props" } catch { return }

    $caps         = Get-ObjProp $resp 'chat_template_caps'
    $supportsTools = Get-ObjProp $caps 'supports_tools'
    if ($supportsTools -eq $true) {
        Write-Ok 'Model supports tool use'
    } else {
        Write-Warn 'Model may not support tool use - Copilot CLI requires function calling.'
        Write-Warn 'Choose a model whose chat template includes tool-call support.'
    }

    $genSettings = Get-ObjProp $resp 'default_generation_settings'
    $ctx         = Get-ObjProp $genSettings 'n_ctx'
    if ($null -ne $ctx -and [int]$ctx -gt 0) {
        if ([int]$ctx -ge 32768) { Write-Ok "Context window: $ctx tokens" }
        else { Write-Warn "Context window is $ctx tokens - 32 768 or higher is recommended." }
    }
}

function Check-CapsLmstudio {
    try { $resp = Invoke-Get "$(TrimSlash $BaseUrl)/models" } catch { return }

    $entry = $resp.data | Where-Object { $_.id -eq $Model } | Select-Object -First 1
    if ($entry) {
        $ctxVal = Get-LmCtx $entry
        if ($ctxVal -ne '?' -and [int]$ctxVal -gt 0) {
            if ([int]$ctxVal -ge 32768) { Write-Ok "Context window: $ctxVal tokens" }
            else { Write-Warn "Context window is $ctxVal tokens - 32 768 or higher is recommended." }
        }
    }

    Write-Warn 'LM Studio does not expose tool use support via its API.'
    Write-Warn "Verify manually that '$Model' supports function calling before use."
}

# ---------------------------------------------------------------------------
# Backend validation
# ---------------------------------------------------------------------------
function Validate-Ollama {
    $tagsUrl = "$(TrimSlash $BaseUrl)/api/tags"
    Write-Info "Checking Ollama endpoint: $tagsUrl"
    try { $data = Invoke-Get $tagsUrl } catch { Die "Could not reach Ollama at $BaseUrl" }
    Write-Ok 'Ollama is reachable'

    if ($Model) {
        $found = $data.models | Where-Object { $_.name -eq $Model }
        if (-not $found) {
            Write-Warn "Model '$Model' was not found in the Ollama model list."
            $avail = ($data.models | ForEach-Object { $_.name }) -join ', '
            if ($avail) { Write-Warn "Available: $avail" }
            Write-Warn "Pull it with: ollama pull $Model"
        } else {
            Write-Ok "Model '$Model' is available"
            Check-CapsOllama
        }
    }
}

function Validate-Llamacpp {
    $modelsUrl = "$(TrimSlash $BaseUrl)/models"
    Write-Info "Checking llama.cpp endpoint: $modelsUrl"
    try { $data = Invoke-Get $modelsUrl } catch { Die "Could not reach llama.cpp endpoint at $BaseUrl" }
    Write-Ok 'llama.cpp server is reachable'

    if ($Model) {
        $found = $data.data | Where-Object { $_.id -eq $Model }
        if (-not $found) {
            Write-Warn "Model '$Model' was not found in /v1/models output."
            $avail = ($data.data | ForEach-Object { $_.id }) -join ', '
            if ($avail) { Write-Warn "Available: $avail" }
            Write-Warn 'COPILOT_MODEL must exactly match the ID the server exposes.'
        } else {
            Write-Ok "Model '$Model' is available"
            Check-CapsLlamacpp
        }
    }
}

function Validate-Lmstudio {
    $modelsUrl = "$(TrimSlash $BaseUrl)/models"
    Write-Info "Checking LM Studio endpoint: $modelsUrl"
    try { $data = Invoke-Get $modelsUrl } catch { Die "Could not reach LM Studio endpoint at $BaseUrl" }
    Write-Ok 'LM Studio server is reachable'

    if ($Model) {
        $found = $data.data | Where-Object { $_.id -eq $Model }
        if (-not $found) {
            Write-Warn "Model '$Model' was not found in /v1/models output."
            $avail = ($data.data | ForEach-Object { $_.id }) -join ', '
            if ($avail) { Write-Warn "Available: $avail" }
            Write-Warn 'COPILOT_MODEL must exactly match the ID shown in LM Studio.'
        } else {
            Write-Ok "Model '$Model' is available"
            Check-CapsLmstudio
        }
    }
}

# ---------------------------------------------------------------------------
# MCP health check
# ---------------------------------------------------------------------------
function Check-McpHealth {
    $mcpJson = Join-Path $ScriptDir '.mcp.json'
    if (-not (Test-Path $mcpJson)) { return }

    try {
        $parsed = Get-Content $mcpJson -Raw | ConvertFrom-Json
    } catch {
        Write-Warn ".mcp.json could not be parsed - skipping MCP health check."
        return
    }
    $baseUrl = $parsed.mcpServers.PSObject.Properties.Value |
               ForEach-Object { $_.env.SEARXNG_BASE_URL } |
               Where-Object   { $_ } |
               Select-Object  -First 1

    if (-not $baseUrl) { return }

    if (Test-Reachable $baseUrl) {
        Write-Ok "SearXNG reachable at $baseUrl"
    } else {
        Write-Warn "SearXNG not reachable at $baseUrl - web search will be unavailable."
        Write-Warn 'Start it with: cd searxng ; .\manage.ps1 start'
    }
}

# ---------------------------------------------------------------------------
# Interactive prompts
# ---------------------------------------------------------------------------
function Select-Backend {
    Write-Host ''
    Write-Host "Select backend (default: $DefaultBackend):" -ForegroundColor White
    # Re-prompt until a valid, explicit selection is made. Empty input no longer
    # silently falls through to the default backend (the cause of "I picked
    # lmstudio but got llamacpp").
    while ($true) {
        $choice = (Read-Host '  1) ollama  /  2) llamacpp  /  3) lmstudio').Trim().ToLower()
        switch -Regex ($choice) {
            '^(ollama|1)$'   { $script:Backend = 'ollama';   return }
            '^(llamacpp|2)$' { $script:Backend = 'llamacpp'; return }
            '^(lmstudio|3)$' { $script:Backend = 'lmstudio'; return }
            default {
                Write-Warn "Enter 1, 2, or 3 (or ollama / llamacpp / lmstudio). You entered: '$choice'"
            }
        }
    }
}

function Prompt-Model {
    $defaultModel = switch ($Backend) {
        'ollama'   { $DefaultOllamaModel }
        'lmstudio' { $DefaultLmstudioModel }
        default    { $DefaultLlamacppModel }
    }

    Write-Host ''
    Write-Host 'Available models (if the backend is reachable):' -ForegroundColor White
    switch ($Backend) {
        'ollama'   { try { List-OllamaModels   } catch {} }
        'lmstudio' { try { List-LmstudioModels } catch {} }
        default    { try { List-LlamacppModels } catch {} }
    }

    Write-Host ''
    Write-Host '[NOTE] The model must support tool use / function calling' -ForegroundColor Yellow
    Write-Host '       and have a context window of 32k tokens or higher.' -ForegroundColor Yellow
    Write-Host ''
    $input = (Read-Host "Model name (default: $defaultModel)").Trim()
    $script:Model = if ($input) { $input } else { $defaultModel }
}

function Run-InteractivePrompt {
    if (-not $Backend) { Select-Backend }

    if (-not $BaseUrl) {
        $script:BaseUrl = switch ($Backend) {
            'ollama'   { $DefaultOllamaUrl }
            'llamacpp' { $DefaultLlamacppUrl }
            'lmstudio' { $DefaultLmstudioUrl }
        }
    }

    if ($Backend -eq 'lmstudio' -and $BaseUrl -notmatch '/v1$') {
        $script:BaseUrl = "$(TrimSlash $BaseUrl)/v1"
    }

    Write-Host ''
    Write-Host ("  Backend : {0}" -f $Backend) -ForegroundColor Cyan
    Write-Host ("  Base URL: {0}" -f $BaseUrl)

    if (-not $Model) { Prompt-Model }
    if (-not $Model) { Die 'Model name is required.' }
}

# ---------------------------------------------------------------------------
# Config summary
# ---------------------------------------------------------------------------
function Show-Config {
    $offlineVal = if ($env:COPILOT_OFFLINE) { $env:COPILOT_OFFLINE } else { 'false' }
    $apiKeyVal  = if ($env:COPILOT_PROVIDER_API_KEY) { '***set***' } else { '<unset>' }

    Write-Host ''
    Write-Host '+--- Copilot Local Provider Configuration --------+' -ForegroundColor Cyan
    Write-Host ('|  {0,-36}  {1}' -f 'COPILOT_PROVIDER_TYPE',     $env:COPILOT_PROVIDER_TYPE)
    Write-Host ('|  {0,-36}  {1}' -f 'COPILOT_PROVIDER_BASE_URL', $env:COPILOT_PROVIDER_BASE_URL)
    Write-Host ('|  {0,-36}  {1}' -f 'COPILOT_MODEL',             $env:COPILOT_MODEL)
    Write-Host ('|  {0,-36}  {1}' -f 'COPILOT_OFFLINE',           $offlineVal)
    Write-Host ('|  {0,-36}  {1}' -f 'COPILOT_PROVIDER_API_KEY',  $apiKeyVal)
    Write-Host ('|  {0,-36}  {1}' -f 'MAX_PROMPT_TOKENS',         $env:COPILOT_PROVIDER_MAX_PROMPT_TOKENS)
    Write-Host ('|  {0,-36}  {1}' -f 'MAX_OUTPUT_TOKENS',         $env:COPILOT_PROVIDER_MAX_OUTPUT_TOKENS)
    Write-Host '+-------------------------------------------------+' -ForegroundColor Cyan
    Write-Host ''
}

# ---------------------------------------------------------------------------
# Main
# ---------------------------------------------------------------------------
Show-Banner
Check-McpHealth

if (-not $Backend -and -not $ListModels) {
    Run-InteractivePrompt
} elseif (-not $Backend -and $ListModels) {
    Die '-Backend is required with -ListModels. Use -Backend ollama, llamacpp, or lmstudio.'
}

if (-not $BaseUrl) {
    $BaseUrl = switch ($Backend) {
        'ollama'   { $DefaultOllamaUrl }
        'llamacpp' { $DefaultLlamacppUrl }
        'lmstudio' { $DefaultLmstudioUrl }
        default    { Die "Unsupported backend: $Backend" }
    }
}

if ($Backend -eq 'lmstudio' -and $BaseUrl -notmatch '/v1$') {
    $BaseUrl = "$(TrimSlash $BaseUrl)/v1"
}
$BaseUrl = TrimSlash $BaseUrl

if ($ListModels) {
    switch ($Backend) {
        'ollama'   { List-OllamaModels }
        'llamacpp' { List-LlamacppModels }
        'lmstudio' { List-LmstudioModels }
    }
    exit 0
}

if (-not $Model) { Run-InteractivePrompt }
if (-not $Model) { Die 'Model name is required.' }

switch ($Backend) {
    'ollama'   { Validate-Ollama }
    'llamacpp' { Validate-Llamacpp }
    'lmstudio' { Validate-Lmstudio }
}

$env:COPILOT_PROVIDER_TYPE     = 'openai'
$env:COPILOT_PROVIDER_BASE_URL = if ($Backend -eq 'ollama') { "$BaseUrl/v1" } else { $BaseUrl }
$env:COPILOT_MODEL             = $Model

if ($OfflineMode) {
    $env:COPILOT_OFFLINE = 'true'
} else {
    Remove-Item Env:COPILOT_OFFLINE -ErrorAction SilentlyContinue
}

if ($ApiKey) {
    $env:COPILOT_PROVIDER_API_KEY = $ApiKey
} else {
    Remove-Item Env:COPILOT_PROVIDER_API_KEY -ErrorAction SilentlyContinue
}

$env:COPILOT_PROVIDER_MAX_PROMPT_TOKENS = $MaxPromptTokens.ToString()
$env:COPILOT_PROVIDER_MAX_OUTPUT_TOKENS = $MaxOutputTokens.ToString()

Show-Config

if ($DryRun) {
    Write-Info 'Dry run complete - Copilot CLI was not launched.'
    exit 0
}

if (-not (Get-Command copilot -ErrorAction SilentlyContinue)) {
    Die 'copilot not found in PATH. Install with: winget install GitHub.Copilot'
}

$copilotArgs = @()
if ($Yolo)   { $copilotArgs += '--yolo' }
if ($Resume) { $copilotArgs += '--resume' }

Write-Host 'Launching Copilot CLI...' -ForegroundColor Green
Write-Host ''

# MCP servers declared in .mcp.json are launched and managed by Copilot CLI
# itself via stdio transport - no pre-start needed here.
& copilot @copilotArgs
exit $LASTEXITCODE
