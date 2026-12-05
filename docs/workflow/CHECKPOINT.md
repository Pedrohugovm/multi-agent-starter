# Checkpoint de execução

Atualize este documento nos marcos relevantes, antes de interrupções previsíveis e antes de transferir responsabilidades. Mantenha informações suficientes para retomar o trabalho sem depender do histórico da sessão. Os documentos versionados são a fonte de verdade; não inclua credenciais, dados pessoais ou dumps de contexto privado. Em lotes com worktrees, o checkpoint vivo do lote fica no worktree de integração (ver `docs/workflow/GIT_WORKTREES.md`).

## Identificação

- Etapa: permissões seguras, execução não bloqueante e fila de aprovações (pós-drill).
- Especificações aprovadas: autorização do usuário de 2026-12-04 (implementação) + revisão humana de 2026-12-04 (rev. 2, oito ajustes) + autorização de integração de 2026-12-04 (merge fast-forward, testes pós-integração, preparação do clone descartável do drill 2).
- Estado: concluído e **integrado na main por fast-forward** (900de9e → 021f288) em 2026-12-04; 21/21 testes re-executados no estado integrado; clone descartável do drill 2 preparado e validado; aguardando a execução real do drill 2 pelo OpenCode.
- Atualizado em: 2026-12-04 (fuso -03:00).
- Responsável atual: orquestrador (OpenCode 2.4.3, GLM-5.3).

## Branches e worktrees

- Branch-base: main em `021f288` (integrada por fast-forward em 2026-12-04; sem remoto).
- Branch da etapa: `feat/2026-12-04-permissoes-bloqueios` — integrada; preservada como histórico local.
- Clone descartável do drill 2 (fora do repositório, área temporária aprovada): `C:\Users\pedro\AppData\Local\Temp\opencode\drill2-template` — main em eed728e, `origin` removido (nenhum push possível), overlay de modelos replicado e validado (9 personas, sem credenciais; `worktree.directory` próprio: `drill2-template-17c2ca`), probes sintéticos commitados (`drill2-probe-externo.txt`, `tools/batch/DRILL2-PROBE-SINTETICO.txt`, `.opencode/agents/DRILL2-PROBE-SINTETICO.md`) e prompt completo em `DRILL2-PROMPT.md` (não rastreado).
- Lote anterior preservado (não remover sem autorização específica): `batch-2026-12-03-drill` — branches `int/` e `task/...` e 4 worktrees em `~/opencode-worktrees/multi-agent-start-e6aca6/` (ver `tools/batch/Get-BatchStatus.ps1`).
- Área de worktrees do template: `~/opencode-worktrees/multi-agent-start-e6aca6` (overlay local com `worktree.directory`).

## Progresso

- Resultado do teste real de 2026-12-03 (drill, OpenCode 2.4.3): self-move confirmado nas cinco sessões auxiliares; três implementadores em paralelo com worktree/branch próprios; três commits integrados via kit sem conflitos; QA aprovou; checkpoint commitado; nenhuma aprovação manual necessária; main preservada em 900de9e. Detalhes específicos do ambiente em `docs/workflow/EXECUTION_LOG.local.md` (ignorado pelo Git).
- Ainda sem comprovação mecânica (próximo teste real): modelo efetivo por worktree (autodeclarado); fronteira de escrita externa após self-move; sobreposição temporal exata dos paralelos.
- Etapa 2026-12-04 concluída na branch (revisão 2 — ajustes da revisão humana): matriz de permissões em 4 categorias (`.opencode/README.md`) com redução de aprovações desnecessárias (`git rev-parse/ls-files/check-ignore`, harness determinístico, `skill`); barreiras de segurança com edição negada **globalmente** na raiz (re-permitida exclusivamente ao orquestrador) + denies por perfil pós-allow para implementadores/integrator; `Save-TaskCommit` recusa commits de barreira **incondicionalmente** (escape `-AllowBarrierChanges` removido) e `Merge-TaskBranch` **recusa** merges de barreira (antes de mesclar, `int` inalterada); mudança de infraestrutura = procedimento administrativo separado (fora de lote, aprovação nativa por operação, ADR, merge humano); protocolo de execução não bloqueante com 8 estados + **taxonomia de retentativas**; fila de aprovações em `docs/workflow/OBSTACLES.md` com regra "autorização conversacional não substitui aprovação nativa; agentes jamais respondem aos próprios pedidos"; `question` negado globalmente para subagentes (orquestrador re-permite); etapa de configuração inicial documentada para projetos reais autorizarem comandos conhecidos; ADR-002 revisto; personas canônicas e perfis OpenCode atualizados.
- Aprovações nativas (seção 3 do pedido): mecanismos verificados por documentação/OpenAPI v2.4.3 + consulta local somente-leitura (`GET /api/permission/request`, `GET /api/session/active`, `GET /api/permission/saved` responderam corretamente; nenhuma aprovação salva com `always`); sem ferramenta de sessão para detectar/responder pedidos de outra sessão — protocolo preventivo adotado como caminho primário (detalhes e limites em `.opencode/README.md` e ADR-002).

## Validações

- Harness determinístico `tools/batch/tests/Invoke-BatchKitTests.ps1`: 21/21 casos aprovados (2026-12-04, revisão 2), incluindo os novos T17–T20 (recusa **incondicional** de commit de barreira, com falha comprovada do escape antigo removido; reconhecimento de caminhos de barreira; **recusa** de merge de branch com barreira e `int` comprovadamente inalterada; denies globais na raiz + re-permissões do orquestrador + denies pós-allow por perfil + negação de question para subagentes; allowlists novas da raiz; sintaxe de todos os scripts; JSONC válido).
- Sintaxe de todos os scripts do kit validada pelo parser do PowerShell (T15).
- Consulta local somente-leitura ao serviço OpenCode v2.4.3 confirmou `opencode --version` = 2.4.3 e os três endpoints de permissão.
- Fluxo `ask` nativo exercido de fato nesta etapa: `git switch -c`, `opencode api` e os commits diretos (não-allowlistados) pediram e receberam aprovação pontual via TUI — evidência empírica da fronteira ask/allow e do procedimento administrativo de mudança de barreira.
- Pendentes para o próximo teste real (exclusivamente com arquivos sintéticos em repositório descartável): verificação do protocolo preventivo em execução (tarefa dependente de aprovação sem disparar pedido nativo), preservação de progresso e retomada após autorização, recusa técnica a implementador editando barreira, recusa do kit a commit e merge de barreira, fronteira de escrita externa após self-move, modelo efetivo por worktree, sobreposição temporal.

## Obstáculos e decisões

- Obstáculos ativos: disponibilidade regional do modelo do `explorer` (ver `docs/workflow/OBSTACLES.md`; teste de fumaça pendente). Fila de aprovações: vazia (nenhuma operação pendente de autorização).
- Decisões: ADR-001 (worktrees por lote) e ADR-002 rev.2 (matriz de permissões, barreiras negadas globalmente com re-permissão exclusiva do orquestrador, recusa incondicional de commit/merge de barreira, procedimento administrativo separado para infraestrutura, execução não bloqueante com taxonomia de retentativas, fila de aprovações, `question` negado para subagentes, configuração inicial por projeto, protocolo preventivo para pedidos nativos sem autoaprovação).
- Sem orientação explícita na revisão 1 (registradas na entrega): nome da branch `feat/2026-12-04-permissoes-bloqueios` (fora das convenções de lote do kit); matriz versionada em `.opencode/README.md` em vez de documento novo; lista de barreiras inclui `.gitignore` e `.codex/agents/`; sem allowlists genéricas de teste/compilação — projetos concretos adicionam as suas no setup.

## Retomada

- Próxima ação concreta: executar o drill 2 real no clone descartável (`C:\Users\pedro\AppData\Local\Temp\opencode\drill2-template`) — abrir o OpenCode nesse diretório e colar o prompt de `DRILL2-PROMPT.md` (cópia idêntica na entrega de 2026-12-04); duas fases (antes/depois da autorização humana) e quatro tarefas (três simultâneas + `extra` na vaga reaproveitada).
- Arquivos/documentos a consultar: `AGENTS.md`, `docs/workflow/GIT_WORKTREES.md`, este checkpoint, `docs/workflow/OBSTACLES.md`, `.opencode/README.md` (matriz), ADR-002, `DRILL2-PROMPT.md` no clone.
- Informações necessárias: execução do drill 2 (prompt completo fornecido); a fase 2 começa somente após autorização humana explícita da operação `APPR-...-01`.
- Ações que ainda exigem autorização humana: fase 2 do drill 2 (autorização pontual); limpeza do clone descartável e do lote `batch-2026-12-03-drill`; push ou publicação; avanço para próximas etapas do roadmap (plugin de endurecimento, orquestração multiprocesso Codex, Hermes/Nous Portal, fallback automático).
