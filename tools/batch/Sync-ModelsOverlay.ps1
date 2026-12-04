#requires -Version 5.1
<#
Sync-ModelsOverlay.ps1 - replica e valida o overlay local de modelos nos worktrees.

Copia SOMENTE o overlay .opencode/opencode.jsonc (byte a byte, sem credenciais
ou outros arquivos locais) para os worktrees de um lote (integracao + tarefas,
por -BatchId) ou para um caminho especifico (-WorktreePath). Antes de copiar,
valida: sintaxe JSONC; todas as nove personas com modelo (nenhuma cai em modelo
default silenciosamente); provedor autorizado (padrao opencode-go; openrouter
somente com modelos free e configuracao explicita; OpenCode Zen sempre negado).
Falha de validacao interrompe a execucao. Nao altera modelos existentes nem
configuracoes globais. Verifique em runtime se a sessao movida recarrega o
overlay; copiar o arquivo nao garante aplicacao (docs/workflow/GIT_WORKTREES.md).

Runbook: docs/workflow/GIT_WORKTREES.md. Exemplos:
  powershell -NoProfile -ExecutionPolicy Bypass -File tools/batch/Sync-ModelsOverlay.ps1 -BatchId batch-2026-12-05-auth
  powershell -NoProfile -ExecutionPolicy Bypass -File tools/batch/Sync-ModelsOverlay.ps1 -WorktreePath "C:\area\batch-x-int"
  powershell -NoProfile -ExecutionPolicy Bypass -File tools/batch/Sync-ModelsOverlay.ps1 -BatchId batch-2026-12-05-auth -AllowedProviders opencode-go,openrouter
#>
[CmdletBinding()]
param(
    [AllowEmptyString()][string]$BatchId,
    [AllowEmptyString()][string]$WorktreePath,
    [AllowEmptyString()][string]$WorktreeArea,
    [string[]]$AllowedProviders = @('opencode-go')
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'BatchKit.lib.ps1')

try {
    $hasBatch = -not [string]::IsNullOrWhiteSpace($BatchId)
    $hasPath = -not [string]::IsNullOrWhiteSpace($WorktreePath)
    if ($hasBatch -eq $hasPath) {
        throw "Informe exatamente um destino: -BatchId <lote> (integracao + tarefas) OU -WorktreePath <caminho>."
    }

    $mainRoot = Resolve-KitMainRoot -ScriptDir $PSScriptRoot
    $AllowedProviders = @(ConvertTo-KitList -Value $AllowedProviders)
    if ($AllowedProviders.Count -eq 0) { $AllowedProviders = @('opencode-go') }

    # Valida ANTES de copiar: interrompe se persona sem modelo ou provedor nao autorizado.
    $overlayModels = Test-KitModelsOverlay -Path (Join-Path $mainRoot '.opencode\opencode.jsonc') -AllowedProviders $AllowedProviders
    Write-Output "Overlay de modelos validado: $($overlayModels.Count) persona(s); provedores autorizados: $($AllowedProviders -join ', ')."

    if ($hasPath) {
        $targets = @($WorktreePath)
    }
    else {
        Assert-KitBatchId -BatchId $BatchId
        $area = Resolve-KitWorktreeArea -MainRoot $mainRoot -WorktreeArea $WorktreeArea
        $intBranch = "int/$BatchId"
        if (-not (Test-KitBranchExists -MainRoot $mainRoot -Branch $intBranch)) {
            throw "Lote '$BatchId' inexistente (branch '$intBranch' nao encontrada)."
        }
        $inventory = Get-KitWorktreeInventory -MainRoot $mainRoot
        $targets = @()
        foreach ($e in $inventory) {
            if ($e.Branch -eq "refs/heads/$intBranch" -or $e.Branch -like "refs/heads/task/$BatchId/*") {
                $targets += ($e.Path -replace '/', '\')
            }
        }
        if ($targets.Count -eq 0) {
            throw "Nenhum worktree registrado para o lote '$BatchId'."
        }
    }

    foreach ($t in $targets) {
        if (-not (Test-Path -LiteralPath $t)) {
            Write-Output "IGNORADO (pasta inexistente/orfa): $t"
            continue
        }
        $status = Sync-KitOverlayToWorktree -MainRoot $mainRoot -WorktreeDir $t -AllowedProviders $AllowedProviders
        Write-Output "$t : $status"
    }
    exit 0
}
catch {
    Write-Error $_.Exception.Message
    exit 1
}
