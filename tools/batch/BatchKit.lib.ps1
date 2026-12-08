#requires -Version 5.1
<#
BatchKit.lib.ps1 - funcoes compartilhadas do kit de lotes (tools/batch).
Runbook canonico: docs/workflow/GIT_WORKTREES.md. Decisao: ADR-001.

Este kit e mecanismo de apoio e validacao; nao e sandbox. O runtime e o sistema
operacional permanecem capazes de contorna-lo. Nenhuma funcao aqui executa
comandos recebidos como strings arbitrarias: todos os comandos git sao
invocados com arrays de argumentos validados.
#>

Set-StrictMode -Version Latest

$script:KitDefaultAgents = @(
    'orchestrator', 'systems_analyst', 'tech_lead', 'explorer', 'developer',
    'backend_developer', 'frontend_developer', 'dba', 'devops', 'qa', 'integrator'
)

# ----------------------------------------------------------------------------
# Execucao de git com tratamento de codigo de saida
# ----------------------------------------------------------------------------

function Invoke-KitGit {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][ValidateNotNullOrEmpty()][string]$RepoDir,
        [Parameter(Mandatory = $true)][string[]]$GitArgs,
        [switch]$AllowFailure
    )
    # PS 5.1: com ErrorActionPreference=Stop, stderr de comandos nativos
    # redirecionado via 2>&1 vira erro terminante. Guardar EAP durante a
    # chamada nativa e capturar codigo de saida real.
    $prevEap = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    $output = $null
    try {
        $output = & git -C $RepoDir @GitArgs 2>&1
    }
    finally {
        $ErrorActionPreference = $prevEap
    }
    $code = $LASTEXITCODE
    if ($code -ne 0 -and -not $AllowFailure) {
        $msg = ($output | Out-String).Trim()
        throw "Comando git falhou (codigo de saida $code): git $($GitArgs -join ' ') [em '$RepoDir']. $msg"
    }
    return @{ Code = $code; Text = ($output | Out-String) }
}

# ----------------------------------------------------------------------------
# Descoberta segura da raiz do projeto (checkout principal)
# ----------------------------------------------------------------------------

function Resolve-KitMainRoot {
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string]$ScriptDir)

    if (-not (Test-Path -LiteralPath $ScriptDir)) {
        throw "Diretorio do script inexistente: '$ScriptDir'."
    }
    $topResult = Invoke-KitGit -RepoDir $ScriptDir -GitArgs @('rev-parse', '--show-toplevel')
    $top = $topResult.Text.Trim()
    $commonResult = Invoke-KitGit -RepoDir $top -GitArgs @('rev-parse', '--path-format=absolute', '--git-common-dir')
    $commonDir = $commonResult.Text.Trim()
    if (-not $commonDir.EndsWith('\.git') -and -not $commonDir.EndsWith('/.git')) {
        throw "Nao foi possivel determinar o checkout principal a partir de '$top' (git-common-dir inesperado: '$commonDir'). Repositorios bare nao sao suportados."
    }
    $mainRoot = (Split-Path -Parent $commonDir)
    if (-not (Test-Path -LiteralPath (Join-Path $mainRoot '.git'))) {
        throw "Checkout principal nao encontrado ou sem '.git': '$mainRoot'."
    }
    # Confirma identidade: o checkout principal deve estar registrado no mesmo repositorio.
    $listResult = Invoke-KitGit -RepoDir $mainRoot -GitArgs @('worktree', 'list', '--porcelain')
    $mainNorm = ($mainRoot -replace '/', '\')
    $found = $false
    foreach ($line in ($listResult.Text -split "`r?`n")) {
        if ($line.StartsWith('worktree ')) {
            $p = ($line.Substring(9).Trim() -replace '/', '\')
            if ([string]::Equals($p, $mainNorm, [System.StringComparison]::OrdinalIgnoreCase)) { $found = $true; break }
        }
    }
    if (-not $found) {
        throw "Identidade do repositorio nao confirmada: '$mainRoot' nao esta registrado como worktree do repositorio de '$ScriptDir'."
    }
    return $mainRoot
}

function Get-KitProjectIdentifier {
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string]$MainRoot)

    $name = Split-Path -Leaf $MainRoot
    $slug = ($name -replace '[^A-Za-z0-9]+', '-').Trim('-').ToLowerInvariant()
    if ([string]::IsNullOrWhiteSpace($slug)) { $slug = 'projeto' }
    $sha256 = [System.Security.Cryptography.SHA256]::Create()
    try {
        $bytes = $sha256.ComputeHash([System.Text.Encoding]::UTF8.GetBytes($MainRoot.ToLowerInvariant()))
    }
    finally { $sha256.Dispose() }
    $hex = New-Object System.Text.StringBuilder
    foreach ($b in $bytes) { [void]$hex.Append($b.ToString('x2')) }
    # Sufixo derivado do caminho do checkout: unicidade entre projetos, inclusive com mesmo nome.
    return ('{0}-{1}' -f $slug, $hex.ToString().Substring(0, 6))
}

function Get-KitDefaultWorktreeArea {
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string]$MainRoot)

    $id = Get-KitProjectIdentifier -MainRoot $MainRoot
    return (Join-Path (Join-Path $HOME 'opencode-worktrees') $id)
}

# ----------------------------------------------------------------------------
# Validacao de identificadores (prevencao de colisoes e caminhos inesperados)
# ----------------------------------------------------------------------------

function Test-KitBatchId {
    [CmdletBinding()]
    param([AllowEmptyString()][string]$Value)

    if ([string]::IsNullOrEmpty($Value)) { return $false }
    if ($Value.Length -gt 60) { return $false }
    # -cnotmatch: operadores -match do PowerShell sao case-insensitive por padrao;
    # identificadores exigem minusculas estritas.
    if ($Value -cnotmatch '^batch-[0-9]{4}-[0-9]{2}-[0-9]{2}-([a-z0-9]+(-[a-z0-9]+)*)$') { return $false }
    $datePart = $Value.Substring(6, 10)
    $parsed = New-Object DateTime
    if (-not [DateTime]::TryParseExact($datePart, 'yyyy-MM-dd', [System.Globalization.CultureInfo]::InvariantCulture, [System.Globalization.DateTimeStyles]::None, [ref]$parsed)) { return $false }
    return $true
}

function Test-KitTaskSlug {
    [CmdletBinding()]
    param([AllowEmptyString()][string]$Value)

    if ([string]::IsNullOrEmpty($Value)) { return $false }
    if ($Value.Length -gt 30) { return $false }
    if ($Value -eq 'int') { return $false }
    # -cnotmatch: minusculas estritas (operadores -match sao case-insensitive).
    if ($Value -cnotmatch '^[a-z0-9]+(-[a-z0-9]+)*$') { return $false }
    return $true
}

function Assert-KitBatchId {
    [CmdletBinding()]
    param([AllowEmptyString()][string]$BatchId)

    if (-not (Test-KitBatchId -Value $BatchId)) {
        throw "Identificador de lote invalido: '$BatchId'. Use batch-AAAA-MM-DD-slug (data real, minusculas, digitos e hifens; sem espacos, acentos, pontos, barras ou '..')."
    }
}

function Assert-KitTaskSlugs {
    [CmdletBinding()]
    param([string[]]$Tasks)

    if ($null -eq $Tasks -or $Tasks.Count -eq 0) { throw "Informe ao menos uma tarefa (-Tasks)." }
    $seen = @{}
    foreach ($t in $Tasks) {
        if ($t -eq 'int') { throw "Slug de tarefa reservado: 'int' (usado pelo worktree de integracao)." }
        if (-not (Test-KitTaskSlug -Value $t)) { throw "Slug de tarefa invalido: '$t'. Use minusculas, digitos e hifens (max. 30), sem 'int'." }
        if ($seen.ContainsKey($t)) { throw "Tarefa duplicada: '$t'." }
        $seen[$t] = $true
    }
}

function Resolve-KitWorktreeArea {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string]$MainRoot,
        [AllowEmptyString()][string]$WorktreeArea
    )
    if ([string]::IsNullOrWhiteSpace($WorktreeArea)) {
        return (Get-KitDefaultWorktreeArea -MainRoot $MainRoot)
    }
    if (-not [System.IO.Path]::IsPathRooted($WorktreeArea)) {
        throw "WorktreeArea deve ser um caminho absoluto; recebido: '$WorktreeArea'."
    }
    return $WorktreeArea
}

function ConvertTo-KitList {
    # Normaliza listas recebidas por linha de comando: aceita 'a,b' (um token
    # via powershell -File) e @('a','b') (array em sessao), sem ambiguidade.
    [CmdletBinding()]
    param([object[]]$Value)

    if ($null -eq $Value) { return @() }
    $out = @()
    foreach ($v in $Value) {
        if ($null -eq $v) { continue }
        foreach ($part in ([string]$v -split ',')) {
            $p = $part.Trim()
            if ($p -ne '') { $out += $p }
        }
    }
    # Semantiça: chamadores envolvem com @(...) no ponto de uso.
    return @($out)
}

# ----------------------------------------------------------------------------
# Barreiras de seguranca do template (ADR-002)
#
# Arquivos que sustentam as proprias restricoes: permissoes do runtime, perfis
# de agente, kit validado e .gitignore. Em lotes comuns, implementadores nao os
# alteram: o runtime nega a edicao (deny global na raiz + denies por perfil
# apos o "edit * allow"), o Save-TaskCommit recusa incondicionalmente commits
# desses caminhos e o Merge-TaskBranch recusa a integracao de branches que os
# alteram. NAO existe escape em lote: mudanca de barreira e infraestrutura e
# segue procedimento administrativo separado (fora de lote, commits diretos
# sujeitos a aprovacao nativa por operacao, decisao registrada em ADR quando
# duravel, merge humano na main).
# Isto e validacao de processo, nao sandbox: escrita direta por shell com
# aprovacao humana, ferramentas externas ao runtime ou edicao fora do repositorio
# permanecem possiveis; a fronteira real continua sendo a permissao do runtime
# (global + por perfil) e a aprovacao humana.
# ----------------------------------------------------------------------------

$script:KitBarrierPrefixes = @(
    'opencode.jsonc',                # config raiz de permissoes do OpenCode
    '.gitignore',                    # mantem credenciais e locais fora do versionamento
    '.opencode/agents/',             # perfis e permissoes por persona (frontmatter)
    '.opencode/commands/',           # comandos de fluxo
    '.opencode/opencode.jsonc',      # overlay local de modelos
    '.opencode/opencode.local.json', # variantes locais do overlay
    '.opencode/opencode.local.jsonc',
    '.codex/config.toml',            # sandbox do adaptador Codex
    '.codex/agents/',                # perfis do adaptador Codex
    'tools/batch/'                   # este kit (barreiras de processo)
)

function Test-KitBarrierPath {
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][AllowEmptyString()][string]$RelPath)

    if ([string]::IsNullOrWhiteSpace($RelPath)) { return $false }
    $rel = ($RelPath -replace '\\', '/').Trim('/')
    if ($rel -eq '') { return $false }
    foreach ($p in $script:KitBarrierPrefixes) {
        if ($p.EndsWith('/')) {
            if ($rel.StartsWith($p, [System.StringComparison]::OrdinalIgnoreCase)) { return $true }
        }
        elseif ([string]::Equals($rel, $p, [System.StringComparison]::OrdinalIgnoreCase)) { return $true }
    }
    return $false
}

function Get-KitBarrierNames {
    return , @($script:KitBarrierPrefixes)
}

# ----------------------------------------------------------------------------
# Branches e estado
# ----------------------------------------------------------------------------

function Test-KitBranchExists {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string]$MainRoot,
        [Parameter(Mandatory = $true)][string]$Branch
    )
    $res = Invoke-KitGit -RepoDir $MainRoot -GitArgs @('rev-parse', '--verify', '--quiet', "refs/heads/$Branch") -AllowFailure
    return ($res.Code -eq 0)
}

function Test-KitAncestor {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string]$MainRoot,
        [Parameter(Mandatory = $true)][string]$Branch,
        [Parameter(Mandatory = $true)][string]$Ancestor
    )
    $res = Invoke-KitGit -RepoDir $MainRoot -GitArgs @('merge-base', '--is-ancestor', "refs/heads/$Branch", "refs/heads/$Ancestor") -AllowFailure
    if ($res.Code -eq 0) { return $true }
    if ($res.Code -eq 1) { return $false }
    throw "merge-base falhou inesperadamente (codigo $($res.Code)) comparando '$Branch' com '$Ancestor'."
}

function Get-KitCurrentBranch {
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string]$RepoDir)
    $res = Invoke-KitGit -RepoDir $RepoDir -GitArgs @('branch', '--show-current')
    return $res.Text.Trim()
}

function Get-KitStatusPorcelain {
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string]$RepoDir)
    $res = Invoke-KitGit -RepoDir $RepoDir -GitArgs @('status', '--porcelain')
    # ',@()' evita que o PowerShell desenrole arrays vazios para $null no chamador
    # (StrictMode reclamaria de .Count).
    return , @($res.Text -split "`r?`n" | Where-Object { $_ -ne '' })
}

function Get-KitWorktreeInventory {
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string]$MainRoot)

    $res = Invoke-KitGit -RepoDir $MainRoot -GitArgs @('worktree', 'list', '--porcelain')
    $items = @()
    $current = $null
    foreach ($line in ($res.Text -split "`r?`n")) {
        if ([string]::IsNullOrWhiteSpace($line)) {
            if ($null -ne $current) { $items += $current; $current = $null }
            continue
        }
        if ($line.StartsWith('worktree ')) {
            $current = New-Object PSObject -Property @{
                Path     = ($line.Substring(9).Trim() -replace '/', '\')
                Head     = ''
                Branch   = ''
                Bare     = $false
                Detached = $false
            }
            continue
        }
        if ($null -eq $current) { continue }
        if ($line.StartsWith('HEAD ')) { $current.Head = $line.Substring(5).Trim(); continue }
        if ($line.StartsWith('branch ')) { $current.Branch = $line.Substring(7).Trim(); continue }
        if ($line -eq 'bare') { $current.Bare = $true; continue }
        if ($line -eq 'detached') { $current.Detached = $true; continue }
    }
    if ($null -ne $current) { $items += $current }
    return , @($items)
}

function Get-KitTaskBranches {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string]$MainRoot,
        [Parameter(Mandatory = $true)][string]$BatchId
    )
    $res = Invoke-KitGit -RepoDir $MainRoot -GitArgs @('for-each-ref', '--format=%(refname:short)', "refs/heads/task/$BatchId/")
    return , @($res.Text -split "`r?`n" | Where-Object { $_ -ne '' })
}

# ----------------------------------------------------------------------------
# Overlay de modelos (JSONC): parse, validacao e replicacao
# ----------------------------------------------------------------------------

function Remove-KitJsoncComments {
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string]$Text)

    $sb = New-Object System.Text.StringBuilder
    $i = 0
    $n = $Text.Length
    $inString = $false
    while ($i -lt $n) {
        $c = $Text[$i]
        if ($inString) {
            [void]$sb.Append($c)
            if ($c -eq '\' -and (($i + 1) -lt $n)) {
                [void]$sb.Append($Text[$i + 1])
                $i += 2
                continue
            }
            if ($c -eq '"') { $inString = $false }
            $i++
            continue
        }
        if ($c -eq '"') { $inString = $true; [void]$sb.Append($c); $i++; continue }
        if ($c -eq '/' -and (($i + 1) -lt $n) -and $Text[$i + 1] -eq '/') {
            while ($i -lt $n -and $Text[$i] -ne "`n") { $i++ }
            continue
        }
        if ($c -eq '/' -and (($i + 1) -lt $n) -and $Text[$i + 1] -eq '*') {
            $i += 2
            while ((($i + 1) -lt $n) -and -not ($Text[$i] -eq '*' -and $Text[$i + 1] -eq '/')) { $i++ }
            $i += 2
            continue
        }
        [void]$sb.Append($c)
        $i++
    }
    return $sb.ToString()
}

function ConvertFrom-KitJsonc {
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string]$Path)

    if (-not (Test-Path -LiteralPath $Path)) { throw "Arquivo JSONC inexistente: '$Path'." }
    $text = [System.IO.File]::ReadAllText($Path)
    $stripped = Remove-KitJsoncComments -Text $text
    try {
        return ($stripped | ConvertFrom-Json)
    }
    catch {
        throw "Arquivo JSONC com sintaxe invalida: '$Path'. Detalhe: $($_.Exception.Message)"
    }
}

function Test-KitModelsOverlay {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [string[]]$RequiredAgents = $script:KitDefaultAgents,
        [string[]]$AllowedProviders = @('opencode-go')
    )

    if (-not (Test-Path -LiteralPath $Path)) {
        throw "Overlay de modelos ausente: '$Path'. Nao inicie o lote sem roteamento explicito de modelos; nenhuma persona pode cair em modelo default silenciosamente."
    }
    $config = ConvertFrom-KitJsonc -Path $Path
    if ($null -eq $config.agents) {
        throw "Overlay sem secao 'agents': '$Path'."
    }
    $models = @{}
    foreach ($agentProp in $config.agents.PSObject.Properties) {
        $agentName = $agentProp.Name
        $modelProp = $agentProp.Value.PSObject.Properties['model']
        if ($null -eq $modelProp -or [string]::IsNullOrWhiteSpace([string]$modelProp.Value)) {
            throw "Persona '$agentName' sem 'model' no overlay '$Path'."
        }
        $modelRef = [string]$modelProp.Value
        # IDs de modelo podem conter '/' (ex.: openrouter/openrouter/free) e '#variant'.
        if ($modelRef -cnotmatch '^([A-Za-z0-9._-]+)/([A-Za-z0-9._#/-]+)$') {
            throw "Modelo invalido para '$agentName' no overlay '$Path': '$modelRef' (esperado 'provedor/modelo')."
        }
        $provider = $Matches[1]
        $modelId = $Matches[2]
        if ($provider -eq 'opencode') {
            throw "Provedor 'opencode' (OpenCode Zen) nao autorizado para '$agentName' no overlay '$Path'."
        }
        if ($AllowedProviders -notcontains $provider) {
            throw "Provedor '$provider' nao autorizado para '$agentName' no overlay '$Path' (autorizados: $($AllowedProviders -join ', ')). Padrao: OpenCode Go; OpenRouter somente com modelos free e configuracao explicita."
        }
        if ($provider -eq 'openrouter' -and $modelId -notmatch '(?i)free') {
            throw "OpenRouter aceito somente com modelos free; '$modelRef' (persona '$agentName', overlay '$Path') nao parece free."
        }
        $models[$agentName] = $modelRef
    }
    foreach ($required in $RequiredAgents) {
        if (-not $models.ContainsKey($required)) {
            throw "Persona obrigatoria '$required' sem modelo no overlay '$Path'. Corrija o overlay antes de iniciar o lote; nao use modelo default silenciosamente."
        }
    }
    return $models
}

function Sync-KitOverlayToWorktree {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string]$MainRoot,
        [Parameter(Mandatory = $true)][string]$WorktreeDir,
        [string[]]$AllowedProviders = @('opencode-go')
    )

    $sourcePath = Join-Path $MainRoot '.opencode\opencode.jsonc'
    # Valida ANTES de copiar: lote com modelo ausente/nao autorizado e interrompido.
    Test-KitModelsOverlay -Path $sourcePath -AllowedProviders $AllowedProviders | Out-Null

    $targetDir = Join-Path $WorktreeDir '.opencode'
    if (-not (Test-Path -LiteralPath $targetDir)) {
        # Checkouts minimos podem nao ter '.opencode' versionado; o diretorio e
        # criado dentro do worktree e o overlay e ignorado pelo Git.
        New-Item -ItemType Directory -Path $targetDir -Force | Out-Null
    }
    $targetPath = Join-Path $targetDir 'opencode.jsonc'
    if (Test-Path -LiteralPath $targetPath) {
        $srcHash = (Get-FileHash -LiteralPath $sourcePath -Algorithm SHA256).Hash
        $dstHash = (Get-FileHash -LiteralPath $targetPath -Algorithm SHA256).Hash
        if ($srcHash -eq $dstHash) { return 'sincronizado (sem alteracao)' }
    }
    # Copia byte a byte somente o overlay de modelos; nunca credenciais ou outros locais.
    [System.IO.File]::WriteAllBytes($targetPath, [System.IO.File]::ReadAllBytes($sourcePath))
    return 'overlay replicado'
}

# ----------------------------------------------------------------------------
# Caminhos de worktree do lote
# ----------------------------------------------------------------------------

function Get-KitBatchPaths {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string]$Area,
        [Parameter(Mandatory = $true)][string]$BatchId,
        [string[]]$Tasks
    )
    $paths = @{ Integration = (Join-Path $Area "$BatchId-int") }
    $taskPaths = @{}
    foreach ($t in $Tasks) { $taskPaths[$t] = (Join-Path $Area "$BatchId-$t") }
    $paths.Tasks = $taskPaths
    return $paths
}

# ----------------------------------------------------------------------------
# Baseline da arvore principal e deteccao de alteracoes cruzadas (drill 2)
#
# O drill 2 (batch-2026-12-04-drill2, 2026-12-04/05) comprovou em runtime que
# NAO existe fronteira tecnica de escrita entre worktrees/arvore principal do
# MESMO projeto: as sondas de edicao cruzada foram PERMITIDAS sem pedido
# nativo. Estes auxiliares registram o estado da arvore principal no inicio do
# lote (baseline) e comparam o estado corrente, para que o kit DETECTE e
# RECUSE cedo alteracoes inesperadas - preservando-as para revisao humana,
# sem descartar nada. Sao controles de PROCESSO (detecccao): NAO estabelecem
# isolamento tecnico de escrita. Alteracoes pre-existentes do usuario sao
# registradas no baseline e NAO contam como alteracao indevida de agente;
# arquivos ignorados legitimos (overlays, caches, artefatos de build) nao
# aparecem no 'git status --porcelain' e nao geram falsos positivos.
# ----------------------------------------------------------------------------

function Save-KitMainBaseline {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string]$Area,
        [Parameter(Mandatory = $true)][string]$BatchId,
        [Parameter(Mandatory = $true)][string]$MainRoot
    )
    # Sem @() envolvendo a chamada: Get-KitStatusPorcelain retorna ,@(...) e
    # @(...) aninharia o array ([[...]] no JSON), corrompendo a contagem.
    $entries = Get-KitStatusPorcelain -RepoDir $MainRoot
    $payload = New-Object PSObject -Property @{
        batchId    = $BatchId
        mainRoot   = $MainRoot
        recordedAt = (Get-Date).ToString('o')
        entries    = @($entries)
    }
    $path = Join-Path $Area "$BatchId.main-baseline.json"
    # A area pode ainda nao existir quando o baseline e registrado (ele precede
    # a criacao de branches/worktrees): cria-la e inofensivo e idempotente.
    if (-not (Test-Path -LiteralPath $Area)) {
        New-Item -ItemType Directory -Path $Area -Force | Out-Null
    }
    $payload | ConvertTo-Json -Depth 3 | Set-Content -LiteralPath $path -Encoding UTF8
    return @{ Path = $path; Count = $entries.Count }
}

function Read-KitMainBaseline {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string]$Area,
        [Parameter(Mandatory = $true)][string]$BatchId
    )
    $path = Join-Path $Area "$BatchId.main-baseline.json"
    if (-not (Test-Path -LiteralPath $path)) { return $null }
    try {
        $obj = Get-Content -LiteralPath $path -Raw -Encoding UTF8 | ConvertFrom-Json
    }
    catch {
        throw "Baseline da arvore principal ilegivel: '$path'. Detalhe: $($_.Exception.Message)"
    }
    # Defensivo: achata um nivel de aninhamento caso o baseline tenha sido
    # gravado por versao anterior com array aninhado ([[...]]).
    $raw = @($obj.entries)
    if ($raw.Count -eq 1 -and $raw[0] -is [array]) { $raw = @($raw[0]) }
    return @{
        Path       = $path
        RecordedAt = [string]$obj.recordedAt
        Entries    = @($raw | Where-Object { $null -ne $_ })
    }
}

function Get-KitMainTreeDrift {
    # Compara o estado corrente da arvore principal com o baseline do lote.
    # Retorna: BaselinePresent (bool), PreExistingCount (int, -1 sem baseline),
    # NewEntries (linhas porcelain novas desde o baseline).
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string]$MainRoot,
        [Parameter(Mandatory = $true)][AllowEmptyString()][string]$Area,
        [Parameter(Mandatory = $true)][string]$BatchId
    )
    $result = New-Object PSObject -Property @{ BaselinePresent = $false; PreExistingCount = -1; NewEntries = @() }
    if ([string]::IsNullOrWhiteSpace($Area)) { return $result }
    $baseline = Read-KitMainBaseline -Area $Area -BatchId $BatchId
    if ($null -eq $baseline) { return $result }
    $result.BaselinePresent = $true
    $result.PreExistingCount = @($baseline.Entries).Count
    # Sem @() envolvendo a chamada: Get-KitStatusPorcelain retorna ,@(...) e
    # @(...) aninharia o array, fazendo o foreach tratar a lista como um item.
    $current = Get-KitStatusPorcelain -RepoDir $MainRoot
    $newEntries = @()
    foreach ($c in @($current)) {
        if (@($baseline.Entries) -notcontains $c) { $newEntries += $c }
    }
    $result.NewEntries = @($newEntries)
    return $result
}

# ----------------------------------------------------------------------------
# Fatos de um lote, derivados do estado real do Git (somente leitura)
# ----------------------------------------------------------------------------

function Get-KitOverlayState {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string]$MainRoot,
        [Parameter(Mandatory = $true)][string]$WorktreeDir
    )
    $sourcePath = Join-Path $MainRoot '.opencode\opencode.jsonc'
    $targetPath = Join-Path $WorktreeDir '.opencode\opencode.jsonc'
    if (-not (Test-Path -LiteralPath $sourcePath)) { return 'overlay ausente no checkout principal' }
    if (-not (Test-Path -LiteralPath $targetPath)) { return 'ausente' }
    $srcHash = (Get-FileHash -LiteralPath $sourcePath -Algorithm SHA256).Hash
    $dstHash = (Get-FileHash -LiteralPath $targetPath -Algorithm SHA256).Hash
    if ($srcHash -eq $dstHash) { return 'igual' }
    return 'difere do checkout principal'
}

function Get-KitBatchFacts {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string]$MainRoot,
        [Parameter(Mandatory = $true)][string]$BatchId,
        [Parameter(Mandatory = $true)][AllowEmptyString()][string]$Area
    )

    $intBranch = "int/$BatchId"
    $inventory = Get-KitWorktreeInventory -MainRoot $MainRoot

    $facts = New-Object PSObject -Property @{
        BatchId         = $BatchId
        MainRoot        = $MainRoot
        Area            = $Area
        IntBranch       = $intBranch
        IntExists       = $false
        IntCommit       = ''
        BaseCommit      = ''
        IntWorktree     = ''
        IntWorktreeOk   = $false
        IntDirtyCount   = -1
        IntOverlay      = 'n/d'
        Tasks           = @()
        Orphans         = @()
        UnregisteredDirs = @()
        CheckpointVivo = 'n/d'
    }

    if (Test-KitBranchExists -MainRoot $mainRoot -Branch $intBranch) {
        $facts.IntExists = $true
        $facts.IntCommit = (Invoke-KitGit -RepoDir $MainRoot -GitArgs @('rev-parse', "$intBranch")).Text.Trim()
        $mbRes = Invoke-KitGit -RepoDir $MainRoot -GitArgs @('merge-base', $intBranch, 'main') -AllowFailure
        if ($mbRes.Code -eq 0) { $facts.BaseCommit = $mbRes.Text.Trim() }
        $intEntry = $inventory | Where-Object { $_.Branch -eq "refs/heads/$intBranch" } | Select-Object -First 1
        if ($null -ne $intEntry) {
            $facts.IntWorktree = $intEntry.Path
            $facts.IntWorktreeOk = Test-Path -LiteralPath $intEntry.Path
            if ($facts.IntWorktreeOk) {
                $facts.IntDirtyCount = (Get-KitStatusPorcelain -RepoDir $intEntry.Path).Count
                $facts.IntOverlay = Get-KitOverlayState -MainRoot $MainRoot -WorktreeDir $intEntry.Path
                $cp = Join-Path $intEntry.Path 'docs\workflow\CHECKPOINT.md'
                $facts.CheckpointVivo = if (Test-Path -LiteralPath $cp) { 'presente no worktree de integracao' } else { 'ausente no worktree de integracao' }
            }
        }
    }

    $taskBranches = Get-KitTaskBranches -MainRoot $MainRoot -BatchId $BatchId
    $taskFacts = @()
    foreach ($tb in $taskBranches) {
        $slug = $tb.Substring("task/$BatchId/".Length)
        $commit = (Invoke-KitGit -RepoDir $MainRoot -GitArgs @('rev-parse', $tb)).Text.Trim()
        $integrated = $false
        if ($facts.IntExists) { $integrated = Test-KitAncestor -MainRoot $MainRoot -Branch $tb -Ancestor $intBranch }
        $entry = $inventory | Where-Object { $_.Branch -eq "refs/heads/$tb" } | Select-Object -First 1
        $wt = ''
        $wtOk = $false
        $dirty = -1
        $overlay = 'n/d'
        if ($null -ne $entry) {
            $wt = $entry.Path
            $wtOk = Test-Path -LiteralPath $wt
            if ($wtOk) {
                $dirty = (Get-KitStatusPorcelain -RepoDir $wt).Count
                $overlay = Get-KitOverlayState -MainRoot $MainRoot -WorktreeDir $wt
            }
        }
        $taskFacts += New-Object PSObject -Property @{
            Slug = $slug; Branch = $tb; Commit = $commit; Integrated = $integrated
            Worktree = $wt; WorktreeOk = $wtOk; DirtyCount = $dirty; Overlay = $overlay
        }
    }
    $facts.Tasks = $taskFacts

    # Orfaos: registro de worktree do lote com pasta inexistente no disco.
    $orphans = @()
    foreach ($e in $inventory) {
        if ($e.Branch -like "refs/heads/task/$BatchId/*" -or $e.Branch -eq "refs/heads/$intBranch") {
            if (-not (Test-Path -LiteralPath $e.Path)) { $orphans += $e }
        }
    }
    $facts.Orphans = $orphans

    # Pastas na area com prefixo do lote sem registro correspondente.
    $unregistered = @()
    if (-not [string]::IsNullOrWhiteSpace($Area) -and (Test-Path -LiteralPath $Area)) {
        $registered = @($inventory | ForEach-Object { ($_.Path -replace '/', '\') })
        Get-ChildItem -LiteralPath $Area -Directory -ErrorAction SilentlyContinue |
            Where-Object { $_.Name -like "$BatchId-*" } |
            ForEach-Object {
                $full = ($_.FullName -replace '/', '\')
                $known = $false
                foreach ($r in $registered) { if ([string]::Equals($r, $full, [System.StringComparison]::OrdinalIgnoreCase)) { $known = $true; break } }
                if (-not $known) { $unregistered += $full }
            }
    }
    $facts.UnregisteredDirs = $unregistered

    return $facts
}

