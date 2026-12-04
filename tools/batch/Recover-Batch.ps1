#requires -Version 5.1
<#
Recover-Batch.ps1 - reconciliacao de lote interrompido (somente leitura).

Relata o estado real (branches, worktrees, sujeira, ancestralidade, overlay,
checkpoint vivo, orfaos) para o orquestrador reconciliar com os registros ANTES
de continuar. Nunca executa prune, nunca altera estado, nunca descarta trabalho.
git worktree prune permanece decisao manual e especifica.

Runbook: docs/workflow/GIT_WORKTREES.md. Exemplos:
  powershell -NoProfile -ExecutionPolicy Bypass -File tools/batch/Recover-Batch.ps1 -BatchId batch-2026-12-05-auth
  powershell -NoProfile -ExecutionPolicy Bypass -File tools/batch/Recover-Batch.ps1 -BatchId batch-2026-12-05-auth -AsMarkdown
#>
[CmdletBinding()]
param(
    [AllowEmptyString()][string]$BatchId,
    [switch]$All,
    [switch]$AsMarkdown,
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

    $ids = @()
    if ($All) {
        $res = Invoke-KitGit -RepoDir $mainRoot -GitArgs @('for-each-ref', '--format=%(refname:short)', 'refs/heads/int/')
        $ids = @($res.Text -split "`r?`n" | Where-Object { $_ -ne '' } | ForEach-Object { $_.Substring('int/'.Length) })
        if ($ids.Count -eq 0) { Write-Output "Nenhum lote (branch int/*) no repositorio: $mainRoot"; exit 0 }
    }
    else { $ids = @($BatchId) }

    foreach ($id in $ids) {
        $facts = Get-KitBatchFacts -MainRoot $mainRoot -BatchId $id -Area $area

        if ($AsMarkdown) {
            Write-Output "### Estado real do lote $id (gerado por Recover-Batch em $(Get-Date -Format 'yyyy-MM-dd HH:mm'))"
            Write-Output ""
            Write-Output "- Branch de integracao: int/$id $(if ($facts.IntExists) { "(HEAD $($facts.IntCommit.Substring(0,10)))" } else { "INEXISTENTE" })"
            Write-Output "- Commit base comum: $($facts.BaseCommit)"
            Write-Output "- Worktree de integracao: $(if ($facts.IntWorktreeOk) { $facts.IntWorktree } elseif ($facts.IntWorktree) { "$($facts.IntWorktree) (ORFAO)" } else { "nao registrado" })"
            Write-Output "- Overlay de modelos no worktree de integracao: $($facts.IntOverlay)"
            Write-Output "- Checkpoint vivo: $($facts.CheckpointVivo)"
            foreach ($t in $facts.Tasks) {
                $line = "- Tarefa $($t.Slug): "
                if ($t.Integrated) { $line += 'integrada' } else { $line += 'NAO integrada' }
                $line += " | commit $($t.Commit.Substring(0,10))"
                if ($t.WorktreeOk) { $line += " | worktree ok (sujeira: $($t.DirtyCount)) | overlay: $($t.Overlay)" }
                elseif ($t.Worktree) { $line += " | worktree ORFAO" }
                else { $line += " | sem worktree registrado" }
                Write-Output $line
            }
            if ($facts.Orphans.Count -gt 0) {
                Write-Output "- Registros orfaos (pasta inexistente; prune e decisao manual):"
                foreach ($o in $facts.Orphans) { Write-Output "  - $($o.Branch) -> $($o.Path)" }
            }
            if ($facts.UnregisteredDirs.Count -gt 0) {
                Write-Output "- Pastas sem registro Git na area do lote:"
                foreach ($d in $facts.UnregisteredDirs) { Write-Output "  - $d" }
            }
            Write-Output ""
            continue
        }

        Write-Output "=== Reconciliacao do lote: $id ==="
        if (-not $facts.IntExists) {
            Write-Output "Branch int/$id INEXISTENTE: nada a reconciliar (lote nunca inicializado ou finalizado)."
            continue
        }
        Write-Output "Commit base comum (merge-base com main): $($facts.BaseCommit)"
        Write-Output "Worktree de integracao: $(if ($facts.IntWorktreeOk) { "$($facts.IntWorktree) (sujeira: $($facts.IntDirtyCount); overlay: $($facts.IntOverlay))" } elseif ($facts.IntWorktree) { "$($facts.IntWorktree) -> PASTA INEXISTENTE (orfao)" } else { "NAO registrado" })"
        Write-Output "Checkpoint vivo: $($facts.CheckpointVivo)"
        if ($facts.IntWorktreeOk -and $facts.IntDirtyCount -gt 0) {
            Write-Output "  -> O worktree de integracao tem alteracoes nao commitadas. Commite-as (Save-TaskCommit.ps1 -Task int -Files docs/workflow/CHECKPOINT.md) ou resolva manualmente antes de novos merges."
        }
        foreach ($t in $facts.Tasks) {
            $state = if ($t.Integrated) { 'integrada' } else { 'NAO integrada' }
            Write-Output "Tarefa $($t.Slug): $state | commit $($t.Commit.Substring(0, 10)) | $(if ($t.WorktreeOk) { "worktree ok (sujeira: $($t.DirtyCount); overlay: $($t.Overlay))" } elseif ($t.Worktree) { "worktree ORFAO" } else { "sem worktree registrado" })"
        }
        if ($facts.Orphans.Count -gt 0) {
            Write-Output "ORFAOS (registro Git existe, pasta nao):"
            foreach ($o in $facts.Orphans) { Write-Output "  - $($o.Branch) -> $($o.Path)" }
            Write-Output "  Recuperacao manual sugerida: 'git worktree prune' (decisao explicita; nunca automatico) e, se necessario, 'git worktree add <caminho> <branch>' para reanexar. Nenhum trabalho commitado e perdido com prune."
        }
        if ($facts.UnregisteredDirs.Count -gt 0) {
            Write-Output "PASTAS SEM REGISTRO Git na area do lote (preservadas; investigate antes de qualquer acao):"
            foreach ($d in $facts.UnregisteredDirs) { Write-Output "  - $d" }
        }
        Write-Output "Reconcilie o checkpoint com estes fatos ANTES de executar novas alteracoes. Nenhum estado foi modificado por este comando."
        Write-Output ""
    }
    exit 0
}
catch {
    Write-Error $_.Exception.Message
    exit 1
}
