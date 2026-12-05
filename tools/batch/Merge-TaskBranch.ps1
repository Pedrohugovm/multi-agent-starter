#requires -Version 5.1
<#
Merge-TaskBranch.ps1 - integracao VALIDADA de uma tarefa na branch int do lote.

Valida antes de agir: lote, tarefa, worktree de integracao registrado, branch
atual do worktree de integracao (o destino e SEMPRE int/<BatchId>; nunca main),
worktree de integracao limpo (checkpoint vivo deve estar commitado) e worktree
da tarefa sem alteracoes nao commitadas (escape explicito -IgnoreDirtyTaskWorktree).
Recusa branches de tarefa que alterem barreiras de seguranca do template
(ADR-002) - nao existe escape em lote para infraestrutura.
Verifica tambem alteracoes INESPERADAS na arvore principal desde o inicio do
lote (baseline registrado pelo Initialize-Batch; achado do drill 2: escrita
cruzada na arvore principal foi permitida sem pedido nativo). Itens
pre-existentes do usuario nao contam; lotes sem baseline (anteriores a revisao)
seguem com nota informativa. Excecoes exigem procedimento administrativo separado, fora de lote, com aprovacao humana por operacao.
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

    # Barreiras de seguranca (ADR-002): recusa ANTES de mesclar quando a branch
    # da tarefa altera arquivos de barreira (independente de como o commit foi
    # criado - o kit recusa, mas git direto aprovado permanece vetorial).
    # Nao existe escape em lote: mudanca de barreira e infraestrutura e segue
    # procedimento administrativo separado (fora de lote, commits diretos com
    # aprovacao nativa por operacao, ADR quando duravel, merge humano).
    $mbRes = Invoke-KitGit -RepoDir $intPath -GitArgs @('merge-base', $intBranch, $taskBranch)
    $baseForDiff = $mbRes.Text.Trim()
    $diffRes = Invoke-KitGit -RepoDir $intPath -GitArgs @('diff', '--name-only', $baseForDiff, $taskBranch)
    $taskPaths = @($diffRes.Text -split "`r?`n" | Where-Object { $_ -ne '' })
    $barrierInTask = @($taskPaths | Where-Object { Test-KitBarrierPath -RelPath $_ })
    if ($barrierInTask.Count -gt 0) {
        Write-Output "Branch da tarefa '$taskBranch' altera arquivo(s) de barreira de seguranca: $($barrierInTask -join ', ')."
        Write-Output "Integracao RECUSADA - nada foi mesclado (int/$BatchId inalterada). Mudanca de barreira e infraestrutura: procedimento administrativo separado, fora de lote, com aprovacao humana por operacao e decisao registrada (ADR-002)."
        exit 1
    }

    # Deteccao de alteracoes cruzadas na ARVORE PRINCIPAL (drill 2): compara o
    # estado corrente com o baseline registrado no inicio do lote. Itens
    # pre-existentes do usuario (no baseline) nao contam como alteracao
    # indevida. Lotes iniciados antes desta revisao (sem baseline) seguem com
    # nota informativa. Controle de processo: detecta e recusa cedo, sem
    # descartar nada; NAO e isolamento tecnico de escrita.
    $drift = Get-KitMainTreeDrift -MainRoot $mainRoot -Area $area -BatchId $BatchId
    if (-not $drift.BaselinePresent) {
        Write-Output "Nota: baseline da arvore principal ausente (lote iniciado antes da revisao do drill 2); comparacao de alteracoes cruzadas indisponivel."
    }
    elseif ($drift.NewEntries.Count -gt 0) {
        Write-Output "Alteracoes INESPERADAS na arvore principal desde o inicio do lote (baseline: $($drift.PreExistingCount) pre-existente(s) do usuario):"
        foreach ($e in $drift.NewEntries) { Write-Output "  $e" }
        Write-Output "Integracao RECUSADA - nada foi mesclado (int/$BatchId inalterada) e nada foi descartado. Possivel edicao cruzada por agente (comprovada no drill 2: sem fronteira tecnica de escrita entre worktrees/arvore principal do mesmo projeto) ou trabalho nao registrado. Preserve tudo, registre o bloqueio (checkpoint/OBSTACLES) e encaminhe ao humano. Excecoes exigem procedimento administrativo separado, fora de lote, com aprovacao humana por operacao e decisao registrada."
        exit 1
    }

    # Integracao (destino validado = int/<BatchId>).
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
    Write-Output "Integrado: $taskBranch -> $intBranch (merge $sha)"
    exit 0
}
catch {
    Write-Error $_.Exception.Message
    exit 1
}
