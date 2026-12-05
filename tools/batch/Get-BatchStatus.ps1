#requires -Version 5.1
<#
Get-BatchStatus.ps1 - estado factual corrente de um lote (somente leitura).

Nao modifica arquivos, branches ou worktrees. Deriva tudo do estado real do Git.

Runbook: docs/workflow/GIT_WORKTREES.md. Exemplos:
  powershell -NoProfile -ExecutionPolicy Bypass -File tools/batch/Get-BatchStatus.ps1 -BatchId batch-2026-12-05-auth
  powershell -NoProfile -ExecutionPolicy Bypass -File tools/batch/Get-BatchStatus.ps1 -All
#>
[CmdletBinding()]
param(
    [AllowEmptyString()][string]$BatchId,
    [switch]$All,
    [AllowEmptyString()][string]$WorktreeArea
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'BatchKit.lib.ps1')

try {
    if (-not $All -and [string]::IsNullOrWhiteSpace($BatchId)) {
        throw "Informe -BatchId <id> ou -All."
    }
    if (-not $All) { Assert-KitBatchId -BatchId $BatchId }

    $mainRoot = Resolve-KitMainRoot -ScriptDir $PSScriptRoot
    $area = Resolve-KitWorktreeArea -MainRoot $mainRoot -WorktreeArea $WorktreeArea

    $listBatches = {
        $res = Invoke-KitGit -RepoDir $mainRoot -GitArgs @('for-each-ref', '--format=%(refname:short)', 'refs/heads/int/')
        @($res.Text -split "`r?`n" | Where-Object { $_ -ne '' } | ForEach-Object { $_.Substring('int/'.Length) })
    }

    $ids = @()
    if ($All) { $ids = @(& $listBatches) } else { $ids = @($BatchId) }

    if ($All -and $ids.Count -eq 0) { Write-Output "Nenhum lote (branch int/*) no repositorio: $mainRoot"; exit 0 }

    foreach ($id in $ids) {
        $facts = Get-KitBatchFacts -MainRoot $mainRoot -BatchId $id -Area $area
        Write-Output "=== Lote: $id ==="
        Write-Output "Checkout principal: $($facts.MainRoot)"
        if (-not $facts.IntExists) {
            Write-Output "Branch de integracao: int/$id INEXISTENTE (lote nao inicializado ou ja finalizado)."
            continue
        }
        Write-Output "Branch de integracao: int/$id (HEAD $($facts.IntCommit.Substring(0, 10)))"
        Write-Output "Commit base comum (merge-base com main): $($facts.BaseCommit)"
        $drift = Get-KitMainTreeDrift -MainRoot $mainRoot -BatchId $id -Area $area
        if (-not $drift.BaselinePresent) {
            Write-Output "Arvore principal: baseline ausente (lote anterior a revisao do drill 2); comparacao de alteracoes cruzadas indisponivel."
        }
        else {
            Write-Output "Arvore principal: baseline com $($drift.PreExistingCount) alteracao(oes) pre-existente(s) do usuario; nova(s) desde o inicio do lote: $($drift.NewEntries.Count)"
            foreach ($e in $drift.NewEntries) { Write-Output "  - $e" }
        }
        if ($facts.IntWorktreeOk) {
            Write-Output "Worktree de integracao: $($facts.IntWorktree) | sujeira: $($facts.IntDirtyCount) arquivo(s) | overlay: $($facts.IntOverlay) | checkpoint vivo: $($facts.CheckpointVivo)"
        }
        elseif ($facts.IntWorktree) {
            Write-Output "Worktree de integracao: $($facts.IntWorktree) | PASTA INEXISTENTE (registro orfao)."
        }
        else {
            Write-Output "Worktree de integracao: nao registrado."
        }
        foreach ($t in $facts.Tasks) {
            $state = if ($t.Integrated) { 'integrada' } else { 'NAO integrada' }
            if ($t.WorktreeOk) {
                Write-Output "Tarefa $($t.Slug): $($state) | commit $($t.Commit.Substring(0, 10)) | worktree ok | sujeira: $($t.DirtyCount) arquivo(s) | overlay: $($t.Overlay)"
            }
            elseif ($t.Worktree) {
                Write-Output "Tarefa $($t.Slug): $($state) | commit $($t.Commit.Substring(0, 10)) | worktree ORFAO (pasta inexistente: $($t.Worktree))."
            }
            else {
                Write-Output "Tarefa $($t.Slug): $($state) | commit $($t.Commit.Substring(0, 10)) | sem worktree registrado."
            }
        }
        if ($facts.Orphans.Count -gt 0) {
            Write-Output "Registros orfaos do lote (pasta inexistente):"
            foreach ($o in $facts.Orphans) { Write-Output "  - $($o.Branch) -> $($o.Path)" }
            Write-Output "  (prune e decisao manual; os scripts do kit nunca executam prune automaticamente)"
        }
        if ($facts.UnregisteredDirs.Count -gt 0) {
            Write-Output "Pastas na area com prefixo do lote SEM registro Git:"
            foreach ($d in $facts.UnregisteredDirs) { Write-Output "  - $d" }
        }
        Write-Output ""
    }
    exit 0
}
catch {
    Write-Error $_.Exception.Message
    exit 1
}
