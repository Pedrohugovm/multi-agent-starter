#requires -Version 5.1
<#
Merge-TaskBranch.ps1 - integracao VALIDADA de uma tarefa na branch int do lote.

Valida antes de agir: lote, tarefa, worktree de integracao registrado, branch
atual do worktree de integracao (o destino e SEMPRE int/<BatchId>; nunca main),
worktree de integracao limpo (checkpoint vivo deve estar commitado) e worktree
da tarefa sem alteracoes nao commitadas (escape explicito -IgnoreDirtyTaskWorktree).
Idempotente: relata "ja integrada" quando a branch ja e ancestral.
Em conflito: falha sem descartar nada, reportando o estado; resolucao e manual.

Runbook: docs/workflow/GIT_WORKTREES.md. Exemplo:
  powershell -NoProfile -ExecutionPolicy Bypass -File tools/batch/Merge-TaskBranch.ps1 -BatchId batch-2026-12-05-auth -Task login
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][string]$BatchId,
    [Parameter(Mandatory = $true)][string]$Task,
    [AllowEmptyString()][string]$WorktreeArea,
    [switch]$IgnoreDirtyTaskWorktree
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'BatchKit.lib.ps1')

try {
    Assert-KitBatchId -BatchId $BatchId
    if (-not (Test-KitTaskSlug -Value $Task)) { throw "Slug de tarefa invalido: '$Task'." }

    $intBranch = "int/$BatchId"
    $taskBranch = "task/$BatchId/$Task"
    if ($intBranch -eq 'main' -or $taskBranch -eq 'main') {
        throw "Destino de integracao nunca pode ser 'main' (validacao estrutural)."
    }

    $mainRoot = Resolve-KitMainRoot -ScriptDir $PSScriptRoot
    $area = Resolve-KitWorktreeArea -MainRoot $mainRoot -WorktreeArea $WorktreeArea

    if (-not (Test-KitBranchExists -MainRoot $mainRoot -Branch $intBranch)) {
        throw "Branch de integracao inexistente: '$intBranch'. Inicialize o lote antes de integrar."
    }
    if (-not (Test-KitBranchExists -MainRoot $mainRoot -Branch $taskBranch)) {
        throw "Branch de tarefa inexistente: '$taskBranch' (tarefa fora do lote '$BatchId'?)."
    }

    $inventory = Get-KitWorktreeInventory -MainRoot $mainRoot
    $intEntry = $inventory | Where-Object { $_.Branch -eq "refs/heads/$intBranch" } | Select-Object -First 1
    if ($null -eq $intEntry) {
        $expectedIntPath = Join-Path $area "$BatchId-int"
        throw "Worktree de integracao nao registrado para '$intBranch' (esperado: '$expectedIntPath')."
    }
    $intPath = [System.IO.Path]::GetFullPath(($intEntry.Path -replace '/', '\'))
    if (-not (Test-Path -LiteralPath $intPath)) {
        throw "Pasta do worktree de integracao inexistente: '$intPath' (orfao). Recupere antes de integrar."
    }

    $current = Get-KitCurrentBranch -RepoDir $intPath
    if ($current -ne $intBranch) {
        throw "Worktree de integracao esta na branch '$current'; esperada '$intBranch'. Destino recusado; nada foi alterado."
    }

    # Worktree de integracao limpo: checkpoint vivo e outras alteracoes devem estar commitadas.
    $intDirty = Get-KitStatusPorcelain -RepoDir $intPath
    if ($intDirty.Count -gt 0) {
        throw "Worktree de integracao contem $($intDirty.Count) alteracao(oes) nao commitadas:`n$($intDirty -join "`n")`nCommite primeiro (ex.: Save-TaskCommit.ps1 -Task int -Files docs/workflow/CHECKPOINT.md) ou resolva manualmente; nada foi integrado."
    }

    # Trabalho nao commitado na tarefa nao seria integrado: recusar por padrao.
    $taskEntry = $inventory | Where-Object { $_.Branch -eq "refs/heads/$taskBranch" } | Select-Object -First 1
    if ($null -ne $taskEntry) {
        $taskPath = [System.IO.Path]::GetFullPath(($taskEntry.Path -replace '/', '\'))
        if ((Test-Path -LiteralPath $taskPath)) {
            $taskDirty = Get-KitStatusPorcelain -RepoDir $taskPath
            if ($taskDirty.Count -gt 0 -and -not $IgnoreDirtyTaskWorktree) {
                throw "Worktree da tarefa contem $($taskDirty.Count) alteracao(oes) NAO commitadas (elas NAO seriam integradas):`n$($taskDirty -join "`n")`nCommite com Save-TaskCommit.ps1 antes de integrar, ou use -IgnoreDirtyTaskWorktree explicitamente."
            }
        }
    }

    # Idempotencia: ja ancestral?
    if (Test-KitAncestor -MainRoot $mainRoot -Branch $taskBranch -Ancestor $intBranch) {
        Write-Output "Ja integrada: '$taskBranch' e ancestral de '$intBranch' (nada a fazer)."
        exit 0
    }

    # Integracao (destino validado = int/<BatchId>).
    $prevHead = (Invoke-KitGit -RepoDir $intPath -GitArgs @('rev-parse', 'HEAD')).Text.Trim()
    $mergeMessage = "merge: $taskBranch -> $intBranch"
    $mergeRes = Invoke-KitGit -RepoDir $intPath -GitArgs (@('merge', '--no-ff', '-m', $mergeMessage, $taskBranch)) -AllowFailure
    if ($mergeRes.Code -ne 0) {
        $status = Get-KitStatusPorcelain -RepoDir $intPath
        $conflicted = @($status | Where-Object { $_ -match '^(UU|AA|DD|AU|UA|DU|UD) ' })
        Write-Output "CONFLITO ou falha de merge (codigo $($mergeRes.Code)). Estado preservado - nada foi descartado."
        if ($conflicted.Count -gt 0) {
            Write-Output "Caminhos conflitantes:"
            foreach ($c in $conflicted) { Write-Output "  $c" }
            Write-Output "Resolva por huno preservando as duas intencoes (protocolo em docs/workflow/GIT_WORKTREES.md), ou aborte com 'git merge --abort' (exige aprovacao individual). Nao use resolucao em massa --ours/--theers."
        }
        else {
            Write-Output $mergeRes.Text.Trim()
        }
        exit 1
    }

    $sha = (Invoke-KitGit -RepoDir $intPath -GitArgs @('rev-parse', 'HEAD')).Text.Trim()

    # Aviso de barreiras (ADR-002): o merge pode trazer alteracoes em arquivos
    # que sustentam as restricoes do template mesmo sem edicao direta no
    # worktree (commit anterior com escape). Nao bloqueia; e achado para
    # orquestrador/QA - em lote comum, tocar barreira e vazamento de escopo.
    $changedRes = Invoke-KitGit -RepoDir $intPath -GitArgs @('diff', '--name-only', $prevHead, 'HEAD')
    $changed = @($changedRes.Text -split "`r?`n" | Where-Object { $_ -ne '' })
    $barrierChanged = @($changed | Where-Object { Test-KitBarrierPath -RelPath $_ })
    if ($barrierChanged.Count -gt 0) {
        Write-Output "AVISO de barreira: o merge tocou arquivo(s) de seguranca do template: $($barrierChanged -join ', '). Em lote comum isto e vazamento de escopo - reporte ao orquestrador (QA deve tratar como achado); mudanca de infraestrutura exige autorizacao explicita e registro de decisao (ADR-002)."
    }

    Write-Output "Integrado: $taskBranch -> $intBranch (merge $sha)"
    exit 0
}
catch {
    Write-Error $_.Exception.Message
    exit 1
}
