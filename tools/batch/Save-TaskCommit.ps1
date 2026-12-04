#requires -Version 5.1
<#
Save-TaskCommit.ps1 - commit local VALIDADO dentro do worktree de uma tarefa.

Valida antes de agir: identidade do repositorio (via checkout principal),
identificador do lote, worktree registrado, branch atual do worktree, caminhos
dentro do worktree, arquivos existentes e nao ignorados, escopo opcional
(-Scope) e mensagem de uma linha. Prepara EXATAMENTE os arquivos listados -
nunca "commita tudo". Sem -Scope, a propriedade de arquivos e regra de
coordenacao do orquestrador; com -Scope, o script recusa arquivos fora dos
prefixos autorizados.

O valor especial -Task int opera no worktree de integracao (usado para commitar
o checkpoint vivo e outras alteracoes da branch int/<BatchId>).

Barreiras de seguranca (ADR-002): arquivos que sustentam as proprias restricoes
do template (opencode.jsonc, .gitignore, .opencode/agents|commands|configs
locais, .codex/config.toml, .codex/agents/, tools/batch/) sao RECUSADOS em
commits de tarefa e de integracao. O escape -AllowBarrierChanges e exclusivo
de mudanca de infraestrutura expressamente autorizada (orquestrador/humano),
com decisao registrada (ADR quando duravel).

Runbook: docs/workflow/GIT_WORKTREES.md. Exemplos:
  powershell -NoProfile -ExecutionPolicy Bypass -File tools/batch/Save-TaskCommit.ps1 -BatchId batch-2026-12-05-auth -Task login -Files src/x.cs,src/y.cs -Message "login: valida token" -Scope src/
  powershell -NoProfile -ExecutionPolicy Bypass -File tools/batch/Save-TaskCommit.ps1 -BatchId batch-2026-12-05-auth -Task int -Files docs/workflow/CHECKPOINT.md -Message "checkpoint: lote em andamento"
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][string]$BatchId,
    [Parameter(Mandatory = $true)][string]$Task,
    [Parameter(Mandatory = $true)][string[]]$Files,
    [Parameter(Mandatory = $true)][AllowEmptyString()][string]$Message,
    [AllowEmptyString()][string]$WorktreeArea,
    [string[]]$Scope,
    [switch]$AllowBarrierChanges
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'BatchKit.lib.ps1')

try {
    Assert-KitBatchId -BatchId $BatchId
    $Files = @(ConvertTo-KitList -Value $Files)
    $Scope = @(ConvertTo-KitList -Value $Scope)
    if ($Scope.Count -eq 0) { $Scope = $null }

    if ($Task -eq 'int') {
        $expectedBranch = "int/$BatchId"
    }
    else {
        if (-not (Test-KitTaskSlug -Value $Task)) { throw "Slug de tarefa invalido: '$Task' (use minusculas/digitos/hifens, ou 'int' para o worktree de integracao)." }
        $expectedBranch = "task/$BatchId/$Task"
    }

    if ($null -eq $Files -or $Files.Count -eq 0) { throw "Informe ao menos um arquivo (-Files); commits com 'tudo' nao sao suportados." }

    if ([string]::IsNullOrWhiteSpace($Message)) { throw "Mensagem de commit obrigatoria." }
    if ($Message -match '[\r\n\t]') { throw "Mensagem deve ser uma linha unica, sem quebras de linha ou tabulacoes." }

    # Identidade do repositorio e area (worktree registrado e pre-condicao).
    $mainRoot = Resolve-KitMainRoot -ScriptDir $PSScriptRoot
    $area = Resolve-KitWorktreeArea -MainRoot $mainRoot -WorktreeArea $WorktreeArea

    $wtPath = Join-Path $area "$BatchId-$Task"
    $wtNorm = [System.IO.Path]::GetFullPath($wtPath)
    $inventory = Get-KitWorktreeInventory -MainRoot $mainRoot
    $entry = $inventory | Where-Object { $_.Branch -eq "refs/heads/$expectedBranch" } | Select-Object -First 1
    if ($null -eq $entry) {
        throw "Worktree registrado nao encontrado para a branch '$expectedBranch' (worktree registrado e pre-condicao; worktree esperado: '$wtPath')."
    }
    $entryNorm = [System.IO.Path]::GetFullPath(($entry.Path -replace '/', '\'))
    if (-not [string]::Equals($entryNorm, $wtNorm, [System.StringComparison]::OrdinalIgnoreCase)) {
        throw "Worktree registrado ('$entryNorm') difere do caminho esperado ('$wtNorm'). Confira a area do lote (-WorktreeArea)."
    }
    if (-not (Test-Path -LiteralPath $entryNorm)) {
        throw "Pasta do worktree inexistente: '$entryNorm' (worktree orfao?). Nada foi alterado."
    }

    # Branch atual do worktree.
    $current = Get-KitCurrentBranch -RepoDir $entryNorm
    if ($current -ne $expectedBranch) {
        throw "Branch atual do worktree e '$current'; esperada '$expectedBranch'. Nada foi alterado."
    }

    # Resolve, valida e prepara arquivos.
    $resolved = @()
    $barrierHits = @()
    foreach ($f in $Files) {
        if ([string]::IsNullOrWhiteSpace($f)) { throw "Nome de arquivo vazio em -Files." }
        $abs = if ([System.IO.Path]::IsPathRooted($f)) { [System.IO.Path]::GetFullPath($f) } else { [System.IO.Path]::GetFullPath((Join-Path $entryNorm $f)) }
        if (-not ($abs.StartsWith($entryNorm + [System.IO.Path]::DirectorySeparatorChar, [System.StringComparison]::OrdinalIgnoreCase))) {
            throw "Arquivo fora do worktree (recusado): '$f' -> '$abs'."
        }
        if (-not (Test-Path -LiteralPath $abs)) { throw "Arquivo inexistente: '$f' -> '$abs'." }
        # Caminho relativo normalizado com barras normais (formato canônico do Git
        # no Windows; git show e o indice usam '/', e a comparacao final exige isso).
        $rel = ($abs.Substring($entryNorm.Length + 1)).Replace('\', '/')

        # Arquivos ignorados pelo Git sao recusados (protege overlays e locais).
        $chk = Invoke-KitGit -RepoDir $entryNorm -GitArgs (@('check-ignore', '--quiet', '--', $rel)) -AllowFailure
        if ($chk.Code -eq 0) { throw "Arquivo ignorado pelo Git (nao commitavel; protege o overlay local e outros locais): '$rel'." }

        # Escopo autorizado opcional (propriedade de arquivos).
        if ($null -ne $Scope -and $Scope.Count -gt 0) {
            $inScope = $false
            foreach ($s in $Scope) {
                if ([string]::IsNullOrWhiteSpace($s)) { continue }
                $scopeAbs = [System.IO.Path]::GetFullPath((Join-Path $entryNorm ($s.TrimEnd('\', '/'))))
                if ($abs.StartsWith($scopeAbs + [System.IO.Path]::DirectorySeparatorChar, [System.StringComparison]::OrdinalIgnoreCase) -or
                    [string]::Equals($abs, $scopeAbs, [System.StringComparison]::OrdinalIgnoreCase)) {
                    $inScope = $true
                    break
                }
            }
            if (-not $inScope) { throw "Arquivo fora do escopo autorizado (-Scope): '$rel'. Escopos: $($Scope -join ', ')." }
        }
        # Barreiras de seguranca do template (ADR-002): recusa padrao.
        if (Test-KitBarrierPath -RelPath $rel) { $barrierHits += $rel }
        $resolved += $rel
    }

    if ($barrierHits.Count -gt 0 -and -not $AllowBarrierChanges) {
        $names = (Get-KitBarrierNames) -join ', '
        throw "Arquivo(s) de barreira de seguranca no commit (recusado): $($barrierHits -join ', '). Esses arquivos sustentam as proprias restricoes do template ($names). Use -AllowBarrierChanges SOMENTE para mudanca de infraestrutura expressamente autorizada pelo orquestrador/humano, com decisao registrada (ADR quando duravel)."
    }
    if ($barrierHits.Count -gt 0) {
        Write-Warning "Commit autorizado inclui barreira(s) de seguranca: $($barrierHits -join ', ') - confirme autorizacao e registro de decisao (ADR quando duravel)."
    }

    # Prepara exatamente os arquivos validados e commita.
    Invoke-KitGit -RepoDir $entryNorm -GitArgs (@('add', '--') + $resolved)
    Invoke-KitGit -RepoDir $entryNorm -GitArgs (@('commit', '-m', $Message))
    $sha = (Invoke-KitGit -RepoDir $entryNorm -GitArgs @('rev-parse', 'HEAD')).Text.Trim()

    # Verificacao final: o commit contem exatamente os arquivos solicitados.
    $nameRes = Invoke-KitGit -RepoDir $entryNorm -GitArgs @('show', '--name-only', '--format=', 'HEAD')
    $committed = @($nameRes.Text -split "`r?`n" | Where-Object { $_ -ne '' })
    $diff = @(Compare-Object -ReferenceObject $resolved -DifferenceObject $committed)
    if ($diff.Count -gt 0) {
        throw "INCONSISTENCIA: o commit $sha contem arquivos diferentes dos solicitados. Verifique o estado do worktree antes de prosseguir."
    }

    Write-Output "Commit criado: $sha"
    Write-Output "Branch: $expectedBranch"
    Write-Output "Worktree: $entryNorm"
    Write-Output "Arquivos: $($resolved -join ', ')"
    exit 0
}
catch {
    Write-Error $_.Exception.Message
    exit 1
}
