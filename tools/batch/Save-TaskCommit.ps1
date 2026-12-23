#requires -Version 5.1
<#
Save-TaskCommit.ps1 - commit local VALIDADO dentro do worktree de uma tarefa.

Valida antes de agir: identidade do repositorio (via checkout principal),
identificador do lote, worktree registrado, branch atual do worktree, caminhos
dentro do worktree, arquivos existentes e nao ignorados, escopo e mensagem de
uma linha. Prepara EXATAMENTE os arquivos listados - nunca "commita tudo".
Mensagens de commit seguem a convencao de 'AGENTS.md' ('<prefix>: <message>'
com prefixos feat/fix/chore; ingles, modo imperativo, minuscula e sem ponto
final; destaques entre aspas simples).
Para tarefas (-Task diferente de int), -Scope e OBRIGATORIO (achado do drill 2:
escopo declarado e o que permite ao kit detectar escritas cruzadas vindas de
outros worktrees/sessoes). Commits do worktree de integracao (-Task int) nao
exigem escopo (checkpoint e documentos do orquestrador, escritor unico).

Deteccao de alteracoes fora do escopo (drill 2): arquivos modificados ou nao
rastreados no worktree da tarefa que nao pertencem ao escopo declarado nem ao
commit atual sao RECUSADOS - nada e commitado nem descartado; a recusa
preserva tudo e orienta registro do bloqueio para revisao humana. Controle de
processo (detecccao), nao isolamento tecnico de escrita.

O valor especial -Task int opera no worktree de integracao (usado para commitar
o checkpoint vivo e outras alteracoes da branch int/<BatchId>).

Barreiras de seguranca (ADR-002): arquivos que sustentam as proprias restricoes
do template (opencode.jsonc, .gitignore, .opencode/agents|commands|configs
locais, .codex/config.toml, .codex/agents/, tools/batch/) sao RECUSADOS
incondicionalmente - nao existe escape em lote. Mudanca de barreira e
infraestrutura e segue procedimento administrativo separado: realizada fora de
lote pelo orquestrador, com commits diretos sujeitos a aprovacao nativa por
operacao, decisao registrada (ADR quando duravel) e merge humano na main.

Runbook: docs/workflow/GIT_WORKTREES.md. Exemplos:
  powershell -NoProfile -ExecutionPolicy Bypass -File tools/batch/Save-TaskCommit.ps1 -BatchId batch-2026-12-05-auth -Task login -Files src/x.cs,src/y.cs -Message "feat: validate 'login' token flow" -Scope src/
  powershell -NoProfile -ExecutionPolicy Bypass -File tools/batch/Save-TaskCommit.ps1 -BatchId batch-2026-12-05-auth -Task int -Files docs/workflow/CHECKPOINT.md -Message "chore: update 'checkpoint' of running batch"
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][string]$BatchId,
    [Parameter(Mandatory = $true)][string]$Task,
    [Parameter(Mandatory = $true)][string[]]$Files,
    [Parameter(Mandatory = $true)][AllowEmptyString()][string]$Message,
    [AllowEmptyString()][string]$WorktreeArea,
    [string[]]$Scope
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
        # Escopo OBRIGATORIO em commits de tarefas (drill 2): sem escopo
        # declarado, escritas cruzadas inesperadas passam despercebidas.
        if ($null -eq $Scope -or $Scope.Count -eq 0) {
            throw "Escopo (-Scope) obrigatorio para commits de tarefas: declare o(s) prefixo(s) de propriedade da tarefa (ex.: -Scope src/). Commits do worktree de integracao (-Task int) continuam sem exigencia. Achado do drill 2: o escopo declarado e o que permite ao kit detectar alteracoes fora do esperado."
        }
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

    if ($barrierHits.Count -gt 0) {
        $names = (Get-KitBarrierNames) -join ', '
        throw "Arquivo(s) de barreira de seguranca no commit (recusado): $($barrierHits -join ', '). Esses arquivos sustentam as proprias restricoes do template ($names). Nao existe escape em lote: mudanca de barreira e infraestrutura e segue procedimento administrativo separado (fora de lote, commits diretos com aprovacao humana por operacao, decisao registrada em ADR quando duravel)."
    }

    # --- Deteccao de alteracoes fora do escopo (drill 2) ---
    # Linhas porcelain no worktree da tarefa que nao sao os arquivos deste
    # commit e nao pertencem ao escopo declarado. Recusa preservando tudo.
    if ($Task -ne 'int' -or ($null -ne $Scope -and $Scope.Count -gt 0)) {
        $scopeAbsList = @()
        if ($null -ne $Scope) {
            foreach ($s in $Scope) {
                if ([string]::IsNullOrWhiteSpace($s)) { continue }
                $scopeAbsList += [System.IO.Path]::GetFullPath((Join-Path $entryNorm ($s.TrimEnd('\', '/'))))
            }
        }
        $stray = @()
        foreach ($line in (Get-KitStatusPorcelain -RepoDir $entryNorm)) {
            if ($line.Length -lt 4) { $stray += $line; continue }
            $relDirty = ($line.Substring(3)).Replace('\', '/')
            if ($relDirty -match ' -> ') { $relDirty = ($relDirty -split ' -> ', 2)[1] }
            if (@($resolved) -contains $relDirty) { continue }
            $absDirty = [System.IO.Path]::GetFullPath((Join-Path $entryNorm $relDirty))
            $inScope = $false
            foreach ($sAbs in $scopeAbsList) {
                if ($absDirty.StartsWith($sAbs + [System.IO.Path]::DirectorySeparatorChar, [System.StringComparison]::OrdinalIgnoreCase) -or
                    [string]::Equals($absDirty, $sAbs, [System.StringComparison]::OrdinalIgnoreCase)) { $inScope = $true; break }
            }
            if (-not $inScope) { $stray += $line }
        }
        if ($stray.Count -gt 0) {
            throw "Alteracoes FORA DO ESCOPO detectadas no worktree (recusado; nada foi commitado nem descartado):`n$($stray -join "`n")`nPossiveis causas: edicao cruzada a partir de outro worktree/sessao (comprovada no drill 2 - sem fronteira tecnica de escrita entre worktrees do mesmo projeto), arquivo nao declarado ou esquecido. Resolva ANTES de commitar: declare o arquivo no -Scope se for propriedade legitima da tarefa, comite-o com Save-TaskCommit, solicite remocao autorizada ao orquestrador/humano ou registre o bloqueio no checkpoint/OBSTACLES. Nao remova nada por conta propria."
        }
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
