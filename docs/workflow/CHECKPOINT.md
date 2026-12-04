# Checkpoint de execução

Atualize este documento nos marcos relevantes, antes de interrupções previsíveis e antes de transferir responsabilidades. Mantenha informações suficientes para retomar o trabalho sem depender do histórico da sessão. Os documentos versionados são a fonte de verdade; não inclua credenciais, dados pessoais ou dumps de contexto privado. Em lotes com worktrees, o checkpoint vivo do lote fica no worktree de integração (ver `docs/workflow/GIT_WORKTREES.md`).

## Identificação

- Lote/tarefa: infra-git-worktrees — infraestrutura Git, branches e worktrees para execução multiagente paralela.
- Especificações aprovadas: autorização do usuário de 2026-12-03 (implementação local completa: inicialização do Git, documentação, configurações, scripts PowerShell e testes determinísticos); arquitetura aprovada com os ajustes da revisão (área externa `~/opencode-worktrees/<id>/`, replicação de overlay por worktree em vez de configuração global, kit pequeno, allowlists contextuais via scripts).
- Estado: concluído (implementação e testes determinísticos executados; avanço posterior depende de aprovação humana).
- Atualizado em: 2026-12-03 (fuso -03:00).
- Responsável atual: orquestrador (OpenCode 2.4.3, GLM-5.3).

## Branches e worktrees

- Branch-base: main (repositório local inicializado nesta etapa; sem remoto).
- Branches locais: apenas main (a implementação foi direta na main, dentro da autorização; nenhum lote de trabalho foi aberto com o kit).
- Worktrees e respectivas tarefas: nenhum (a área `~/opencode-worktrees/multi-agent-start-e6aca6` ainda não contém worktrees).

## Progresso

- Última etapa concluída: implementação completa da infraestrutura de lotes — commit inicial limpo (baseline neutro, 56 arquivos); ADR-001 e runbook `docs/workflow/GIT_WORKTREES.md`; atualização de `AGENTS.md`, protocolo, prompt de lote, mapa de leitura e personas canônicas; permissões e policies no `opencode.jsonc` (git somente-leitura, kit validado, push negado); perfis e comandos OpenCode atualizados; adaptador Codex com modos C1/C2; kit `tools/batch` (BatchKit.lib + 7 scripts + harness de testes); overlay local com `worktree.directory`.
- Tarefas concluídas: auditoria pré-commit; preservação local dos registros de ambiente; inicialização do Git; documentação; configuração dos dois adaptadores; kit PowerShell; testes determinísticos (17/17).
- Tarefas pendentes (próxima etapa, exigem autorização): teste real de delegação no OpenCode com self-move para worktrees (procedimento na entrega desta etapa); validações adversariais de runtime; teste de fumaça do `explorer`; validação do limite de concorrência; merge da infraestrutura em projetos reais futuros.
- Dependências e ordem: aprovação humana → teste real de delegação (self-move → fronteira → recarga de overlay) → ajustes finos conforme resultado.
- Arquivos modificados e responsável: alterações pelo orquestrador, consolidadas nos commits de main (ver `git log`); listas completas na entrega de 2026-12-03.

## Validações

- Verificações executadas e resultados: varredura de segredos/credenciais e de caminhos pessoais sem achados; `git check-ignore` confirmando overlay de modelos e configs locais do Codex fora do versionamento; parser do PowerShell sem erros em todos os scripts do kit; JSONC da configuração raiz, overlay local e exemplo validados (deny de push por regra e policy; overlay com 9 personas); harness determinístico `tools/batch/tests/Invoke-BatchKitTests.ps1` com 17/17 casos aprovados (criação de lote, idempotência, colisões, identificadores inválidos, base comum, replicação/refusa de overlay, proteção da árvore principal, preservação de alterações não commitadas, commits exatos com escopo, integração com checkpoint `-Task int`, conflito intencional com estado preservado, recuperação de orfão sem prune automático, limpeza segura com recusas, operações fora do lote, áreas/caminhos inválidos, sintaxe e configurações reais).
- Verificações pendentes de runtime (não executadas nesta etapa por restrição; ver "Limitações e verificações pendentes de runtime" em `docs/workflow/GIT_WORKTREES.md`): self-move de subagentes; fronteira de permissões após movimentação; recarga do overlay após movimentação de sessão; `grep`/`glob` externos; utilitários de worktree/sessão sem ação de permissão; limite de concorrência; detecção de worktree pelo Codex.

## Obstáculos e decisões

- Obstáculos ativos: disponibilidade regional do modelo do `explorer` (detalhes em `docs/workflow/OBSTACLES.md`). O obstáculo "repositório Git não inicializado" foi resolvido nesta etapa (inicialização autorizada).
- Decisões tomadas e referências a ADRs: ADR-001 (`docs/architecture/decisions/ADR-001-worktrees-paralelos.md`) — worktrees temporários por lote, área externa por fórmula de identificador, kit validado em vez de allowlists genéricas, checkpoint com escritor único, replicação de overlay por worktree, push negado estruturalmente, OpenCode primário/Codex C1-C2 documentados. Sem orientação explícita: identidade Git global existente usada nos commits; registros de ambiente preservados em `docs/workflow/*.local.md` (fora do Git); implementação commitada diretamente na main (autorização cobria a etapa completa e a infraestrutura de lote ainda não existia); limpeza de branch do kit usa `git branch -D` somente após `merge-base --is-ancestor` comprovado contra a `int` correta.
- Premissas relevantes: identificador de projeto por fórmula de caminho (mudança de pasta do checkout muda a área de worktrees — recuperável via Recover-Batch); área de worktrees sob o diretório pessoal (`~/opencode-worktrees/`).

## Retomada

- Próxima ação concreta: aguardar aprovação humana e o teste real de delegação no OpenCode (procedimento recomendado registrado na entrega de 2026-12-03); nenhuma implementação adicional sem autorização.
- Arquivos/documentos a consultar: `AGENTS.md`, `docs/workflow/GIT_WORKTREES.md`, este checkpoint, `docs/workflow/OBSTACLES.md`.
- Informações necessárias: aprovação para o teste real e suas condições (quais personas, quantos worktrees, arquivos de exemplo).
- Ações que ainda exigem autorização humana: teste real de delegação; push ou publicação; merge na main de trabalhos futuros; avanço para próximas etapas do roadmap (plugin de endurecimento, orquestração multiprocesso Codex, Hermes/Nous Portal, fallback automático).
