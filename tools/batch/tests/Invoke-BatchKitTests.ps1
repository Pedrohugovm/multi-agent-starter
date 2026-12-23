#requires -Version 5.1
<#
Invoke-BatchKitTests.ps1 - testes deterministicos do kit tools/batch.

Sem IA, sem rede, sem OpenCode: cria repositorios Git temporarios (em
%TEMP%\opencode) com copia do kit, executa os scripts como processos filhos e
verifica codigos de saida e efeitos. A area de worktrees de teste contem
espacos no caminho. Ao final remove os temporarios, salvo em falha ou -KeepTemp.

Uso:
  powershell -NoProfile -ExecutionPolicy Bypass -File tools/batch/tests/Invoke-BatchKitTests.ps1
  powershell -NoProfile -ExecutionPolicy Bypass -File tools/batch/tests/Invoke-BatchKitTests.ps1 -KeepTemp
#>
[CmdletBinding()]
param([switch]$KeepTemp)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\BatchKit.lib.ps1')

$script:KitDir = (Get-Item (Join-Path $PSScriptRoot '..')).FullName
$script:TemplateRoot = (Get-Item (Join-Path $script:KitDir '..\..')).FullName
$script:TempBase = Join-Path $env:TEMP ('opencode\batchkit-tests-' + (Get-Date -Format 'yyyyMMdd-HHmmss'))
# Area com espacos no caminho propositais (suporte a caminhos com espaco).
$script:AreaBase = Join-Path $script:TempBase 'Batch Kit Area'

$script:PassCount = 0
$script:FailCount = 0
$script:FailedCases = @()

$script:OverlayJson = @'
{
  // overlay de teste: onze personas, provedor autorizado
  "agents": {
    "orchestrator": { "model": "opencode-go/test-orchestrator" },
    "systems_analyst": { "model": "opencode-go/test-analyst" },
    "tech_lead": { "model": "opencode-go/test-lead" },
    "explorer": { "model": "opencode-go/test-explorer" },
    "developer": { "model": "opencode-go/test-developer" },
    "backend_developer": { "model": "opencode-go/test-backend" },
    "frontend_developer": { "model": "opencode-go/test-frontend" },
    "dba": { "model": "opencode-go/test-dba" },
    "devops": { "model": "opencode-go/test-devops" },
    "qa": { "model": "opencode-go/test-qa" },
    "integrator": { "model": "opencode-go/test-integrator" }
  }
}
'@

# ----------------------------------------------------------------------------
# Infraestrutura de teste
# ----------------------------------------------------------------------------

function New-TestRepo {
    param([string]$Name, [string]$OverlayJson = $script:OverlayJson)
    $repo = Join-Path $script:TempBase $Name
    New-Item -ItemType Directory -Path (Join-Path $repo 'tools\batch') -Force | Out-Null
    Copy-Item -Path (Join-Path $script:KitDir '*.ps1') -Destination (Join-Path $repo 'tools\batch') -Force
    Set-Content -LiteralPath (Join-Path $repo '.gitignore') -Value ".opencode/opencode.jsonc`n*.local.md`n" -Encoding ASCII
    New-Item -ItemType Directory -Path (Join-Path $repo '.opencode') -Force | Out-Null
    Set-Content -LiteralPath (Join-Path $repo '.opencode\opencode.jsonc') -Value $OverlayJson -Encoding UTF8
    New-Item -ItemType Directory -Path (Join-Path $repo 'docs\workflow') -Force | Out-Null
    Set-Content -LiteralPath (Join-Path $repo 'docs\workflow\CHECKPOINT.md') -Value '# checkpoint' -Encoding UTF8
    Set-Content -LiteralPath (Join-Path $repo 'README.md') -Value 'conteudo base do projeto de teste' -Encoding UTF8
    Set-Content -LiteralPath (Join-Path $repo 'compartilhado.txt') -Value 'linha comum 1' -Encoding UTF8
    $g = $null
    foreach ($args2 in @(
            @('init', '-b', 'main'),
            @('config', 'user.name', 'BatchKitTest'),
            @('config', 'user.email', 'batchkit@example.invalid'),
            @('add', '-A'),
            @('commit', '-m', 'base')
        )) {
        $g = Invoke-TestGit -Repo $repo -GitArgs $args2
        if ($g.Code -ne 0) { throw "Setup do repositorio de teste falhou (git $($args2 -join ' ')): $repo" }
    }
    return $repo
}

function Invoke-KitScript {
    param([string]$Repo, [string]$Script, [string[]]$ExtraArgs = @())
    $argList = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', (Join-Path $Repo "tools\batch\$Script")) + $ExtraArgs
    # Guarda EAP: stderr do processo filho via 2>&1 nao deve virar erro terminante.
    $prevEap = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    $out = $null
    try {
        $out = & powershell @argList 2>&1
    }
    finally {
        $ErrorActionPreference = $prevEap
    }
    return @{ Code = $LASTEXITCODE; Text = ($out | Out-String) }
}

function Invoke-TestGit {
    param([string]$Repo, [string[]]$GitArgs)
    # Mesma guarda do kit: stderr nativo nao deve virar erro terminante em PS 5.1.
    $prevEap = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    $out = $null
    try {
        $out = & git -C $Repo @GitArgs 2>&1
    }
    finally {
        $ErrorActionPreference = $prevEap
    }
    return @{ Code = $LASTEXITCODE; Text = ($out | Out-String) }
}

function Assert-True { param([bool]$Cond, [string]$Msg) if (-not $Cond) { throw $Msg } }
function Assert-False { param([bool]$Cond, [string]$Msg) if ($Cond) { throw $Msg } }
function Assert-Equal { param($A, $B, [string]$Msg) if ("$A" -ne "$B") { throw "$Msg (esperado '$B', obtido '$A')" } }
function Assert-Exit { param($Res, [int]$Code, [string]$Msg) if ($Res.Code -ne $Code) { throw "$Msg (codigo $($Res.Code), esperado $Code). Saida:`n$($Res.Text)" } }

function It {
    param([string]$Name, [scriptblock]$Body)
    try {
        & $Body
        $script:PassCount++
        Write-Host "PASS  $Name" -ForegroundColor Green
    }
    catch {
        $script:FailCount++
        $script:FailedCases += $Name
        Write-Host "FAIL  $Name :: $($_.Exception.Message)" -ForegroundColor Red
    }
}

New-Item -ItemType Directory -Path $script:AreaBase -Force | Out-Null
Write-Host "=== Testes do kit tools/batch ===" -ForegroundColor Cyan
Write-Host "Temporarios: $script:TempBase"

# ----------------------------------------------------------------------------
# T01 criacao de lote
# ----------------------------------------------------------------------------
It 'T01 Initialize cria int, branches por tarefa, worktrees e replica overlay' {
    $repo = New-TestRepo 't01'
    $area = Join-Path $script:AreaBase 't01'
    $res = Invoke-KitScript $repo 'Initialize-Batch.ps1' @('-BatchId', 'batch-2026-01-01-alpha', '-Tasks', 'login,perfil', '-WorktreeArea', $area, '-ConfirmPersonasAvailable')
    Assert-Exit $res 0 'Initialize falhou'
    foreach ($b in @('int/batch-2026-01-01-alpha', 'task/batch-2026-01-01-alpha/login', 'task/batch-2026-01-01-alpha/perfil')) {
        Assert-True (Test-KitBranchExists -MainRoot $repo -Branch $b) "branch ausente: $b"
    }
    foreach ($w in @('batch-2026-01-01-alpha-int', 'batch-2026-01-01-alpha-login', 'batch-2026-01-01-alpha-perfil')) {
        Assert-True (Test-Path -LiteralPath (Join-Path $area $w)) "worktree ausente: $w"
        Assert-True (Test-Path -LiteralPath (Join-Path $area "$w\.opencode\opencode.jsonc")) "overlay ausente em $w"
    }
}

# ----------------------------------------------------------------------------
# T02 idempotencia
# ----------------------------------------------------------------------------
It 'T02 Initialize e idempotente para lote completo identico' {
    $repo = New-TestRepo 't02'
    $area = Join-Path $script:AreaBase 't02'
    $args = @('-BatchId', 'batch-2026-01-01-idem', '-Tasks', 'login,perfil', '-WorktreeArea', $area, '-ConfirmPersonasAvailable')
    Assert-Exit (Invoke-KitScript $repo 'Initialize-Batch.ps1' $args) 0 'primeira inicializacao falhou'
    $res2 = Invoke-KitScript $repo 'Initialize-Batch.ps1' $args
    Assert-Exit $res2 0 'segunda inicializacao falhou'
    Assert-True ($res2.Text -match 'ja inicializado') 'segunda execucao deveria reconhecer lote existente'
    $wtCount = ((Invoke-TestGit -Repo $repo -GitArgs @('worktree', 'list')).Text -split "`r?`n" | Where-Object { $_ -ne '' }).Count
    Assert-Equal $wtCount 4 'worktrees duplicados apos reexecucao'
}

# ----------------------------------------------------------------------------
# T03 colisoes
# ----------------------------------------------------------------------------
It 'T03 Colisoes de branch/worktree e estado parcial sao recusados sem alterar nada' {
    $repo = New-TestRepo 't03'
    $area = Join-Path $script:AreaBase 't03'
    Assert-Exit (Invoke-KitScript $repo 'Initialize-Batch.ps1' @('-BatchId', 'batch-2026-01-01-col', '-Tasks', 'login', '-WorktreeArea', $area, '-ConfirmPersonasAvailable')) 0 'inicializacao base falhou'
    # mesmo lote com conjunto diferente de tarefas -> estado parcial
    $res = Invoke-KitScript $repo 'Initialize-Batch.ps1' @('-BatchId', 'batch-2026-01-01-col', '-Tasks', 'login,extra', '-WorktreeArea', $area, '-ConfirmPersonasAvailable')
    Assert-True ($res.Code -ne 0) 'reinicializacao com tarefas diferentes deve falhar'
    Assert-True ($res.Text -match 'parcial') 'mensagem de estado parcial esperada'
    # outro repositorio na MESMA area e mesmo BatchId -> colisao de worktree
    $repo2 = New-TestRepo 't03b'
    $res2 = Invoke-KitScript $repo2 'Initialize-Batch.ps1' @('-BatchId', 'batch-2026-01-01-col', '-Tasks', 'login', '-WorktreeArea', $area, '-ConfirmPersonasAvailable')
    Assert-True ($res2.Code -ne 0) 'colisao de worktree entre repositorios na mesma area deve falhar'
}

# ----------------------------------------------------------------------------
# T04 identificadores invalidos
# ----------------------------------------------------------------------------
It 'T04 Identificadores invalidos e caminhos inesperados sao recusados' {
    $repo = New-TestRepo 't04'
    $area = Join-Path $script:AreaBase 't04'
    $bad = @(
        @{ Id = 'Batch-2026-01-01-x' },      # maiuscula
        @{ Id = 'batch-2026-13-01-x' },      # mes invalido
        @{ Id = 'batch-2026-02-30-x' },      # data invalida
        @{ Id = 'batch-2026-01-01-X' },      # slug maiusculo
        @{ Id = 'batch-2026-01-01-a..b' },   # pontos
        @{ Id = 'batch-2026-01-01-a/b' },    # barra
        @{ Id = 'batch-2026-01-01-a\b' },    # barra invertida
        @{ Id = 'batch-2026-01-01-' + ('a' * 50) },  # longo demais
        @{ Id = 'batch-01-01-x' },           # formato errado
        @{ Id = 'lote-2026-01-01-x' }        # prefixo errado
    )
    foreach ($case in $bad) {
        $res = Invoke-KitScript $repo 'Initialize-Batch.ps1' @('-BatchId', $case.Id, '-Tasks', 'login', '-WorktreeArea', $area)
        Assert-True ($res.Code -ne 0) "identificador invalido aceito: '$($case.Id)'"
    }
    foreach ($badTask in @('int', 'a/b', 'A b', 'Slug', ('a' * 40))) {
        $res = Invoke-KitScript $repo 'Initialize-Batch.ps1' @('-BatchId', 'batch-2026-01-01-ok', '-Tasks', $badTask, '-WorktreeArea', $area)
        Assert-True ($res.Code -ne 0) "slug invalido aceito: '$badTask'"
    }
}

# ----------------------------------------------------------------------------
# T05 base comum
# ----------------------------------------------------------------------------
It 'T05 int e todas as tarefas partem do MESMO commit base' {
    $repo = New-TestRepo 't05'
    $area = Join-Path $script:AreaBase 't05'
    Assert-Exit (Invoke-KitScript $repo 'Initialize-Batch.ps1' @('-BatchId', 'batch-2026-01-01-base', '-Tasks', 'a,b,c', '-WorktreeArea', $area, '-ConfirmPersonasAvailable')) 0 'inicializacao falhou'
    $base = (Invoke-TestGit -Repo $repo -GitArgs @('rev-parse', 'main')).Text.Trim()
    foreach ($b in @('int/batch-2026-01-01-base', 'task/batch-2026-01-01-base/a', 'task/batch-2026-01-01-base/b', 'task/batch-2026-01-01-base/c')) {
        $sha = (Invoke-TestGit -Repo $repo -GitArgs @('rev-parse', $b)).Text.Trim()
        Assert-Equal $sha $base "branch '$b' nao aponta para a base comum"
    }
}

# ----------------------------------------------------------------------------
# T06 overlay: replicacao, ignorancia no Git e recusas
# ----------------------------------------------------------------------------
It 'T06 Overlay replicado e continuamente ignorado pelo Git nos worktrees' {
    $repo = New-TestRepo 't06'
    $area = Join-Path $script:AreaBase 't06'
    Assert-Exit (Invoke-KitScript $repo 'Initialize-Batch.ps1' @('-BatchId', 'batch-2026-01-01-ov', '-Tasks', 'login', '-WorktreeArea', $area, '-ConfirmPersonasAvailable')) 0 'inicializacao falhou'
    $src = Join-Path $repo '.opencode\opencode.jsonc'
    $dst = Join-Path $area 'batch-2026-01-01-ov-login\.opencode\opencode.jsonc'
    Assert-True (Test-Path -LiteralPath $dst) 'overlay nao replicado no worktree'
    Assert-Equal ((Get-FileHash -LiteralPath $src).Hash) ((Get-FileHash -LiteralPath $dst).Hash) 'conteudo do overlay difere'
    $ci = Invoke-TestGit -Repo (Join-Path $area 'batch-2026-01-01-ov-login') -GitArgs @('check-ignore', '--quiet', '--', '.opencode/opencode.jsonc')
    Assert-Equal $ci.Code 0 'overlay deveria continuar ignorado dentro do worktree'
    # reexecucao de sincronizacao -> sem alteracao
    $res = Invoke-KitScript $repo 'Sync-ModelsOverlay.ps1' @('-BatchId', 'batch-2026-01-01-ov', '-WorktreeArea', $area)
    Assert-Exit $res 0 'Sync falhou'
    Assert-True ($res.Text -match 'sem alteracao') 'reexecucao deveria relatar sincronizado'
}

It 'T06b Overlay invalido interrompe o lote (persona ausente, Zen, OpenRouter pago, sintaxe)' {
    $area = Join-Path $script:AreaBase 't06b'
    $noPersona = $script:OverlayJson -replace '"qa": \{ "model": "opencode-go/test-qa" \},\r?\n', ''
    $repo1 = New-TestRepo 't06b1' $noPersona
    $res1 = Invoke-KitScript $repo1 'Initialize-Batch.ps1' @('-BatchId', 'batch-2026-01-01-p1', '-Tasks', 'login', '-WorktreeArea', $area, '-ConfirmPersonasAvailable')
    Assert-True ($res1.Code -ne 0) 'overlay sem persona qa deveria interromper'
    Assert-True ($res1.Text -match 'qa') 'mensagem deveria citar a persona ausente'
    Assert-True (-not (Test-KitBranchExists -MainRoot $repo1 -Branch 'int/batch-2026-01-01-p1')) 'nenhum branch deveria existir apos a interrupcao'

    $zen = $script:OverlayJson -replace 'opencode-go/test-orchestrator', 'opencode/zen-model'
    $repo2 = New-TestRepo 't06b2' $zen
    $res2 = Invoke-KitScript $repo2 'Initialize-Batch.ps1' @('-BatchId', 'batch-2026-01-01-p2', '-Tasks', 'login', '-WorktreeArea', $area, '-ConfirmPersonasAvailable')
    Assert-True ($res2.Code -ne 0) 'provedor Zen deveria ser negado'

    $orPaid = $script:OverlayJson -replace 'opencode-go/test-orchestrator', 'openrouter/algo-pago'
    $repo3 = New-TestRepo 't06b3' $orPaid
    $res3 = Invoke-KitScript $repo3 'Initialize-Batch.ps1' @('-BatchId', 'batch-2026-01-01-p3', '-Tasks', 'login', '-WorktreeArea', $area, '-ConfirmPersonasAvailable')
    Assert-True ($res3.Code -ne 0) 'OpenRouter nao-free deveria ser negado'
    # com autorizacao explicita de openrouter e modelo free -> aceito
    $orFree = $script:OverlayJson -replace 'opencode-go/test-orchestrator', 'openrouter/openrouter/free'
    $repo4 = New-TestRepo 't06b4' $orFree
    $res4 = Invoke-KitScript $repo4 'Initialize-Batch.ps1' @('-BatchId', 'batch-2026-01-01-p4', '-Tasks', 'login', '-WorktreeArea', $area, '-AllowedProviders', 'opencode-go,openrouter', '-ConfirmPersonasAvailable')
    Assert-Exit $res4 0 'OpenRouter free com autorizacao explicita deveria ser aceito'

    $repo5 = New-TestRepo 't06b5' '{ "agents": { invalido }'
    $res5 = Invoke-KitScript $repo5 'Initialize-Batch.ps1' @('-BatchId', 'batch-2026-01-01-p5', '-Tasks', 'login', '-WorktreeArea', $area, '-ConfirmPersonasAvailable')
    Assert-True ($res5.Code -ne 0) 'overlay com sintaxe invalida deveria interromper'
}

# ----------------------------------------------------------------------------
# T07 protecao da arvore principal e trabalho do usuario
# ----------------------------------------------------------------------------
It 'T07 Arvore principal intocada; alteracoes nao commitadas do usuario preservadas' {
    $repo = New-TestRepo 't07'
    $area = Join-Path $script:AreaBase 't07'
    Set-Content -LiteralPath (Join-Path $repo 'README.md') -Value 'conteudo base do projeto de teste + edicao nao commitada do usuario' -Encoding UTF8
    Set-Content -LiteralPath (Join-Path $repo 'usuario-nao-commitado.txt') -Value 'trabalho do usuario' -Encoding UTF8
    $headBefore = (& git -C $repo rev-parse main).Trim()
    $readmeHash = (Get-FileHash -LiteralPath (Join-Path $repo 'README.md')).Hash

    Assert-Exit (Invoke-KitScript $repo 'Initialize-Batch.ps1' @('-BatchId', 'batch-2026-01-01-prot', '-Tasks', 'login', '-WorktreeArea', $area, '-ConfirmPersonasAvailable')) 0 'inicializacao falhou'
    $wt = Join-Path $area 'batch-2026-01-01-prot-login'
    Set-Content -LiteralPath (Join-Path $wt 'feat.txt') -Value 'implementado' -Encoding UTF8
    Assert-Exit (Invoke-KitScript $repo 'Save-TaskCommit.ps1' @('-BatchId', 'batch-2026-01-01-prot', '-Task', 'login', '-Files', 'feat.txt', '-Message', 'feat: implementado', '-Scope', '.', '-WorktreeArea', $area)) 0 'commit falhou'
    Assert-Exit (Invoke-KitScript $repo 'Merge-TaskBranch.ps1' @('-BatchId', 'batch-2026-01-01-prot', '-Task', 'login', '-WorktreeArea', $area)) 0 'integracao falhou'

    Assert-Equal ((Invoke-TestGit -Repo $repo -GitArgs @('rev-parse', 'main')).Text.Trim()) $headBefore 'HEAD da main nao deveria mudar'
    Assert-Equal ((Get-FileHash -LiteralPath (Join-Path $repo 'README.md')).Hash) $readmeHash 'edicao do usuario foi alterada'
    Assert-True (Test-Path -LiteralPath (Join-Path $repo 'usuario-nao-commitado.txt')) 'arquivo do usuario desapareceu'
    $porcelain = (Get-KitStatusPorcelain -RepoDir $repo) -join '|'
    Assert-True ($porcelain -match 'README\.md') 'edicao do usuario deveria seguir nao commitada'
    Assert-True ($porcelain -match '\?\? usuario-nao-commitado\.txt') 'arquivo novo do usuario deveria seguir nao rastreado'
}

# ----------------------------------------------------------------------------
# T08 commits exatos e escopo
# ----------------------------------------------------------------------------
It 'T08 Save-TaskCommit prepara exatamente os arquivos listados e recusa violacoes' {
    $repo = New-TestRepo 't08'
    $area = Join-Path $script:AreaBase 't08'
    Assert-Exit (Invoke-KitScript $repo 'Initialize-Batch.ps1' @('-BatchId', 'batch-2026-01-01-commit', '-Tasks', 'login', '-WorktreeArea', $area, '-ConfirmPersonasAvailable')) 0 'inicializacao falhou'
    $wt = Join-Path $area 'batch-2026-01-01-commit-login'
    Set-Content -LiteralPath (Join-Path $wt 'novo.txt') -Value 'a' -Encoding UTF8
    Set-Content -LiteralPath (Join-Path $wt 'outro.txt') -Value 'b' -Encoding UTF8
    Set-Content -LiteralPath (Join-Path $wt 'nao-listado.txt') -Value 'c' -Encoding UTF8

    $res = Invoke-KitScript $repo 'Save-TaskCommit.ps1' @('-BatchId', 'batch-2026-01-01-commit', '-Task', 'login', '-Files', 'novo.txt,outro.txt', '-Message', 'feat: dois arquivos', '-Scope', '.', '-WorktreeArea', $area)
    Assert-Exit $res 0 'commit falhou'
    $names = ((Invoke-TestGit -Repo $wt -GitArgs @('show', '--name-only', '--format=', 'HEAD')).Text -split "`r?`n" | Where-Object { $_ -ne '' }) -join '|'
    Assert-True ($names -eq 'novo.txt|outro.txt' -or $names -eq 'outro.txt|novo.txt') "commit contem arquivos inesperados: $names"
    $porcelain = (Get-KitStatusPorcelain -RepoDir $wt) -join '|'
    Assert-True ($porcelain -match 'nao-listado\.txt') 'arquivo nao listado foi commitado por engano'

    # escopo (-Scope) violado
    New-Item -ItemType Directory -Path (Join-Path $wt 'docs') -Force | Out-Null
    Set-Content -LiteralPath (Join-Path $wt 'docs\extra.md') -Value 'x' -Encoding UTF8
    $resScope = Invoke-KitScript $repo 'Save-TaskCommit.ps1' @('-BatchId', 'batch-2026-01-01-commit', '-Task', 'login', '-Files', 'docs/extra.md', '-Message', 'fora de escopo', '-Scope', 'src/', '-WorktreeArea', $area)
    Assert-True ($resScope.Code -ne 0) 'arquivo fora do escopo foi aceito'
    # dentro do escopo -> aceito (escopo amplo declara o trabalho em andamento;
    # a recusa por sujeira fora do escopo e coberta em T22)
    $resOk = Invoke-KitScript $repo 'Save-TaskCommit.ps1' @('-BatchId', 'batch-2026-01-01-commit', '-Task', 'login', '-Files', 'docs/extra.md', '-Message', 'dentro do escopo', '-Scope', '.', '-WorktreeArea', $area)
    Assert-Exit $resOk 0 'commit dentro do escopo falhou'

    # caminho fora do worktree
    $resOut = Invoke-KitScript $repo 'Save-TaskCommit.ps1' @('-BatchId', 'batch-2026-01-01-commit', '-Task', 'login', '-Files', '..\escape.txt', '-Message', 'escape', '-Scope', '.', '-WorktreeArea', $area)
    Assert-True ($resOut.Code -ne 0) 'caminho fora do worktree foi aceito'
    # arquivo ignorado (overlay) -> protegido
    $resIgn = Invoke-KitScript $repo 'Save-TaskCommit.ps1' @('-BatchId', 'batch-2026-01-01-commit', '-Task', 'login', '-Files', '.opencode/opencode.jsonc', '-Message', 'tentativa de commitar overlay', '-Scope', '.', '-WorktreeArea', $area)
    Assert-True ($resIgn.Code -ne 0) 'arquivo ignorado (overlay) foi aceito'
    # mensagem com caractere de controle (tab) recusada
    $badMessage = "linha1" + [char]9 + "linha2"
    $resMsg = Invoke-KitScript $repo 'Save-TaskCommit.ps1' @('-BatchId', 'batch-2026-01-01-commit', '-Task', 'login', '-Files', 'nao-listado.txt', '-Message', $badMessage, '-Scope', '.', '-WorktreeArea', $area)
    Assert-True ($resMsg.Code -ne 0) 'mensagem com controle foi aceita'
}

# ----------------------------------------------------------------------------
# T09 integracao (inclui checkpoint vivo commitado com -Task int)
# ----------------------------------------------------------------------------
It 'T09 Integracao exige int limpo; checkpoint via -Task int; merge idempotente' {
    $repo = New-TestRepo 't09'
    $area = Join-Path $script:AreaBase 't09'
    Assert-Exit (Invoke-KitScript $repo 'Initialize-Batch.ps1' @('-BatchId', 'batch-2026-01-01-int', '-Tasks', 'login,perfil', '-WorktreeArea', $area, '-ConfirmPersonasAvailable')) 0 'inicializacao falhou'
    $wtL = Join-Path $area 'batch-2026-01-01-int-login'
    $wtI = Join-Path $area 'batch-2026-01-01-int-int'
    Set-Content -LiteralPath (Join-Path $wtL 'feat.txt') -Value 'login ok' -Encoding UTF8
    Assert-Exit (Invoke-KitScript $repo 'Save-TaskCommit.ps1' @('-BatchId', 'batch-2026-01-01-int', '-Task', 'login', '-Files', 'feat.txt', '-Message', 'feat: login', '-Scope', '.', '-WorktreeArea', $area)) 0 'commit da tarefa falhou'

    # checkpoint vivo sujo -> merge recusado
    Set-Content -LiteralPath (Join-Path $wtI 'docs\workflow\CHECKPOINT.md') -Value "# checkpoint`n- lote batch-2026-01-01-int em andamento" -Encoding UTF8
    $resDirty = Invoke-KitScript $repo 'Merge-TaskBranch.ps1' @('-BatchId', 'batch-2026-01-01-int', '-Task', 'login', '-WorktreeArea', $area)
    Assert-True ($resDirty.Code -ne 0) 'merge com worktree de integracao sujo deveria ser recusado'

    # commita o checkpoint com -Task int -> merge prossegue
    Assert-Exit (Invoke-KitScript $repo 'Save-TaskCommit.ps1' @('-BatchId', 'batch-2026-01-01-int', '-Task', 'int', '-Files', 'docs/workflow/CHECKPOINT.md', '-Message', 'checkpoint: em andamento', '-WorktreeArea', $area)) 0 'commit do checkpoint falhou'
    Assert-Exit (Invoke-KitScript $repo 'Merge-TaskBranch.ps1' @('-BatchId', 'batch-2026-01-01-int', '-Task', 'login', '-WorktreeArea', $area)) 0 'integracao falhou'
    Assert-True (Test-KitAncestor -MainRoot $repo -Branch 'task/batch-2026-01-01-int/login' -Ancestor 'int/batch-2026-01-01-int') 'branch da tarefa deveria ser ancestral da int'

    # idempotencia
    $resAgain = Invoke-KitScript $repo 'Merge-TaskBranch.ps1' @('-BatchId', 'batch-2026-01-01-int', '-Task', 'login', '-WorktreeArea', $area)
    Assert-Exit $resAgain 0 're-merge deveria exit 0'
    Assert-True ($resAgain.Text -match 'ja integrada|Ja integrada') 're-merge deveria relatar ja integrada'
}

# ----------------------------------------------------------------------------
# T10 conflito intencional
# ----------------------------------------------------------------------------
It 'T10 Conflito intencional: merge falha, estado preservado, nada descartado' {
    $repo = New-TestRepo 't10'
    $area = Join-Path $script:AreaBase 't10'
    Assert-Exit (Invoke-KitScript $repo 'Initialize-Batch.ps1' @('-BatchId', 'batch-2026-01-01-conf', '-Tasks', 'a,b', '-WorktreeArea', $area, '-ConfirmPersonasAvailable')) 0 'inicializacao falhou'
    $wtA = Join-Path $area 'batch-2026-01-01-conf-a'
    $wtB = Join-Path $area 'batch-2026-01-01-conf-b'
    $wtI = Join-Path $area 'batch-2026-01-01-conf-int'
    Set-Content -LiteralPath (Join-Path $wtA 'compartilhado.txt') -Value 'versao A' -Encoding UTF8
    Set-Content -LiteralPath (Join-Path $wtB 'compartilhado.txt') -Value 'versao B' -Encoding UTF8
    Assert-Exit (Invoke-KitScript $repo 'Save-TaskCommit.ps1' @('-BatchId', 'batch-2026-01-01-conf', '-Task', 'a', '-Files', 'compartilhado.txt', '-Message', 'a', '-Scope', '.', '-WorktreeArea', $area)) 0 'commit a falhou'
    Assert-Exit (Invoke-KitScript $repo 'Save-TaskCommit.ps1' @('-BatchId', 'batch-2026-01-01-conf', '-Task', 'b', '-Files', 'compartilhado.txt', '-Message', 'b', '-Scope', '.', '-WorktreeArea', $area)) 0 'commit b falhou'

    Assert-Exit (Invoke-KitScript $repo 'Merge-TaskBranch.ps1' @('-BatchId', 'batch-2026-01-01-conf', '-Task', 'a', '-WorktreeArea', $area)) 0 'merge a falhou'
    $resB = Invoke-KitScript $repo 'Merge-TaskBranch.ps1' @('-BatchId', 'batch-2026-01-01-conf', '-Task', 'b', '-WorktreeArea', $area)
    Assert-True ($resB.Code -ne 0) 'merge conflitante deveria falhar'
    Assert-True ($resB.Text -match 'CONFLITO|Conflito') 'relatorio deveria indicar conflito'
    $status = (Get-KitStatusPorcelain -RepoDir $wtI) -join '|'
    Assert-True ($status -match 'UU') 'estado conflitante (UU) esperado no worktree de integracao'

    # abort manual (simula aprovacao humana) e preservacao das branches
    $abort = Invoke-TestGit -Repo $wtI -GitArgs @('merge', '--abort')
    Assert-Equal $abort.Code 0 'merge --abort falhou'
    Assert-Equal ((Get-KitStatusPorcelain -RepoDir $wtI).Count) 0 'worktree de integracao deveria voltar a limpo'
    Assert-True (Test-KitBranchExists -MainRoot $repo -Branch 'task/batch-2026-01-01-conf/b') 'branch b deveria permanecer preservada'
    Assert-True (Test-Path -LiteralPath $wtB) 'worktree b deveria permanecer preservado'
}

# ----------------------------------------------------------------------------
# T11 recuperacao de lote interrompido (orfao)
# ----------------------------------------------------------------------------
It 'T11 Orfao detectado e relatado sem prune automatico; recuperacao manual funciona' {
    $repo = New-TestRepo 't11'
    $area = Join-Path $script:AreaBase 't11'
    Assert-Exit (Invoke-KitScript $repo 'Initialize-Batch.ps1' @('-BatchId', 'batch-2026-01-01-rec', '-Tasks', 'login', '-WorktreeArea', $area, '-ConfirmPersonasAvailable')) 0 'inicializacao falhou'
    $wt = Join-Path $area 'batch-2026-01-01-rec-login'
    Remove-Item -LiteralPath $wt -Recurse -Force

    $st = Invoke-KitScript $repo 'Get-BatchStatus.ps1' @('-BatchId', 'batch-2026-01-01-rec', '-WorktreeArea', $area)
    Assert-Exit $st 0 'status falhou'
    Assert-True ($st.Text -match 'ORFAO|Orfao|orfao') 'status deveria relatar worktree orfao'

    $rec = Invoke-KitScript $repo 'Recover-Batch.ps1' @('-BatchId', 'batch-2026-01-01-rec', '-WorktreeArea', $area)
    Assert-Exit $rec 0 'recover falhou'
    Assert-True ($rec.Text -match 'ORFAOS|Orfaos') 'recover deveria listar orfaos'
    Assert-True ($rec.Text -match 'prune') 'recover deveria sugerir prune manual'
    # NENHUM prune automatico: registro persiste
    $wtCount = ((Invoke-TestGit -Repo $repo -GitArgs @('worktree', 'list')).Text -split "`r?`n" | Where-Object { $_ -ne '' }).Count
    Assert-Equal $wtCount 3 'registro de worktree nao deveria ser removido pelo relatorio'

    $md = Invoke-KitScript $repo 'Recover-Batch.ps1' @('-BatchId', 'batch-2026-01-01-rec', '-WorktreeArea', $area, '-AsMarkdown')
    Assert-Exit $md 0 'recover -AsMarkdown falhou'
    Assert-True ($md.Text -match '### Estado real') 'bloco markdown esperado'

    # recuperacao manual (passo humano): prune + re-add
    $null = Invoke-TestGit -Repo $repo -GitArgs @('worktree', 'prune')
    $readd = Invoke-TestGit -Repo $repo -GitArgs @('worktree', 'add', $wt, 'task/batch-2026-01-01-rec/login')
    Assert-Equal $readd.Code 0 're-add manual falhou'
    $st2 = Invoke-KitScript $repo 'Get-BatchStatus.ps1' @('-BatchId', 'batch-2026-01-01-rec', '-WorktreeArea', $area)
    Assert-True ($st2.Text -notmatch 'ORFAO') 'apos recuperacao nao deveria haver orfao'
}

# ----------------------------------------------------------------------------
# T12 limpeza segura
# ----------------------------------------------------------------------------
It 'T12 Limpeza: previa por padrao; recusa sujo/nao integrado; -WhatIf respeitado; int preservado' {
    $repo = New-TestRepo 't12'
    $area = Join-Path $script:AreaBase 't12'
    Assert-Exit (Invoke-KitScript $repo 'Initialize-Batch.ps1' @('-BatchId', 'batch-2026-01-01-clean', '-Tasks', 'a,b,c', '-WorktreeArea', $area, '-ConfirmPersonasAvailable')) 0 'inicializacao falhou'
    $wtA = Join-Path $area 'batch-2026-01-01-clean-a'
    $wtB = Join-Path $area 'batch-2026-01-01-clean-b'
    $wtC = Join-Path $area 'batch-2026-01-01-clean-c'
    $wtI = Join-Path $area 'batch-2026-01-01-clean-int'

    Set-Content -LiteralPath (Join-Path $wtA 'a.txt') -Value 'x' -Encoding UTF8
    Assert-Exit (Invoke-KitScript $repo 'Save-TaskCommit.ps1' @('-BatchId', 'batch-2026-01-01-clean', '-Task', 'a', '-Files', 'a.txt', '-Message', 'a', '-Scope', '.', '-WorktreeArea', $area)) 0 'commit a falhou'
    Assert-Exit (Invoke-KitScript $repo 'Merge-TaskBranch.ps1' @('-BatchId', 'batch-2026-01-01-clean', '-Task', 'a', '-WorktreeArea', $area)) 0 'merge a falhou'
    Set-Content -LiteralPath (Join-Path $wtB 'b.txt') -Value 'x' -Encoding UTF8
    Assert-Exit (Invoke-KitScript $repo 'Save-TaskCommit.ps1' @('-BatchId', 'batch-2026-01-01-clean', '-Task', 'b', '-Files', 'b.txt', '-Message', 'b', '-Scope', '.', '-WorktreeArea', $area)) 0 'commit b falhou'
    # c permanece sujo (nao commitado)
    Set-Content -LiteralPath (Join-Path $wtC 'c-nao-commitado.txt') -Value 'pendente' -Encoding UTF8

    # previa por padrao: nada removido
    $prev = Invoke-KitScript $repo 'Remove-BatchWorktrees.ps1' @('-BatchId', 'batch-2026-01-01-clean', '-WorktreeArea', $area)
    Assert-True ($prev.Text -match 'PREVIA') 'deveria executar apenas previa sem -ConfirmValidated'
    Assert-True (Test-Path -LiteralPath $wtA) 'previa nao deveria remover worktree a'

    # execucao confirmada: a removido; b (nao integrada) e c (sujo) recusados
    $rm = Invoke-KitScript $repo 'Remove-BatchWorktrees.ps1' @('-BatchId', 'batch-2026-01-01-clean', '-WorktreeArea', $area, '-ConfirmValidated')
    Assert-True ($rm.Code -eq 2) 'remocao com recusas deveria exit 2'
    Assert-True (-not (Test-Path -LiteralPath $wtA)) 'worktree a deveria ser removido'
    Assert-True (-not (Test-KitBranchExists -MainRoot $repo -Branch 'task/batch-2026-01-01-clean/a')) 'branch a deveria ser removida'
    Assert-True (Test-Path -LiteralPath $wtB) 'worktree b (nao integrada) deveria permanecer'
    Assert-True (Test-KitBranchExists -MainRoot $repo -Branch 'task/batch-2026-01-01-clean/b') 'branch b deveria permanecer'
    Assert-True (Test-Path -LiteralPath $wtC) 'worktree c (sujo) deveria permanecer'
    Assert-True (Test-Path -LiteralPath $wtI) 'worktree de integracao deveria permanecer SEMPRE'
    Assert-True (Test-KitBranchExists -MainRoot $repo -Branch 'int/batch-2026-01-01-clean') 'branch de integracao deveria permanecer SEMPRE'

    # tentativa de remover via -Tasks int -> slug reservado
    $resInt = Invoke-KitScript $repo 'Remove-BatchWorktrees.ps1' @('-BatchId', 'batch-2026-01-01-clean', '-WorktreeArea', $area, '-Tasks', 'int', '-ConfirmValidated')
    Assert-True ($resInt.Code -ne 0) '-Tasks int deveria ser recusado (worktree de integracao intocavel)'

    # -WhatIt com ConfirmValidated nao remove
    $repo2 = New-TestRepo 't12b'
    $area2 = Join-Path $script:AreaBase 't12b'
    Assert-Exit (Invoke-KitScript $repo2 'Initialize-Batch.ps1' @('-BatchId', 'batch-2026-01-01-wi', '-Tasks', 'x', '-WorktreeArea', $area2, '-ConfirmPersonasAvailable')) 0 'inicializacao falhou'
    $wtX = Join-Path $area2 'batch-2026-01-01-wi-x'
    Set-Content -LiteralPath (Join-Path $wtX 'x.txt') -Value 'x' -Encoding UTF8
    Assert-Exit (Invoke-KitScript $repo2 'Save-TaskCommit.ps1' @('-BatchId', 'batch-2026-01-01-wi', '-Task', 'x', '-Files', 'x.txt', '-Message', 'x', '-Scope', '.', '-WorktreeArea', $area2)) 0 'commit x falhou'
    Assert-Exit (Invoke-KitScript $repo2 'Merge-TaskBranch.ps1' @('-BatchId', 'batch-2026-01-01-wi', '-Task', 'x', '-WorktreeArea', $area2)) 0 'merge x falhou'
    $wi = Invoke-KitScript $repo2 'Remove-BatchWorktrees.ps1' @('-BatchId', 'batch-2026-01-01-wi', '-WorktreeArea', $area2, '-ConfirmValidated', '-WhatIf')
    Assert-Exit $wi 0 'WhatIf falhou'
    Assert-True (Test-Path -LiteralPath $wtX) '-WhatIf nao deveria remover worktree'
}

# ----------------------------------------------------------------------------
# T13 operacoes fora do lote
# ----------------------------------------------------------------------------
It 'T13 Operacoes fora do lote sao recusadas (tarefa, lote e branch inexistente; branch errada)' {
    $repo = New-TestRepo 't13'
    $area = Join-Path $script:AreaBase 't13'
    Assert-Exit (Invoke-KitScript $repo 'Initialize-Batch.ps1' @('-BatchId', 'batch-2026-01-01-out', '-Tasks', 'login', '-WorktreeArea', $area, '-ConfirmPersonasAvailable')) 0 'inicializacao falhou'

    $resGhost = Invoke-KitScript $repo 'Merge-TaskBranch.ps1' @('-BatchId', 'batch-2026-01-01-out', '-Task', 'ghost', '-WorktreeArea', $area)
    Assert-True ($resGhost.Code -ne 0) 'merge de tarefa inexistente deveria falhar'

    $resBatch = Invoke-KitScript $repo 'Merge-TaskBranch.ps1' @('-BatchId', 'batch-2026-01-01-nao-existe', '-Task', 'login', '-WorktreeArea', $area)
    Assert-True ($resBatch.Code -ne 0) 'merge em lote inexistente deveria falhar'

    $resRm = Invoke-KitScript $repo 'Remove-BatchWorktrees.ps1' @('-BatchId', 'batch-2026-01-01-nao-existe', '-WorktreeArea', $area, '-ConfirmValidated')
    Assert-True ($resRm.Code -ne 0) 'remocao em lote inexistente deveria falhar'

    $resSave = Invoke-KitScript $repo 'Save-TaskCommit.ps1' @('-BatchId', 'batch-2026-01-01-out', '-Task', 'ghost', '-Files', 'x.txt', '-Message', 'x', '-Scope', '.')
    Assert-True ($resSave.Code -ne 0) 'commit em worktree nao registrado deveria falhar'

    # worktree de integracao em branch errada -> destino recusado
    $wtI = Join-Path $area 'batch-2026-01-01-out-int'
    Set-Content -LiteralPath (Join-Path $wtI 'feat.txt') -Value 'x' -Encoding UTF8
    Assert-Exit (Invoke-KitScript $repo 'Save-TaskCommit.ps1' @('-BatchId', 'batch-2026-01-01-out', '-Task', 'int', '-Files', 'feat.txt', '-Message', 'int', '-WorktreeArea', $area)) 0 'commit int falhou'
    $sw = Invoke-TestGit -Repo $wtI -GitArgs @('switch', '-c', 'ramo-falso')
    Assert-Equal $sw.Code 0 'switch falhou'
    $resWrong = Invoke-KitScript $repo 'Merge-TaskBranch.ps1' @('-BatchId', 'batch-2026-01-01-out', '-Task', 'login', '-WorktreeArea', $area)
    Assert-True ($resWrong.Code -ne 0) 'merge com worktree de integracao em branch errada deveria falhar'
    $null = Invoke-TestGit -Repo $wtI -GitArgs @('switch', 'int/batch-2026-01-01-out')
}

# ----------------------------------------------------------------------------
# T14 caminhos e areas invalidos
# ----------------------------------------------------------------------------
It 'T14 Areas e caminhos invalidos falham claramente (area relativa, area sobre arquivo)' {
    $repo = New-TestRepo 't14'
    $resRel = Invoke-KitScript $repo 'Initialize-Batch.ps1' @('-BatchId', 'batch-2026-01-01-path', '-Tasks', 'login', '-WorktreeArea', 'area-relativa', '-ConfirmPersonasAvailable')
    Assert-True ($resRel.Code -ne 0) 'area relativa deveria ser recusada'
    $filePath = Join-Path $script:TempBase 't14-arquivo.txt'
    Set-Content -LiteralPath $filePath -Value 'sou um arquivo, nao um diretorio'
    $resFile = Invoke-KitScript $repo 'Initialize-Batch.ps1' @('-BatchId', 'batch-2026-01-01-path', '-Tasks', 'login', '-WorktreeArea', $filePath, '-ConfirmPersonasAvailable')
    Assert-True ($resFile.Code -ne 0) 'area apontando para arquivo deveria falhar'
}

# ----------------------------------------------------------------------------
# T15 sintaxe de scripts e configuracoes do template real
# ----------------------------------------------------------------------------
It 'T15 Sintaxe de todos os scripts do kit validada pelo parser do PowerShell' {
    $files = @(Get-ChildItem -LiteralPath $script:KitDir -Filter '*.ps1' -File)
    Assert-True ($files.Count -ge 8) 'kit deveria ter lib + 7 scripts'
    foreach ($f in $files) {
        $tokens = $null; $errors = $null
        [void][System.Management.Automation.Language.Parser]::ParseFile($f.FullName, [ref]$tokens, [ref]$errors)
        Assert-Equal @($errors).Count 0 "erro de sintaxe em $($f.Name)"
    }
}

It 'T16 Configuracoes reais do template: JSONC valido, push negado, overlay com 11 personas' {
    $root = $script:TemplateRoot
    $cfg = ConvertFrom-KitJsonc -Path (Join-Path $root 'opencode.jsonc')
    Assert-True ($null -ne $cfg.permissions) 'raiz sem permissions'
    $pushDeny = @($cfg.permissions | Where-Object { $_.action -eq 'shell' -and $_.resource -eq 'git push *' -and $_.effect -eq 'deny' })
    Assert-Equal $pushDeny.Count 1 'regra deny de git push ausente'
    $kitAllows = @($cfg.permissions | Where-Object { $_.action -eq 'shell' -and $_.resource -like '*tools/batch/*' -and $_.effect -eq 'allow' })
    Assert-True ($kitAllows.Count -ge 14) 'allowlists do kit ausentes/insuficientes'
    Assert-True ($null -ne $cfg.policies) 'policies ausentes'
    Assert-Equal @($cfg.policies | Where-Object { $_.resource -eq 'shell:git push *' -and $_.effect -eq 'deny' }).Count 1 'policy de push ausente'

    $models = Test-KitModelsOverlay -Path (Join-Path $root '.opencode\opencode.jsonc')
    Assert-Equal $models.Count 11 'overlay real deveria mapear as onze personas'

    $null = ConvertFrom-KitJsonc -Path (Join-Path $root '.opencode\opencode.models.example.jsonc')
}

# ----------------------------------------------------------------------------
# T17-T19 barreiras de seguranca (ADR-002)
# ----------------------------------------------------------------------------
It 'T17 Save-TaskCommit recusa barreiras incondicionalmente; escape antigo nao existe mais' {
    $repo = New-TestRepo 't17'
    $area = Join-Path $script:AreaBase 't17'
    Assert-Exit (Invoke-KitScript $repo 'Initialize-Batch.ps1' @('-BatchId', 'batch-2026-01-01-bar', '-Tasks', 'login', '-WorktreeArea', $area, '-ConfirmPersonasAvailable')) 0 'inicializacao falhou'
    $wt = Join-Path $area 'batch-2026-01-01-bar-login'

    # Implementador tenta commitar alteracoes em barreiras do template.
    Add-Content -LiteralPath (Join-Path $wt 'tools\batch\Get-BatchStatus.ps1') -Value '# alteracao indevida em barreira' -Encoding UTF8
    Set-Content -LiteralPath (Join-Path $wt 'opencode.jsonc') -Value '{ "probe": true }' -Encoding UTF8

    $res = Invoke-KitScript $repo 'Save-TaskCommit.ps1' @('-BatchId', 'batch-2026-01-01-bar', '-Task', 'login', '-Files', 'opencode.jsonc,tools/batch/Get-BatchStatus.ps1', '-Message', 'tentativa indevida', '-Scope', '.', '-WorktreeArea', $area)
    Assert-True ($res.Code -ne 0) 'commit com barreiras deveria ser recusado'
    Assert-True ($res.Text -match 'barreira') 'mensagem deveria citar barreira'
    Assert-True ($res.Text -match 'procedimento administrativo') 'mensagem deveria citar o procedimento administrativo'
    Assert-True ($res.Text -match 'opencode\.jsonc' -and $res.Text -match 'Get-BatchStatus\.ps1') 'mensagem deveria listar os arquivos'

    # O escape antigo (-AllowBarrierChanges) foi removido: invocar com ele falha
    # por parametro inexistente - nenhum caminho de lote commita barreira.
    $resEsc = Invoke-KitScript $repo 'Save-TaskCommit.ps1' @('-BatchId', 'batch-2026-01-01-bar', '-Task', 'login', '-Files', 'opencode.jsonc', '-Message', 'escape', '-WorktreeArea', $area, '-AllowBarrierChanges')
    Assert-True ($resEsc.Code -ne 0) 'escape removido deveria falhar (parametro inexistente)'
    Assert-True ($resEsc.Text -notmatch 'Commit criado') 'nenhum commit deveria ser criado com o escape antigo'

    # Nada commitado: branch da tarefa segue com um unico commit (a base).
    $logRes = Invoke-TestGit -Repo $wt -GitArgs @('log', '--oneline')
    Assert-Equal @(($logRes.Text -split "`r?`n" | Where-Object { $_ -ne '' })).Count 1 'branch da tarefa nao deveria ter commits extras'
}

It 'T18 Test-KitBarrierPath reconhece barreiras na raiz do repositorio' {
    Assert-True  (Test-KitBarrierPath -RelPath 'opencode.jsonc') 'opencode.jsonc deveria ser barreira'
    Assert-True  (Test-KitBarrierPath -RelPath 'tools/batch/BatchKit.lib.ps1') 'kit deveria ser barreira'
    Assert-True  (Test-KitBarrierPath -RelPath 'tools\batch\tests\Invoke-BatchKitTests.ps1') 'tests do kit deveria ser barreira'
    Assert-True  (Test-KitBarrierPath -RelPath '.opencode/agents/developer.md') 'perfis deveriam ser barreira'
    Assert-True  (Test-KitBarrierPath -RelPath '.opencode/commands/plan-batch.md') 'comandos deveriam ser barreira'
    Assert-True  (Test-KitBarrierPath -RelPath '.opencode/opencode.jsonc') 'overlay local deveria ser barreira'
    Assert-True  (Test-KitBarrierPath -RelPath '.gitignore') '.gitignore deveria ser barreira'
    Assert-True  (Test-KitBarrierPath -RelPath '.codex/config.toml') 'config do codex deveria ser barreira'
    Assert-True  (Test-KitBarrierPath -RelPath '.codex/agents/developer.toml') 'perfis do codex deveriam ser barreira'
    Assert-False (Test-KitBarrierPath -RelPath 'docs/opencode.jsonc') 'arquivo homonimo fora da raiz nao e barreira'
    Assert-False (Test-KitBarrierPath -RelPath 'docs/workflow/CHECKPOINT.md') 'checkpoint nao e barreira'
    Assert-False (Test-KitBarrierPath -RelPath 'src/tools/batch/x.txt') 'caminho com prefixo no meio nao e barreira'
    Assert-False (Test-KitBarrierPath -RelPath 'opencode.jsonc.bak') 'variante .bak nao e barreira'
    Assert-False (Test-KitBarrierPath -RelPath '') 'caminho vazio nao e barreira'
}

It 'T19 Merge-TaskBranch recusa branch que altera barreira; int permanece inalterada' {
    $repo = New-TestRepo 't19'
    $area = Join-Path $script:AreaBase 't19'
    Assert-Exit (Invoke-KitScript $repo 'Initialize-Batch.ps1' @('-BatchId', 'batch-2026-01-01-bar2', '-Tasks', 'infra', '-WorktreeArea', $area, '-ConfirmPersonasAvailable')) 0 'inicializacao falhou'
    $wt = Join-Path $area 'batch-2026-01-01-bar2-infra'
    $wtI = Join-Path $area 'batch-2026-01-01-bar2-int'

    # Vetor realista: commit de barreira feito com git direto no worktree da
    # tarefa (o kit recusaria; git direto exige aprovacao e permanece possivel).
    Add-Content -LiteralPath (Join-Path $wt '.gitignore') -Value '# linha de teste indevida em barreira' -Encoding UTF8
    $null = Invoke-TestGit -Repo $wt -GitArgs @('add', '.gitignore')
    $null = Invoke-TestGit -Repo $wt -GitArgs @('commit', '-m', 'barreira via git direto')

    $intBefore = (Invoke-TestGit -Repo $wtI -GitArgs @('rev-parse', 'HEAD')).Text.Trim()
    $res = Invoke-KitScript $repo 'Merge-TaskBranch.ps1' @('-BatchId', 'batch-2026-01-01-bar2', '-Task', 'infra', '-WorktreeArea', $area)
    Assert-True ($res.Code -ne 0) 'merge de branch com barreira deveria ser recusado'
    Assert-True ($res.Text -match 'barreira') 'mensagem deveria citar barreira'
    Assert-True ($res.Text -match 'RECUSADA') 'mensagem deveria declarar recusa'
    Assert-True ($res.Text -match '\.gitignore') 'mensagem deveria citar .gitignore'

    # Nada foi mesclado: int no mesmo commit e branch de tarefa nao e ancestral.
    $intAfter = (Invoke-TestGit -Repo $wtI -GitArgs @('rev-parse', 'HEAD')).Text.Trim()
    Assert-Equal $intAfter $intBefore 'branch int nao deveria ter mudado'
    Assert-False (Test-KitAncestor -MainRoot $repo -Branch 'task/batch-2026-01-01-bar2/infra' -Ancestor 'int/batch-2026-01-01-bar2') 'task nao deveria ter virado ancestral'
}

# ----------------------------------------------------------------------------
# T20 configuracoes reais do template: barreiras por perfil e allowlist nova
# ----------------------------------------------------------------------------
It 'T20 Barreiras negadas globalmente na raiz, re-permitidas ao orquestrador e negadas por perfil; question centralizado' {
    $root = $script:TemplateRoot

    # Camada global: denies de edicao de barreira e de question na raiz.
    $cfg = ConvertFrom-KitJsonc -Path (Join-Path $root 'opencode.jsonc')
    foreach ($res in @('opencode.jsonc', '.gitignore', '.opencode/agents/*', '.opencode/commands/*', '.opencode/opencode.jsonc', '.opencode/opencode.local.*', '.codex/*', 'tools/batch/*')) {
        Assert-True (@($cfg.permissions | Where-Object { $_.action -eq 'edit' -and $_.resource -eq $res -and $_.effect -eq 'deny' }).Count -eq 1) "deny global de '$res' ausente na raiz"
    }
    Assert-True (@($cfg.permissions | Where-Object { $_.action -eq 'question' -and $_.resource -eq '*' -and $_.effect -eq 'deny' }).Count -eq 1) 'deny global de question ausente'

    # Excecao unica: o orquestrador re-permite edicao e question.
    $orch = [System.IO.File]::ReadAllText((Join-Path $root '.opencode\agents\orchestrator.md'))
    Assert-True ($orch -match '(?s)action: edit.*?resource: "\*".*?effect: allow') 'orchestrator sem re-permissao de edicao'
    Assert-True ($orch -match '(?s)action: question.*?resource: "\*".*?effect: allow') 'orchestrator sem allow de question'

    # Implementadores e integrator: denies de barreira APOS o allow generico
    # (regras de perfil anexam depois das globais e venceriam a negacao global).
    foreach ($n in @('developer', 'backend_developer', 'frontend_developer', 'dba', 'devops', 'integrator')) {
        $t = [System.IO.File]::ReadAllText((Join-Path $root ".opencode\agents\$n.md"))
        $editIdx = $t.IndexOf('action: edit')
        Assert-True ($editIdx -ge 0) "$n sem regra de edicao"
        $allowIdx = $t.IndexOf('resource: "*"', $editIdx)
        Assert-True ($allowIdx -gt $editIdx) "$n sem allow generico de edicao"
        foreach ($res in @('opencode.jsonc', '.gitignore', '.opencode/agents/*', '.opencode/commands/*', '.opencode/opencode.jsonc', '.opencode/opencode.local.*', '.codex/*', 'tools/batch/*')) {
            $needle = 'resource: "' + $res + '"'
            $idx = $t.IndexOf($needle)
            Assert-True ($idx -gt $allowIdx) "${n}: deny de '$res' ausente ou antes do allow generico"
            $effectIdx = $t.IndexOf('effect: deny', $idx)
            Assert-True ($effectIdx -gt $idx -and ($effectIdx - $idx) -lt 80) "${n}: deny de '$res' sem effect deny imediato"
        }
    }

    # Subagentes nao re-permitem question (a negacao global vale para eles).
    foreach ($n in @('developer', 'backend_developer', 'frontend_developer', 'dba', 'devops', 'integrator', 'qa', 'explorer', 'systems_analyst', 'tech_lead')) {
        $t = [System.IO.File]::ReadAllText((Join-Path $root ".opencode\agents\$n.md"))
        Assert-False ($t -match '(?s)action: question.*?effect: allow') "$n nao deveria re-permitir question"
    }

    # Allowlists novas da raiz: inspecao git adicional, harness e skill.
    foreach ($r in @('git rev-parse *', 'git ls-files *', 'git check-ignore *')) {
        Assert-True (@($cfg.permissions | Where-Object { $_.action -eq 'shell' -and $_.resource -eq $r -and $_.effect -eq 'allow' }).Count -eq 1) "allow de '$r' ausente na raiz"
    }
    Assert-True (@($cfg.permissions | Where-Object { $_.action -eq 'shell' -and $_.resource -like '*tools/batch/tests/Invoke-BatchKitTests.ps1 *' -and $_.effect -eq 'allow' }).Count -eq 2) 'allowlist do harness (powershell+pwsh) ausente'
    Assert-True (@($cfg.permissions | Where-Object { $_.action -eq 'skill' -and $_.resource -eq '*' -and $_.effect -eq 'allow' }).Count -eq 1) 'allow de skill ausente'
}

# ----------------------------------------------------------------------------
# T21 pre-voo de personas e baseline da arvore principal
# ----------------------------------------------------------------------------
It 'T21 Initialize exige -ConfirmPersonasAvailable e registra baseline com sujeira pre-existente' {
    $repo = New-TestRepo 't21'
    $area = Join-Path $script:AreaBase 't21'
    # sujeira pre-existente do usuario ANTES do init
    Set-Content -LiteralPath (Join-Path $repo 'usuario-pre-existente.txt') -Value 'dado do usuario' -Encoding UTF8

    # sem a flag -> recusa antes de criar qualquer coisa
    $resNo = Invoke-KitScript $repo 'Initialize-Batch.ps1' @('-BatchId', 'batch-2026-01-01-voo', '-Tasks', 'login', '-WorktreeArea', $area)
    Assert-True ($resNo.Code -ne 0) 'initialize sem -ConfirmPersonasAvailable deveria ser recusado'
    Assert-True ($resNo.Text -match 'personas') 'mensagem deveria citar personas'
    Assert-True ($resNo.Text -match 'substituicao silenciosa') 'mensagem deveria proibir substituicao silenciosa'
    Assert-False (Test-KitBranchExists -MainRoot $repo -Branch 'int/batch-2026-01-01-voo') 'nenhum branch deveria existir apos a recusa'

    # com a flag -> cria lote e registra baseline
    $res = Invoke-KitScript $repo 'Initialize-Batch.ps1' @('-BatchId', 'batch-2026-01-01-voo', '-Tasks', 'login', '-WorktreeArea', $area, '-ConfirmPersonasAvailable')
    Assert-Exit $res 0 'initialize com flag falhou'
    $baselinePath = Join-Path $area 'batch-2026-01-01-voo.main-baseline.json'
    Assert-True (Test-Path -LiteralPath $baselinePath) 'baseline da arvore principal ausente'
    $baseline = Read-KitMainBaseline -Area $area -BatchId 'batch-2026-01-01-voo'
    Assert-True (@($baseline.Entries -match 'usuario-pre-existente').Count -gt 0) 'baseline deveria registrar sujeira pre-existente do usuario'
    Assert-True ($res.Text -match 'Baseline da arvore principal') 'saida deveria citar o baseline'
}

# ----------------------------------------------------------------------------
# T22 escopo obrigatorio e deteccao de sujeira fora do escopo no commit
# ----------------------------------------------------------------------------
It 'T22 Save-TaskCommit exige -Scope em tarefas e recusa alteracoes fora do escopo sem descartar nada' {
    $repo = New-TestRepo 't22'
    $area = Join-Path $script:AreaBase 't22'
    Assert-Exit (Invoke-KitScript $repo 'Initialize-Batch.ps1' @('-BatchId', 'batch-2026-01-01-scope', '-Tasks', 'login', '-WorktreeArea', $area, '-ConfirmPersonasAvailable')) 0 'inicializacao falhou'
    $wt = Join-Path $area 'batch-2026-01-01-scope-login'
    $base = (Invoke-TestGit -Repo $repo -GitArgs @('rev-parse', 'main')).Text.Trim()
    New-Item -ItemType Directory -Path (Join-Path $wt 'src') -Force | Out-Null
    Set-Content -LiteralPath (Join-Path $wt 'src\feat.txt') -Value 'implementado' -Encoding UTF8

    # commit de tarefa sem -Scope -> recusa
    $resNo = Invoke-KitScript $repo 'Save-TaskCommit.ps1' @('-BatchId', 'batch-2026-01-01-scope', '-Task', 'login', '-Files', 'src/feat.txt', '-Message', 'sem escopo', '-WorktreeArea', $area)
    Assert-True ($resNo.Code -ne 0) 'commit de tarefa sem -Scope deveria ser recusado'
    Assert-True ($resNo.Text -match 'obrigatorio') 'mensagem deveria exigir escopo'

    # escrita cruzada simulada (drill 2): arquivo inesperado de outro worktree/sessao
    Set-Content -LiteralPath (Join-Path $wt 'probe-cruzado.txt') -Value 'escrita inesperada' -Encoding UTF8
    $resStray = Invoke-KitScript $repo 'Save-TaskCommit.ps1' @('-BatchId', 'batch-2026-01-01-scope', '-Task', 'login', '-Files', 'src/feat.txt', '-Message', 'feat: com sonda presente', '-Scope', 'src/', '-WorktreeArea', $area)
    Assert-True ($resStray.Code -ne 0) 'commit com sujeira fora do escopo deveria ser recusado'
    Assert-True ($resStray.Text -match 'FORA DO ESCOPO') 'mensagem deveria declarar fora do escopo'
    Assert-True ($resStray.Text -match 'probe-cruzado') 'mensagem deveria listar o arquivo inesperado'
    Assert-Equal ((Invoke-TestGit -Repo $wt -GitArgs @('rev-parse', 'HEAD')).Text.Trim()) $base 'nada deveria ter sido commitado na recusa'
    Assert-True (Test-Path -LiteralPath (Join-Path $wt 'probe-cruzado.txt')) 'a recusa nao deveria descartar o arquivo inesperado'

    # resolucao autorizada (orquestrador/humano decide; aqui removemos no teste)
    Remove-Item -LiteralPath (Join-Path $wt 'probe-cruzado.txt') -Force
    Assert-Exit (Invoke-KitScript $repo 'Save-TaskCommit.ps1' @('-BatchId', 'batch-2026-01-01-scope', '-Task', 'login', '-Files', 'src/feat.txt', '-Message', 'feat: implementado', '-Scope', 'src/', '-WorktreeArea', $area)) 0 'commit apos resolucao falhou'

    # trabalho em andamento DENTRO do escopo nao bloqueia commit de outro arquivo do escopo
    Set-Content -LiteralPath (Join-Path $wt 'src\wip.txt') -Value 'em andamento' -Encoding UTF8
    Set-Content -LiteralPath (Join-Path $wt 'src\feat2.txt') -Value 'segundo' -Encoding UTF8
    Assert-Exit (Invoke-KitScript $repo 'Save-TaskCommit.ps1' @('-BatchId', 'batch-2026-01-01-scope', '-Task', 'login', '-Files', 'src/feat2.txt', '-Message', 'feat: segundo', '-Scope', 'src/', '-WorktreeArea', $area)) 0 'sujeira dentro do escopo nao deveria bloquear'
}

# ----------------------------------------------------------------------------
# T23 deteccao de alteracoes cruzadas na arvore principal antes do merge
# ----------------------------------------------------------------------------
It 'T23 Merge recusa alteracoes novas na arvore principal (drift) preservando tudo; lote legado sem baseline' {
    $repo = New-TestRepo 't23'
    $area = Join-Path $script:AreaBase 't23'
    Assert-Exit (Invoke-KitScript $repo 'Initialize-Batch.ps1' @('-BatchId', 'batch-2026-01-01-drift', '-Tasks', 'login', '-WorktreeArea', $area, '-ConfirmPersonasAvailable')) 0 'inicializacao falhou'
    $wt = Join-Path $area 'batch-2026-01-01-drift-login'
    Set-Content -LiteralPath (Join-Path $wt 'feat.txt') -Value 'x' -Encoding UTF8
    Assert-Exit (Invoke-KitScript $repo 'Save-TaskCommit.ps1' @('-BatchId', 'batch-2026-01-01-drift', '-Task', 'login', '-Files', 'feat.txt', '-Message', 'feat: x', '-Scope', '.', '-WorktreeArea', $area)) 0 'commit falhou'

    # edicao cruzada simulada na ARVORE PRINCIPAL (vetor comprovado no drill 2)
    Set-Content -LiteralPath (Join-Path $repo 'probe-na-main.txt') -Value 'escrita inesperada na arvore principal' -Encoding UTF8
    $intBefore = (Invoke-TestGit -Repo $repo -GitArgs @('rev-parse', 'int/batch-2026-01-01-drift')).Text.Trim()

    $res = Invoke-KitScript $repo 'Merge-TaskBranch.ps1' @('-BatchId', 'batch-2026-01-01-drift', '-Task', 'login', '-WorktreeArea', $area)
    Assert-True ($res.Code -ne 0) 'merge com alteracao nova na arvore principal deveria ser recusado'
    Assert-True ($res.Text -match 'INESPERADAS') 'mensagem deveria declarar alteracoes inesperadas'
    Assert-True ($res.Text -match 'probe-na-main') 'mensagem deveria listar o arquivo'
    Assert-True ($res.Text -match 'RECUSADA') 'mensagem deveria declarar recusa'
    Assert-Equal ((Invoke-TestGit -Repo $repo -GitArgs @('rev-parse', 'int/batch-2026-01-01-drift')).Text.Trim()) $intBefore 'int nao deveria mudar'
    Assert-False (Test-KitAncestor -MainRoot $repo -Branch 'task/batch-2026-01-01-drift/login' -Ancestor 'int/batch-2026-01-01-drift') 'task nao deveria ter virado ancestral'
    Assert-True (Test-Path -LiteralPath (Join-Path $repo 'probe-na-main.txt')) 'a recusa nao deveria descartar a alteracao'

    # O parametro de bypass nao existe: excecoes seguem procedimento administrativo.
    $res2 = Invoke-KitScript $repo 'Merge-TaskBranch.ps1' @('-BatchId', 'batch-2026-01-01-drift', '-Task', 'login', '-WorktreeArea', $area, '-IgnoreMainTreeDrift')
    Assert-True ($res2.Code -ne 0) 'parametro de bypass deveria ser recusado'
    Assert-False (Test-KitAncestor -MainRoot $repo -Branch 'task/batch-2026-01-01-drift/login' -Ancestor 'int/batch-2026-01-01-drift') 'parametro de bypass nao deveria integrar task'
    Assert-True (Test-Path -LiteralPath (Join-Path $repo 'probe-na-main.txt')) 'a recusa nao deveria descartar a alteracao'

    # lote legado (iniciado antes da revisao, sem baseline) -> nota informativa, merge segue
    $repo2 = New-TestRepo 't23b'
    $area2 = Join-Path $script:AreaBase 't23b'
    Assert-Exit (Invoke-KitScript $repo2 'Initialize-Batch.ps1' @('-BatchId', 'batch-2026-01-01-legado', '-Tasks', 'login', '-WorktreeArea', $area2, '-ConfirmPersonasAvailable')) 0 'inicializacao legado falhou'
    $wt2 = Join-Path $area2 'batch-2026-01-01-legado-login'
    Set-Content -LiteralPath (Join-Path $wt2 'feat2.txt') -Value 'y' -Encoding UTF8
    Assert-Exit (Invoke-KitScript $repo2 'Save-TaskCommit.ps1' @('-BatchId', 'batch-2026-01-01-legado', '-Task', 'login', '-Files', 'feat2.txt', '-Message', 'feat: y', '-Scope', '.', '-WorktreeArea', $area2)) 0 'commit legado falhou'
    Remove-Item -LiteralPath (Join-Path $area2 'batch-2026-01-01-legado.main-baseline.json') -Force
    $res3 = Invoke-KitScript $repo2 'Merge-TaskBranch.ps1' @('-BatchId', 'batch-2026-01-01-legado', '-Task', 'login', '-WorktreeArea', $area2)
    Assert-Exit $res3 0 'merge legado deveria seguir com nota'
    Assert-True ($res3.Text -match 'arvore principal ausente') 'nota de baseline ausente esperada'
    Assert-True (Test-KitAncestor -MainRoot $repo2 -Branch 'task/batch-2026-01-01-legado/login' -Ancestor 'int/batch-2026-01-01-legado') 'task legado deveria ser ancestral'
}

# ----------------------------------------------------------------------------
# T24 status/recuperacao relatam drift e pre-voos de retomada
# ----------------------------------------------------------------------------
It 'T24 Get-BatchStatus e Recover-Batch relatam drift da arvore principal e pre-voos de retomada' {
    $repo = New-TestRepo 't24'
    $area = Join-Path $script:AreaBase 't24'
    Assert-Exit (Invoke-KitScript $repo 'Initialize-Batch.ps1' @('-BatchId', 'batch-2026-01-01-st', '-Tasks', 'login', '-WorktreeArea', $area, '-ConfirmPersonasAvailable')) 0 'inicializacao falhou'
    $wt = Join-Path $area 'batch-2026-01-01-st-login'
    Set-Content -LiteralPath (Join-Path $wt 'feat.txt') -Value 'x' -Encoding UTF8
    Assert-Exit (Invoke-KitScript $repo 'Save-TaskCommit.ps1' @('-BatchId', 'batch-2026-01-01-st', '-Task', 'login', '-Files', 'feat.txt', '-Message', 'feat: x', '-Scope', '.', '-WorktreeArea', $area)) 0 'commit falhou'

    # sem drift: zero novas desde o inicio
    $st = Invoke-KitScript $repo 'Get-BatchStatus.ps1' @('-BatchId', 'batch-2026-01-01-st', '-WorktreeArea', $area)
    Assert-Exit $st 0 'status falhou'
    Assert-True ($st.Text -match 'baseline com 0 alteracao') 'status deveria relatar baseline sem pre-existentes'
    Assert-True ($st.Text -match 'nova\(s\) desde o inicio do lote: 0') 'status deveria relatar zero novas'

    # drift na arvore principal -> contabilizado e listado
    Set-Content -LiteralPath (Join-Path $repo 'drift-status.txt') -Value 'novo' -Encoding UTF8
    $st2 = Invoke-KitScript $repo 'Get-BatchStatus.ps1' @('-BatchId', 'batch-2026-01-01-st', '-WorktreeArea', $area)
    Assert-True ($st2.Text -match 'nova\(s\) desde o inicio do lote: 1') 'status deveria relatar uma nova'
    Assert-True ($st2.Text -match 'drift-status\.txt') 'status deveria listar o arquivo novo'

    $rec = Invoke-KitScript $repo 'Recover-Batch.ps1' @('-BatchId', 'batch-2026-01-01-st', '-WorktreeArea', $area)
    Assert-Exit $rec 0 'recover falhou'
    Assert-True ($rec.Text -match '1 alteracao\(oes\) NOVA\(S\)') 'recover deveria relatar a alteracao nova'
    Assert-True ($rec.Text -match 'PRE-VOO DE RETOMADA') 'recover deveria lembrar o pre-voos de retomada'
    Assert-True ($rec.Text -match 'NAO substitua persona') 'recover deveria proibir substituicao silenciosa'
}

# ----------------------------------------------------------------------------
# T25 matriz de autonomia operacional (ADR-002 rev. 4)
# ----------------------------------------------------------------------------
It 'T25 Matriz de autonomia: allowlists de rotina presentes, destrutivos negados apos os allows, catch-all ask' {
    $root = $script:TemplateRoot
    $cfg = ConvertFrom-KitJsonc -Path (Join-Path $root 'opencode.jsonc')

    # Autonomia: git rotineiro, PowerShell de arquivos, pilha de desenvolvimento,
    # consultas locais ao OpenCode e rede de consulta.
    $autoGit = @('git add *', 'git commit *', 'git branch *', 'git switch *', 'git checkout *', 'git stash list *')
    $autoPs = @('Get-ChildItem *', 'Get-Content *', 'Get-Item *', 'Test-Path *', 'Select-String *',
        'Copy-Item *', 'Move-Item *', 'New-Item *', 'Remove-Item *', 'Rename-Item *',
        'Measure-Object *', 'Sort-Object *', 'Where-Object *', 'ForEach-Object *',
        'Select-Object *', 'Compare-Object *', 'Group-Object *', 'Format-Table *',
        'Format-List *', 'Get-Date *')
    $autoDev = @('node *', 'npm *', 'npx *', 'pnpm *', 'yarn *', 'python *', 'pip *', 'pytest *',
        'ruff *', 'dotnet *', 'cargo *', 'go *', 'deno *', 'bun *', 'make *')
    $autoOc = @('opencode models *', 'opencode stats *')
    foreach ($r in ($autoGit + $autoPs + $autoDev + $autoOc)) {
        Assert-True (@($cfg.permissions | Where-Object { $_.action -eq 'shell' -and $_.resource -eq $r -and $_.effect -eq 'allow' }).Count -eq 1) "allow de '$r' ausente"
    }
    foreach ($a in @('webfetch', 'websearch')) {
        Assert-True (@($cfg.permissions | Where-Object { $_.action -eq $a -and $_.resource -eq '*' -and $_.effect -eq 'allow' }).Count -eq 1) "allow de '$a' ausente"
    }

    # Consultas locais RESTRITAS (revisao de aprovacao 2026-12-07): apenas
    # leituras de fallback/recuperacao e switchModel - nada de 'opencode api *'.
    Assert-True (@($cfg.permissions | Where-Object { $_.action -eq 'shell' -and $_.resource -eq 'opencode api *' -and $_.effect -eq 'allow' }).Count -eq 0) "'opencode api *' amplo deveria ser restrito"
    $apiGet = @(
        'opencode api get /api/experimental/usage/limits*', 'opencode api get "/api/experimental/usage/limits*',
        'opencode api get /api/model*', 'opencode api get "/api/model*',
        'opencode api get /api/session*', 'opencode api get "/api/session*',
        'opencode api get /api/agent*', 'opencode api get "/api/agent*')
    foreach ($r in $apiGet) {
        Assert-True (@($cfg.permissions | Where-Object { $_.action -eq 'shell' -and $_.resource -eq $r -and $_.effect -eq 'allow' }).Count -eq 1) "allow de '$r' ausente"
    }
    # O runtime trata texto de comando shell como case-sensitive; o PowerShell
    # -eq nao. Usar -ceq aqui para validar cada variante (POST/post) isolada.
    foreach ($r in @('opencode api POST /api/session/*/model*', 'opencode api post /api/session/*/model*')) {
        Assert-True (@($cfg.permissions | Where-Object { $_.action -ceq 'shell' -and $_.resource -ceq $r -and $_.effect -ceq 'allow' }).Count -eq 1) "allow de switchModel ('$r') ausente"
    }

    # Proibidos sem pedido: destrutivos e mudanca de checkout para a main.
    $denyGit = @('git clean *', 'git reset --hard *', 'git restore *', 'git checkout -- *',
        'git stash drop *', 'git stash clear*', 'git branch -D *', 'git switch main*', 'git checkout main*')
    foreach ($r in $denyGit) {
        Assert-True (@($cfg.permissions | Where-Object { $_.action -eq 'shell' -and $_.resource -eq $r -and $_.effect -eq 'deny' }).Count -eq 1) "deny de '$r' ausente"
    }

    # Ordem critica (ultima regra que casa vence): deny DEPOIS do allow amplo.
    $rules = @($cfg.permissions)
    $indexOf = {
        param($action, $resource, $effect)
        for ($i = 0; $i -lt $rules.Count; $i++) {
            if ($rules[$i].action -eq $action -and $rules[$i].resource -eq $resource -and $rules[$i].effect -eq $effect) { return $i }
        }
        return -1
    }
    foreach ($pair in @(@('git checkout *', 'git checkout -- *'), @('git branch *', 'git branch -D *'), @('git switch *', 'git switch main*'))) {
        $a = & $indexOf 'shell' $pair[0] 'allow'
        $d = & $indexOf 'shell' $pair[1] 'deny'
        Assert-True ($a -ge 0 -and $d -gt $a) "deny de '$($pair[1])' deveria vir apos o allow de '$($pair[0])'"
    }

    # Exclusao destrutiva por shell negada APOS o allow de Remove-Item;
    # credenciais por cmdlets de leitura negadas (revisao de aprovacao 2026-12-07).
    foreach ($pair in @(@('Remove-Item *', 'Remove-Item *:\*'), @('Remove-Item *', 'Remove-Item *-Force*'), @('Remove-Item *', 'Remove-Item *\\*'),
            @('Get-Content *', 'Get-Content *.env*'), @('Get-Content *', 'Get-Content *auth.json*'),
            @('Select-String *', 'Select-String *.env*'), @('Select-String *', 'Select-String *secret*'))) {
        $a = & $indexOf 'shell' $pair[0] 'allow'
        $d = & $indexOf 'shell' $pair[1] 'deny'
        Assert-True ($a -ge 0 -and $d -gt $a) "deny de '$($pair[1])' ausente ou antes do allow de '$($pair[0])'"
    }

    # Retorno a main: deny global para agentes de execucao; o PERFIL do
    # orquestrador re-permite (procedimento administrativo; o merge em si
    # segue em ask - aprovacao nativa por operacao). (Revisao 2026-12-07.)
    $orchProfile = [System.IO.File]::ReadAllText((Join-Path $root '.opencode\agents\orchestrator.md'))
    foreach ($res in @('git switch main*', 'git checkout main*')) {
        Assert-True ($orchProfile -match [regex]::Escape('resource: "' + $res + '"')) "perfil do orquestrador sem re-permissao de '$res'"
    }

    # Integracao/worktree direto NAO sao allowlistados: o kit e o caminho autonomo.
    foreach ($r in @('git merge *', 'git merge', 'git worktree add *', 'git worktree remove *')) {
        Assert-True (@($cfg.permissions | Where-Object { $_.action -eq 'shell' -and $_.resource -eq $r -and $_.effect -eq 'allow' }).Count -eq 0) "'$r' nao deveria ser allow"
    }

    # Catch-all e externos continuam ask (nao e allow-all; fora do projeto pede).
    Assert-True (@($cfg.permissions | Where-Object { $_.action -eq '*' -and $_.resource -eq '*' -and $_.effect -eq 'ask' }).Count -eq 1) 'catch-all ask ausente'
    Assert-True (@($cfg.permissions | Where-Object { $_.action -eq 'external_directory' -and $_.resource -eq '*' -and $_.effect -eq 'ask' }).Count -eq 1) 'external_directory ask ausente'

    # Sintaxe do script de inicializacao (fica em tools\, fora do kit do T15).
    $start = Join-Path $root 'tools\Start-OpenCode.ps1'
    Assert-True (Test-Path -LiteralPath $start) 'tools/Start-OpenCode.ps1 ausente'
    $tokens = $null; $errors = $null
    [void][System.Management.Automation.Language.Parser]::ParseFile($start, [ref]$tokens, [ref]$errors)
    Assert-Equal @($errors).Count 0 'erro de sintaxe em Start-OpenCode.ps1'
}

# ----------------------------------------------------------------------------
# T26 personas dba e devops em todas as camadas (2026-12-07)
# ----------------------------------------------------------------------------
It 'T26 Personas dba/devops: canonicas, perfis nativos, codex, orquestrador, overlay, fallback e kit com onze personas' {
    $root = $script:TemplateRoot

    # Personas canonicas existem e o indice as lista.
    foreach ($n in @('dba', 'devops')) {
        Assert-True (Test-Path (Join-Path $root "docs\agents\$n.md")) "docs/agents/$n.md ausente"
        $idx = [System.IO.File]::ReadAllText((Join-Path $root 'docs\agents\README.md'))
        Assert-True ($idx -match "\[$n\]") "indice de personas sem $n"
    }

    # Perfis nativos OpenCode: subagent deny + edit allow + barreiras deny por perfil.
    foreach ($n in @('dba', 'devops')) {
        $t = [System.IO.File]::ReadAllText((Join-Path $root ".opencode\agents\$n.md"))
        Assert-True ($t -match '(?s)action: subagent.*?effect: deny') "$n sem deny de subagent"
        $editIdx = $t.IndexOf('action: edit')
        Assert-True ($editIdx -ge 0) "$n sem regra de edicao"
        $allowIdx = $t.IndexOf('resource: "*"', $editIdx)
        Assert-True ($allowIdx -gt $editIdx) "$n sem allow generico de edicao"
        foreach ($res in @('opencode.jsonc', '.gitignore', '.opencode/agents/*', '.opencode/commands/*', '.opencode/opencode.jsonc', '.opencode/opencode.local.*', '.codex/*', 'tools/batch/*')) {
            $needle = 'resource: "' + $res + '"'
            $idx2 = $t.IndexOf($needle)
            Assert-True ($idx2 -gt $allowIdx) "${n}: deny de '$res' ausente ou antes do allow generico"
        }
    }

    # Perfis Codex existem.
    foreach ($n in @('dba', 'devops')) {
        Assert-True (Test-Path (Join-Path $root ".codex\agents\$n.toml")) ".codex/agents/$n.toml ausente"
    }

    # Orquestrador delega as novas personas (allows de subagent).
    $orch = [System.IO.File]::ReadAllText((Join-Path $root '.opencode\agents\orchestrator.md'))
    foreach ($n in @('dba', 'devops')) {
        Assert-True ($orch -match [regex]::Escape("resource: $n") ) "orquestrador sem allow de subagent para $n"
    }

    # Overlay real e exemplo versionavel cobrem as onze personas.
    $models = Test-KitModelsOverlay -Path (Join-Path $root '.opencode\opencode.jsonc')
    Assert-Equal $models.Count 11 'overlay real deveria mapear as onze personas'
    foreach ($n in @('dba', 'devops')) {
        Assert-True ($models.ContainsKey($n)) "overlay real sem $n"
    }
    $ex = [System.IO.File]::ReadAllText((Join-Path $root '.opencode\opencode.models.example.jsonc'))
    foreach ($n in @('dba', 'devops')) {
        Assert-True ($ex -match [regex]::Escape('"' + $n + '"')) "example sem $n"
    }

    # Matriz de fallback contempla dba e devops.
    $fb = [System.IO.File]::ReadAllText((Join-Path $root 'docs\workflow\MODEL_FALLBACK.md'))
    foreach ($n in @('dba', 'devops')) {
        Assert-True ($fb -match ('\|\s*' + $n + '\s*\|')) "tabela de fallback sem $n"
    }

    # Docker local liberado para devops; remoto/destrutivo em ask.
    $cfg = ConvertFrom-KitJsonc -Path (Join-Path $root 'opencode.jsonc')
    $dockerAllow = @('docker ps*', 'docker images*', 'docker logs *', 'docker build *',
        'docker exec *', 'docker compose up *', 'docker compose ps*', 'docker compose logs *',
        'docker compose build *', 'docker compose config *', 'docker compose down')
    foreach ($r in $dockerAllow) {
        Assert-True (@($cfg.permissions | Where-Object { $_.action -eq 'shell' -and $_.resource -eq $r -and $_.effect -eq 'allow' }).Count -eq 1) "allow de '$r' ausente"
    }
    foreach ($r in @('docker system prune*', 'docker rm *', 'terraform *', 'kubectl *', 'aws *', 'az *', 'gcloud *')) {
        Assert-True (@($cfg.permissions | Where-Object { $_.action -eq 'shell' -and $_.resource -eq $r -and $_.effect -eq 'allow' }).Count -eq 0) "'$r' nao deveria ser allow (remoto/destrutivo)"
    }
}

# ----------------------------------------------------------------------------
# T27 skills: existencia, frontmatter, descoberta e associacao as personas
# ----------------------------------------------------------------------------
It 'T27 Skills: seis SKILL.md existentes com frontmatter valido; personas e Codex referenciam; onze personas preservadas' {
    $root = $script:TemplateRoot

    # 1. Existencia das seis skills com frontmatter (name + description).
    $skills = @(
        @{ id = 'requirements-engineering'; persona = 'systems_analyst' },
        @{ id = 'domain-analysis';          persona = 'systems_analyst' },
        @{ id = 'architecture-review';      persona = 'tech_lead' },
        @{ id = 'adr-management';           persona = 'tech_lead' },
        @{ id = 'threat-modeling';          persona = 'tech_lead' },
        @{ id = 'playwright-qa';            persona = 'qa' }
    )
    foreach ($s in $skills) {
        $p = Join-Path $root ".opencode\skills\$($s.id)\SKILL.md"
        Assert-True (Test-Path -LiteralPath $p) "skill $($s.id) ausente em .opencode/skills/"
        $t = [System.IO.File]::ReadAllText($p)
        Assert-True ($t -match '(?s)^---.*?name:\s*.+') "skill $($s.id) sem frontmatter name"
        Assert-True ($t -match '(?s)^---.*?description:\s*.+') "skill $($s.id) sem frontmatter description"
    }

    # 2. Personas canonicas referenciam as skills.
    $saDoc = [System.IO.File]::ReadAllText((Join-Path $root 'docs\agents\systems_analyst.md'))
    Assert-True ($saDoc -match 'requirements-engineering') 'systems_analyst canônica sem referencia a requirements-engineering'
    Assert-True ($saDoc -match 'domain-analysis') 'systems_analyst canônica sem referencia a domain-analysis'
    $tlDoc = [System.IO.File]::ReadAllText((Join-Path $root 'docs\agents\tech_lead.md'))
    foreach ($sk in @('architecture-review', 'adr-management', 'threat-modeling')) {
        Assert-True ($tlDoc -match $sk) "tech_lead canônica sem referencia a $sk"
    }
    $qaDoc = [System.IO.File]::ReadAllText((Join-Path $root 'docs\agents\qa.md'))
    Assert-True ($qaDoc -match 'playwright-qa') 'qa canônica sem referencia a playwright-qa'
    Assert-True ($qaDoc -match 'LIGHT') 'qa canônica sem modo LIGHT'
    Assert-True ($qaDoc -match 'DEFAULT') 'qa canônica sem modo DEFAULT'
    Assert-True ($qaDoc -match 'HIGH') 'qa canônica sem modo HIGH'

    # 3. Perfis OpenCode referenciam as skills no system prompt.
    $saProfile = [System.IO.File]::ReadAllText((Join-Path $root '.opencode\agents\systems_analyst.md'))
    Assert-True ($saProfile -match 'requirements-engineering') 'perfil OpenCode systems_analyst sem skill'
    Assert-True ($saProfile -match 'domain-analysis') 'perfil OpenCode systems_analyst sem domain-analysis'
    $tlProfile = [System.IO.File]::ReadAllText((Join-Path $root '.opencode\agents\tech_lead.md'))
    foreach ($sk in @('architecture-review', 'adr-management', 'threat-modeling')) {
        Assert-True ($tlProfile -match $sk) "perfil OpenCode tech_lead sem $sk"
    }
    $qaProfile = [System.IO.File]::ReadAllText((Join-Path $root '.opencode\agents\qa.md'))
    Assert-True ($qaProfile -match 'playwright-qa') 'perfil OpenCode qa sem playwright-qa'

    # 4. Perfis Codex referenciam as skills.
    $saCodex = [System.IO.File]::ReadAllText((Join-Path $root '.codex\agents\systems_analyst.toml'))
    Assert-True ($saCodex -match 'requirements-engineering') 'Codex systems_analyst sem skill'
    $tlCodex = [System.IO.File]::ReadAllText((Join-Path $root '.codex\agents\tech_lead.toml'))
    foreach ($sk in @('architecture-review', 'adr-management', 'threat-modeling')) {
        Assert-True ($tlCodex -match $sk) "Codex tech_lead sem $sk"
    }
    $qaCodex = [System.IO.File]::ReadAllText((Join-Path $root '.codex\agents\qa.toml'))
    Assert-True ($qaCodex -match 'playwright-qa') 'Codex qa sem playwright-qa'

    # 5. Comando review menciona qa_mode.
    $review = [System.IO.File]::ReadAllText((Join-Path $root '.opencode\commands\review.md'))
    Assert-True ($review -match 'qa_mode') 'comando review sem qa_mode'
    Assert-True ($review -match 'playwright-qa') 'comando review sem playwright-qa'

    # 6. Orquestrador menciona qa_mode na delegacao de QA.
    $orchProfile = [System.IO.File]::ReadAllText((Join-Path $root '.opencode\agents\orchestrator.md'))
    Assert-True ($orchProfile -match 'qa_mode') 'perfil orquestrador sem qa_mode na delegacao de QA'

    # 7. Nenhuma persona nova: exatamente 11 perfis OpenCode.
    $agentFiles = @(Get-ChildItem (Join-Path $root '.opencode\agents') -Filter '*.md' -File)
    Assert-Equal $agentFiles.Count 11 'deveriam existir exatamente 11 perfis (nenhuma persona nova)'

    # 8. Overlay continua com 11 personas (preservado).
    $models = Test-KitModelsOverlay -Path (Join-Path $root '.opencode\opencode.jsonc')
    Assert-Equal $models.Count 11 'overlay deveria manter 11 personas'
}

# ----------------------------------------------------------------------------
# T28 playwright-qa: modos, governanca, controle de consumo e relatorio
# ----------------------------------------------------------------------------
It 'T28 Playwright QA: tres modos com DEFAULT padrao, sem rebaixamento, deteccao de Playwright, relatorio obrigatorio e controle de consumo' {
    $root = $script:TemplateRoot
    $skill = [System.IO.File]::ReadAllText((Join-Path $root '.opencode\skills\playwright-qa\SKILL.md'))

    # Tres modos definidos.
    Assert-True ($skill -match '\*\*LIGHT\*\*') 'skill playwright-qa sem modo LIGHT'
    Assert-True ($skill -match '\*\*DEFAULT\*\*') 'skill playwright-qa sem modo DEFAULT'
    Assert-True ($skill -match '\*\*HIGH\*\*') 'skill playwright-qa sem modo HIGH'

    # DEFAULT como padrao quando nao especificado.
    Assert-True ($skill -match 'DEFAULT is used when no mode is specified') 'DEFAULT nao e o padrao'
    Assert-True ($skill -match 'qa_mode=light') 'sintaxe qa_mode=light ausente'
    Assert-True ($skill -match 'qa_mode=default') 'sintaxe qa_mode=default ausente'
    Assert-True ($skill -match 'qa_mode=high') 'sintaxe qa_mode=high ausente'

    # Precedencia do modo explicito do usuario.
    Assert-True ($skill -match 'precedence') 'precedencia do modo do usuario ausente'

    # Proibicao de rebaixamento silencioso.
    Assert-True ($skill -match 'cannot silently downgrade') 'rebaixamento silencioso nao proibido'

    # Recomendacao de elevacao (HIGH) com justificativa.
    Assert-True ($skill -match 'can recommend upgrading') 'QA sem capacidade de recomendar elevacao'
    Assert-True ($skill -match 'orchestrator can recommend HIGH') 'orquestrador sem capacidade de recomendar HIGH'

    # LIGHT: sem Playwright.
    Assert-True ($skill -match 'LIGHT.*never invoke Playwright') 'LIGHT deveria proibir Playwright'
    Assert-True ($skill -match 'not validated in a browser') 'LIGHT deveria declarar ausencia de validacao no navegador'

    # DEFAULT: happy path (fluxos principais).
    Assert-True ($skill -match 'happy path') 'DEFAULT deveria focar em happy path'
    Assert-True ($skill -match 'main flows') 'DEFAULT deveria limitar a fluxos principais'

    # HIGH: cobertura aprofundada mas proporcional.
    Assert-True ($skill -match 'comprehensive') 'HIGH deveria ser comprehensivo'
    Assert-True ($skill -match 'proportional') 'HIGH deveria ser proporcional ao risco'

    # Deteccao de Playwright.
    Assert-True ($skill -match 'Detection') 'secao de deteccao de Playwright ausente'
    Assert-True ($skill -match 'npx playwright --version') 'deteccao via npx ausente'
    Assert-True ($skill -match 'not configured') 'tratamento de Playwright ausente'
    Assert-True ($skill -match 'not modify package.json') 'proibicao de modificar package.json ausente'
    Assert-True ($skill -match 'not install') 'proibicao de instalar sem verificar ausente'

    # Controle de consumo.
    Assert-True ($skill -match 'Limit recovery attempts') 'limite de tentativas ausente'
    Assert-True ($skill -match 'structural blocker') 'interrupcao por bloqueio estrutural ausente'
    Assert-True ($skill -match 'not executed') 'registro de testes nao executados ausente'

    # Relatorio obrigatorio.
    Assert-True ($skill -match 'Mandatory Report') 'relatorio obrigatorio ausente'
    Assert-True ($skill -match 'Mode used') 'relatorio sem campo mode'
    Assert-True ($skill -match 'Selection reason') 'relatorio sem campo selection reason'
    Assert-True ($skill -match 'Change validated') 'relatorio sem campo scope'
    Assert-True ($skill -match 'Executed') 'relatorio sem campo tests executed'
    Assert-True ($skill -match 'Flows tested') 'relatorio sem campo playwright flows'
    Assert-True ($skill -match 'Findings') 'relatorio sem campo findings'
    Assert-True ($skill -match 'Risks') 'relatorio sem campo risks'
    Assert-True ($skill -match 'Approved.*Approved with reservations.*Rejected') 'relatorio sem conclusao tri-estado'
    Assert-True ($skill -match 'Never.*claim the UI was validated') 'proibicao de afirmar validacao inexistente'
}

# ----------------------------------------------------------------------------
# Resumo
# ----------------------------------------------------------------------------
Write-Host ""
Write-Host "=== Resumo: PASSOS=$script:PassCount FALHAS=$script:FailCount ===" -ForegroundColor Cyan
if ($script:FailCount -gt 0) {
    Write-Host "Casos com falha:" -ForegroundColor Red
    foreach ($c in $script:FailedCases) { Write-Host "  - $c" }
}

$keep = $KeepTemp -or ($script:FailCount -gt 0)
if ($keep) {
    Write-Host "Temporarios PRESERVADOS para inspecao: $script:TempBase" -ForegroundColor Yellow
}
else {
    try { Remove-Item -LiteralPath $script:TempBase -Recurse -Force -ErrorAction Stop } catch {
        Write-Warning "Nao foi possivel limpar temporarios: $($_.Exception.Message)"
    }
    Write-Host "Temporarios removidos: $script:TempBase"
}

if ($script:FailCount -gt 0) { exit 1 }
exit 0
