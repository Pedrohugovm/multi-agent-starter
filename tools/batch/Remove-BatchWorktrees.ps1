#requires -Version 5.1
<#
Remove-BatchWorktrees.ps1 - limpeza SEGURA de worktrees de tarefas do lote.

Sem -ConfirmValidated executa apenas PREVIA (padrao). Com -ConfirmValidated,
remove cada worktree de tarefa SOMENTE apos comprovar:
  1) worktree limpo (git status --porcelain vazio, incluindo nao rastreados);
  2) branch da tarefa efetivamente integrada: ancestralidade EXPLICITA da
     branch na int/<BatchId> correta (git merge-base --is-ancestor), nao apenas
     HEAD atual ou o comportamento padrao de git branch -d;
  3) worktree registrado e pertencente ao lote informado.
Falhas de criterio NAO sao contornadas por parametro: worktree sujo, branch nao
integrada, orfao ou fora do lote permanecem preservados ate decisao apropriada.
O worktree/branch de INTEGRACAO nunca e removido por este script (destino final
do lote e decisao humana). A ausencia de sessao ativa usando o worktree deve ser
confirmada pelo orquestrador antes de -ConfirmValidated (o script nao consegue
tecnicamente verificar sessoes do runtime).

WhatIf e suportado. Runbook: docs/workflow/GIT_WORKTREES.md. Exemplos:
  powershell -NoProfile -ExecutionPolicy Bypass -File tools/batch/Remove-BatchWorktrees.ps1 -BatchId batch-2026-12-05-auth
  powershell -NoProfile -ExecutionPolicy Bypass -File tools/batch/Remove-BatchWorktrees.ps1 -BatchId batch-2026-12-05-auth -ConfirmValidated
  powershell -NoProfile -ExecutionPolicy Bypass -File tools/batch/Remove-BatchWorktrees.ps1 -BatchId batch-2026-12-05-auth -Tasks login -ConfirmValidated -WhatIf
#>
[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [Parameter(Mandatory = $true)][string]$BatchId,
    [string[]]$Tasks,
    [AllowEmptyString()][string]$WorktreeArea,
    [switch]$ConfirmValidated
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'BatchKit.lib.ps1')

try {
    Assert-KitBatchId -BatchId $BatchId
    if ($null -ne $Tasks -and $Tasks.Count -gt 0) {
        $Tasks = @(ConvertTo-KitList -Value $Tasks)
        Assert-KitTaskSlugs -Tasks $Tasks
    }

    $mainRoot = Resolve-KitMainRoot -ScriptDir $PSScriptRoot
    $area = Resolve-KitWorktreeArea -MainRoot $mainRoot -WorktreeArea $WorktreeArea
    $intBranch = "int/$BatchId"

    if (-not (Test-KitBranchExists -MainRoot $mainRoot -Branch $intBranch)) {
        throw "Lote '$BatchId' inexistente (branch '$intBranch' nao encontrada)."
    }

    $inventory = Get-KitWorktreeInventory -MainRoot $mainRoot
    $intEntry = $inventory | Where-Object { $_.Branch -eq "refs/heads/$intBranch" } | Select-Object -First 1
    if ($null -ne $intEntry -and $intEntry.Path) {
        Write-Output "Worktree de integracao (PRESERVADO - nao removido por este script): $($intEntry.Path)"
    }

    # Alvos: worktrees registrados com branch task/<BatchId>/<slug>.
    $candidates = @()
    foreach ($e in $inventory) {
        if ($e.Branch -like "refs/heads/task/$BatchId/*") {
            $slug = $e.Branch.Substring("refs/heads/task/$BatchId/".Length)
            if ($null -ne $Tasks -and $Tasks.Count -gt 0 -and ($Tasks -notcontains $slug)) { continue }
            $candidates += $e
        }
    }
    if ($candidates.Count -eq 0) {
        throw "Nenhum worktree de tarefa registrado para o lote '$BatchId'$(if ($Tasks) { " com -Tasks $($Tasks -join ', ')" }). Nada foi alterado."
    }

    $refused = 0
    $removed = 0
    $previewed = 0
    foreach ($e in $candidates) {
        $slug = $e.Branch.Substring("refs/heads/task/$BatchId/".Length)
        $rel = "task/$BatchId/$slug"
        $path = [System.IO.Path]::GetFullPath(($e.Path -replace '/', '\'))

        if (-not (Test-Path -LiteralPath $path)) {
            Write-Output "RECUSADO (orfao): $rel -> pasta inexistente '$path'. Registro preservado; reconcile com Recover-Batch.ps1."
            $refused++
            continue
        }

        $dirty = Get-KitStatusPorcelain -RepoDir $path
        if ($dirty.Count -gt 0) {
            Write-Output "RECUSADO (sujo): $rel -> $($dirty.Count) alteracao(oes) nao commitadas em '$path' (inclui nao rastreados). NENHUM parametro contorna isto; trabalho permanece preservado."
            foreach ($d in $dirty) { Write-Output "    $d" }
            $refused++
            continue
        }

        if (-not (Test-KitAncestor -MainRoot $mainRoot -Branch $rel -Ancestor $intBranch)) {
            Write-Output "RECUSADO (nao integrada): $rel -> commits nao preservados em '$intBranch'. Branch e worktree permanecem preservados ate decisao apropriada."
            $refused++
            continue
        }

        if (-not $ConfirmValidated) {
            Write-Output "PREVIA: removeria worktree '$path' e branch '$rel' (criterios: limpo, integrada em $intBranch). Use -ConfirmValidated para executar."
            $previewed++
            continue
        }

        if ($PSCmdlet.ShouldProcess($path, "remover worktree e branch $rel")) {
            Invoke-KitGit -RepoDir $mainRoot -GitArgs (@('worktree', 'remove', $path))
            # -D e intencional: a ancestralidade contra int/<BatchId> ja foi comprovada
            # acima com merge-base --is-ancestor. O -d padrao recusaria porque dependeria
            # do HEAD (main), nao da branch de integracao - nao confiar no comportamento
            # padrao de git branch -d e justamente o criterio exigido para limpeza.
            Invoke-KitGit -RepoDir $mainRoot -GitArgs (@('branch', '-D', $rel))
            Write-Output "REMOVIDO: worktree '$path' e branch '$rel' (integrada em '$intBranch' - commits preservados na integracao)."
            $removed++
        }
    }

    Write-Output "Resumo do lote '$BatchId': removidos=$removed recusados=$refused previa=$previewed"
    if ($refused -gt 0) { exit 2 }
    exit 0
}
catch {
    Write-Error $_.Exception.Message
    exit 1
}
