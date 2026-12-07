#requires -Version 5.1
<#
Start-OpenCode.ps1 - abre o OpenCode SEMPRE na raiz do projeto derivado do
template, com o caminho informado explicitamente ao cliente.

- Resolve a raiz pela POSICAO DESTE SCRIPT (tools\), nao pelo CWD do terminal:
  funciona chamado de qualquer pasta (inclusive da pasta pai ChatGPT\) e passa
  o caminho explicitamente ao OpenCode (`opencode <raiz>`).
- Valida que a raiz contem a configuracao e os perfis do template antes de
  abrir (opencode.jsonc, perfis em .opencode\agents\, personas canonicas em
  docs\agents\): recusa abrir na pasta errada ou num projeto sem o template.
- Sessao NOVA por padrao. Retomada deliberada somente com -SessionId <id>
  (o script valida que a sessao pertence ao Location deste projeto antes de
  reabri-la, e recusa sessoes de outros projetos/diretorios).
- Nao modifica configuracoes globais do OpenCode; nao cria nem remove nada.

Uso:
  powershell -NoProfile -ExecutionPolicy Bypass -File tools\Start-OpenCode.ps1
  powershell -NoProfile -ExecutionPolicy Bypass -File tools\Start-OpenCode.ps1 -SessionId ses_xxx

Fallback de modelos e franquias: docs/workflow/MODEL_FALLBACK.md.
#>
[CmdletBinding()]
param(
    # Raiz do projeto. Padrao: pasta pai de tools\ (a raiz do checkout).
    [string]$Root,
    # Retomada deliberada: ID da sessao existente DESTE projeto. Omitido = sessao nova.
    [string]$SessionId
)

$ErrorActionPreference = 'Stop'

if (-not (Get-Command opencode -ErrorAction SilentlyContinue)) {
    throw "Comando 'opencode' nao encontrado no PATH. Instale o OpenCode v2 antes de continuar."
}

# 1) Raiz resolvida pela posicao do script - nunca pelo CWD do terminal.
if ([string]::IsNullOrWhiteSpace($Root)) {
    $Root = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
}
$Root = (Resolve-Path -LiteralPath $Root).Path

# 2) Valida que a raiz e um checkout do template (config + perfis + personas).
$required = @(
    'opencode.jsonc',
    '.opencode\agents\orchestrator.md',
    '.opencode\README.md',
    'AGENTS.md',
    'docs\agents\orchestrator.md'
)
foreach ($rel in $required) {
    if (-not (Test-Path -LiteralPath (Join-Path $Root $rel))) {
        throw "Raiz invalida ('$Root'): falta '$rel'. Este script abre apenas projetos derivados do template - ele evita iniciar o OpenCode na pasta pai (ex.: ChatGPT\) ou em pastas sem a configuracao do projeto."
    }
}

# 3) Monta a invocacao com o CAMINHO EXPLICITO do projeto ao OpenCode.
$opencodeArgs = @($Root)

if (-not [string]::IsNullOrWhiteSpace($SessionId)) {
    # 4) Retomada deliberada: valida que a sessao pertence ao Location correto.
    #    Consulta local (opencode api get /api/session*) e liberada pela matriz
    #    do template; aqui e chamada manual pelo usuario, fora de sessao de agente.
    $info = & opencode api get "/api/session/$SessionId" 2>$null | ConvertFrom-Json
    $location = $info.data.location.directory
    if ([string]::IsNullOrWhiteSpace($location)) {
        throw "Sessao '$SessionId' nao encontrada. Verifique o ID com 'opencode api get /api/session?limit=...' ou abra uma sessao nova (omitindo -SessionId)."
    }
    $canonicalRoot = ($Root -replace '/', '\').TrimEnd('\')
    $canonicalLocation = ($location -replace '/', '\').TrimEnd('\')
    if ($canonicalLocation -ne $canonicalRoot) {
        throw "A sessao '$SessionId' pertence a outro projeto ('$location') e nao pode ser reaberta aqui ('$Root'). Use o script na raiz desse projeto ou abra uma sessao nova."
    }
    $opencodeArgs += @('--session', $SessionId)
    Write-Host "Retomando a sessao $SessionId na raiz do projeto: $Root" -ForegroundColor Cyan
}
else {
    Write-Host "Abrindo sessao nova na raiz do projeto: $Root" -ForegroundColor Cyan
}

# 5) Abre o OpenCode (TUI) com o caminho explicito; sem --continue/--session:
#    sessao nova no projeto validado (sessoes de outros projetos nao sao
#    reutilizadas - o OpenCode escopa sessoes por projeto/diretorio).
& opencode @opencodeArgs
