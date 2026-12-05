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
  powershell -NoProfile -ExecutionPolicy Bypass -File tools/batch/Initialize-Batch.ps1 -BatchId batch-2026-12-05-auth -Tasks login,perfil -ConfirmPersonasAvailable
  powershell -NoProfile -ExecutionPolicy Bypass -File tools/batch/Initialize-Batch.ps1 -BatchId batch-2026-12-05-auth -Tasks login -BaseRef main -WorktreeArea D:\area -ConfirmPersonasAvailable

Pre-voo de personas (achado do drill 2): -ConfirmPersonasAvailable e obrigatorio e
atesta que a sessao do orquestrador esta aberta na raiz do projeto e que as
personas exigidas estao registradas no runtime (ver secao propria do runbook).
Substituicao silenciosa de persona por agente generico e PROIBIDA.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][string]$BatchId,
    [Parameter(Mandatory = $true)][string[]]$Tasks,
    [string]$BaseRef = 'main',
    [AllowEmptyString()][string]$WorktreeArea,
    [string[]]$AllowedProviders = @('opencode-go'),
    [switch]$ConfirmPersonasAvailable
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'BatchKit.lib.ps1')

try {
    Assert-KitBatchId -BatchId $BatchId
    $Tasks = @(ConvertTo-KitList -Value $Tasks)
    $AllowedProviders = @(ConvertTo-KitList -Value $AllowedProviders)
    if ($AllowedProviders.Count -eq 0) { $AllowedProviders = @('opencode-go') }
    Assert-KitTaskSlugs -Tasks $Tasks

    # --- Pre-voo de personas (drill 2): recusa sem atestado explicito ---
    # A descoberta de configuracao do OpenCode caminha da raiz do sistema de
    # arquivos ATE o diretorio do Location e nao varre subpastas: sessao aberta
    # fora da raiz do projeto roda com agentes genericos (permissoes default
    # permissivas, sem personas e sem a matriz) e responde "Unknown agent" ao
    # despacho de persona. A substituicao por agente generico com instrucoes no
    # prompt contorna as fronteiras de permissao do perfil e e PROIBIDA.
    if (-not $ConfirmPersonasAvailable) {
        throw "Pre-voo de personas pendente: confirme ANTES que a sessao do orquestrador esta aberta na raiz do projeto e que as personas exigidas estao registradas no runtime (ver 'Pre-voo de personas' em docs/workflow/GIT_WORKTREES.md: opencode api get /api/session/`$env:OPENCODE_SESSION_ID deve responder com a persona orquestradora, nao build/general; e /api/agent?location[directory]=<raiz> deve listar as personas). Nao inicie nem retome um lote sem essa verificacao; substituicao silenciosa de persona por agente generico e PROIBIDA (o perfil carrega as fronteiras de permissao); se a persona estiver indisponivel, preserve o progresso e registre o bloqueio de configuracao (OBSTACLES/checkpoint). Ateste com -ConfirmPersonasAvailable."
    }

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

    # --- Baseline da arvore principal (deteccao de alteracoes cruzadas) ---
    # Registra o estado corrente da arvore principal - inclusive sujeira
    # pre-existente do usuario - para comparacao futura (Merge-TaskBranch/
    # Get-BatchStatus/Recover-Batch). Itens pre-existentes NAO contam como
    # alteracao indevida; o kit nunca descarta nada.
    $baseline = Save-KitMainBaseline -Area $area -BatchId $BatchId -MainRoot $mainRoot
    Write-Output "Baseline da arvore principal registrado: $($baseline.Count) alteracao(oes) pre-existente(s) do usuario em $($baseline.Path)."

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
