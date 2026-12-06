#requires -Version 5.1
<#
Start-OpenCode.ps1 - abre o OpenCode SEMPRE na raiz do projeto derivado do
template, independentemente do diretorio atual do terminal.

- Resolve a raiz pela POSICAO DESTE SCRIPT (tools\), nao pelo CWD do terminal:
  funciona chamado de qualquer pasta (inclusive da pasta pai ChatGPT\).
- Valida que a raiz contem a configuracao e os perfis do template antes de
  abrir (opencode.jsonc, perfis em .opencode\agents\, personas canonicas em
  docs\agents\): recusa abrir na pasta errada ou num projeto sem o template.
- Nao modifica configuracoes globais do OpenCode; nao cria nem remove nada.
- Sessao NOVA por padrao (sem --continue/--session): o OpenCode escopa sessoes
  por projeto/diretorio, entao sessoes de outro projeto nao sao reutilizadas
  inadvertidamente. Para retomar deliberadamente, use -ExtraArgs.
- Funciona em projetos derivados do GitHub Template: derivados trazem a mesma
  estrutura, e a validacao passa.

Uso:
  powershell -NoProfile -ExecutionPolicy Bypass -File tools\Start-OpenCode.ps1
  powershell -NoProfile -ExecutionPolicy Bypass -File tools\Start-OpenCode.ps1 -ExtraArgs "--session","ses_xxx"
  powershell -NoProfile -ExecutionPolicy Bypass -File tools\Start-OpenCode.ps1 -ExtraArgs "--model","opencode-go/glm-5.3-flash"

Fallback de modelos e franquias: docs/workflow/MODEL_FALLBACK.md.
#>
[CmdletBinding()]
param(
    # Raiz do projeto. Padrao: pasta pai de tools\ (a raiz do checkout).
    [string]$Root,
    # Argumentos repassados ao opencode (ex.: "--session","ses_xxx"; "--model","provider/model").
    [string[]]$ExtraArgs = @()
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

# 3) Garante que a sessao abre com CWD na raiz validada (nunca na pasta pai).
if ((Get-Location).Path -ne $Root) {
    Write-Host "Abrindo o OpenCode na raiz do projeto: $Root" -ForegroundColor Cyan
    Set-Location -LiteralPath $Root
}

# 4) Abre o OpenCode (TUI). Sem --continue/--session: sessao nova na raiz.
& opencode @ExtraArgs
