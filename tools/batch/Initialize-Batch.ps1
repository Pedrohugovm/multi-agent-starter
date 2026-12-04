#requires -Version 5.1
<#
Initialize-Batch.ps1 - inicializa um lote multiagente.

Cria a branch de integracao int/<BatchId> e, para cada tarefa, a branch
task/<BatchId>/<slug>, todas a partir do MESMO commit base (por padrao o HEAD
da main), alem dos worktrees na area externa. Replica e valida o overlay de
modelos em cada worktree (interrompe o lote se houver persona sem modelo ou
provedor nao autorizado). Nao toca na arvore principal; alteracoes nao
commitadas do usuario sao preservadas por nao-toque.

Runbook: docs/workflow/GIT_WORKTREES.md. Exemplos:
  powershell -NoProfile -ExecutionPolicy Bypass -File tools/batch/Initialize-Batch.ps1 -BatchId batch-2026-12-05-auth -Tasks login,perfil
  powershell -NoProfile -ExecutionPolicy Bypass -File tools/batch/Initialize-Batch.ps1 -BatchId batch-2026-12-05-auth -Tasks login -BaseRef main -WorktreeArea D:\area
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][string]$BatchId,
    [Parameter(Mandatory = $true)][string[]]$Tasks,
    [string]$BaseRef = 'main',
    [AllowEmptyString()][string]$WorktreeArea,
    [string[]]$AllowedProviders = @('opencode-go')
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'BatchKit.lib.ps1')

try {
    Assert-KitBatchId -BatchId $BatchId
    $Tasks = @(ConvertTo-KitList -Value $Tasks)
    $AllowedProviders = @(ConvertTo-KitList -Value $AllowedProviders)
    if ($AllowedProviders.Count -eq 0) { $AllowedProviders = @('opencode-go') }
    Assert-KitTaskSlugs -Tasks $Tasks

    # Descoberta segura da raiz e identidade do repositorio (checkout principal).
    $mainRoot = Resolve-KitMainRoot -ScriptDir $PSScriptRoot
    $area = Resolve-KitWorktreeArea -MainRoot $mainRoot -WorktreeArea $WorktreeArea

    $intBranch = "int/$BatchId"
    $baseResult = Invoke-KitGit -RepoDir $mainRoot -GitArgs @('rev-parse', '--verify', "$BaseRef^{commit}")
    $baseCommit = $baseResult.Text.Trim()

    $paths = Get-KitBatchPaths -Area $area -BatchId $BatchId -Tasks $Tasks

    # --- Colisoes: recusa antes de criar qualquer coisa ---
    $intExists = Test-KitBranchExists -MainRoot $mainRoot -Branch $intBranch
    $intPathExists = Test-Path -LiteralPath $paths.Integration
    $taskBranchStates = @{}
    $taskPathStates = @{}
    foreach ($t in $Tasks) {
        $taskBranchStates[$t] = Test-KitBranchExists -MainRoot $mainRoot -Branch "task/$BatchId/$t"
        $taskPathStates[$t] = Test-Path -LiteralPath $paths.Tasks[$t]
    }

    $totalExists = 0
    if ($intExists) { $totalExists++ }
    if ($intPathExists) { $totalExists++ }
    foreach ($t in $Tasks) {
        if ($taskBranchStates[$t]) { $totalExists++ }
        if ($taskPathStates[$t]) { $totalExists++ }
    }
    $expectedCount = 2 + (2 * $Tasks.Count)

    if ($totalExists -gt 0) {
        if ($totalExists -eq $expectedCount) {
            # Idempotencia: lote completo com o mesmo conjunto de tarefas.
            Write-Output "Lote '$BatchId' ja inicializado (branch $intBranch e $($Tasks.Count) tarefa(s) presentes); nenhuma alteracao feita."
            Write-Output "Checkout principal: $mainRoot"
            Write-Output "Use Get-BatchStatus.ps1 -BatchId '$BatchId' para o estado corrente."
            exit 0
        }
        $detail = @()
        if ($intExists) { $detail += "branch $intBranch" }
        if ($intPathExists) { $detail += "worktree $($paths.Integration)" }
        foreach ($t in $Tasks) {
            if ($taskBranchStates[$t]) { $detail += "branch task/$BatchId/$t" }
            if ($taskPathStates[$t]) { $detail += "worktree $($paths.Tasks[$t])" }
        }
        throw "Estado parcial existente para o lote '$BatchId': $($detail -join '; '). Nada foi alterado. Reconcilie com Get-BatchStatus.ps1/Recover-Batch.ps1 e complete ou remova manualmente antes de reinicializar."
    }

    # --- Overlay valido antes de qualquer criacao (falha = lote interrompido) ---
    $overlaySource = Join-Path $mainRoot '.opencode\opencode.jsonc'
    $overlayModels = Test-KitModelsOverlay -Path $overlaySource -AllowedProviders $AllowedProviders
    Write-Output "Overlay de modelos validado: $($overlayModels.Count) persona(s) mapeadas (provedores autorizados: $($AllowedProviders -join ', '))."

    # --- Base comum: int e todas as tasks no mesmo commit ---
    Invoke-KitGit -RepoDir $mainRoot -GitArgs @('branch', $intBranch, $baseCommit)
    Invoke-KitGit -RepoDir $mainRoot -GitArgs (@('worktree', 'add', $paths.Integration, $intBranch))

    $overlayReports = @()
    foreach ($t in $Tasks) {
        $tb = "task/$BatchId/$t"
        Invoke-KitGit -RepoDir $mainRoot -GitArgs @('branch', $tb, $baseCommit)
        Invoke-KitGit -RepoDir $mainRoot -GitArgs (@('worktree', 'add', $paths.Tasks[$t], $tb))
        $status = Sync-KitOverlayToWorktree -MainRoot $mainRoot -WorktreeDir $paths.Tasks[$t] -AllowedProviders $AllowedProviders
        $overlayReports += "tarefa $t : $status"
    }
    $statusInt = Sync-KitOverlayToWorktree -MainRoot $mainRoot -WorktreeDir $paths.Integration -AllowedProviders $AllowedProviders

    # --- Resumo ---
    Write-Output "Lote inicializado: $BatchId"
    Write-Output "Checkout principal: $mainRoot"
    Write-Output "Commit base comum: $baseCommit (ref: $BaseRef)"
    Write-Output "Branch de integracao: $intBranch"
    Write-Output "Worktree de integracao: $($paths.Integration) [$statusInt]"
    foreach ($t in $Tasks) {
        Write-Output "Tarefa $t : branch task/$BatchId/$t -> $($paths.Tasks[$t]) [$($overlayReports | Where-Object { $_ -like "tarefa $t :*" })]"
    }

    $dirty = Get-KitStatusPorcelain -RepoDir $mainRoot
    if ($dirty.Count -gt 0) {
        Write-Warning "A arvore principal contem $($dirty.Count) alteracao(oes) nao commitadas do usuario. Os scripts do kit nao tocam nela; esse trabalho continua preservado."
    }
    exit 0
}
catch {
    Write-Error $_.Exception.Message
    exit 1
}
