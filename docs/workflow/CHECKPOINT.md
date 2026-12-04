# Checkpoint de execução

Atualize este documento nos marcos relevantes, antes de interrupções previsíveis e antes de transferir responsabilidades. Mantenha informações suficientes para retomar o trabalho sem depender do histórico da sessão. Os documentos versionados são a fonte de verdade; não inclua credenciais, dados pessoais ou dumps de contexto privado. Em lotes com worktrees, o checkpoint vivo do lote fica no worktree de integração (ver `docs/workflow/GIT_WORKTREES.md`).

## Identificação

- Etapa: permissões seguras, execução não bloqueante e fila de aprovações (pós-drill).
- Especificações aprovadas: autorização do usuário de 2026-12-04 (revisão/classificação de permissões, protocolo de bloqueios, investigação de aprovações nativas, fila em OBSTACLES/CHECKPOINT, testes determinísticos, preparação de teste real; alterações em branch própria com integração na main dependendo de aprovação humana).
- Estado: concluída na branch `feat/2026-12-04-permissoes-bloqueios`; aguardando revisão/merge humano na main.
- Atualizado em: 2026-12-04 (fuso -03:00).
- Responsável atual: orquestrador (OpenCode 2.4.3, GLM-5.3).

## Branches e worktrees

- Branch-base: main (900de9e, intocada; sem remoto).
- Branch desta etapa: `feat/2026-12-04-permissoes-bloqueios` (trabalho solo sequencial do orquestrador; sem lote/kit — commits diretos aprovados nativamente).
- Lote anterior preservado (não remover sem autorização específica): `batch-2026-12-03-drill` — branches `int/` e `task/...` e 4 worktrees em `~/opencode-worktrees/multi-agent-start-e6aca6/` (ver `tools/batch/Get-BatchStatus.ps1`).
- Área de worktrees: `~/opencode-worktrees/multi-agent-start-e6aca6` (overlay local com `worktree.directory`).

## Progresso

- Resultado do teste real de 2026-12-03 (drill, OpenCode 2.4.3): self-move confirmado nas cinco sessões auxiliares; três implementadores em paralelo com worktree/branch próprios; três commits integrados via kit sem conflitos; QA aprovou; checkpoint commitado; nenhuma aprovação manual necessária; main preservada em 900de9e. Detalhes específicos do ambiente em `docs/workflow/EXECUTION_LOG.local.md` (ignorado pelo Git).
- Ainda sem comprovação mecânica (próximo teste real): modelo efetivo por worktree (autodeclarado); fronteira de escrita externa após self-move; sobreposição temporal exata dos paralelos.
- Etapa 2026-12-04 concluída na branch: matriz de permissões em 4 categorias (`.opencode/README.md`) com redução de aprovações desnecessárias (`git rev-parse/ls-files/check-ignore`, harness determinístico, `skill`, `question` do orquestrador); negação de edição de barreiras por perfil para implementadores/integrator (`opencode.jsonc`, `.gitignore`, `.opencode/agents|commands`, overlays locais, `.codex/config.toml`, `.codex/agents/`, `tools/batch/`); recusa de commit de barreiras no kit (`Save-TaskCommit` com escape `-AllowBarrierChanges`) e aviso de barreira no `Merge-TaskBranch`; protocolo de execução não bloqueante com 8 estados (`docs/workflow/EXECUTION_PROTOCOL.md` §4); fila de aprovações em `docs/workflow/OBSTACLES.md` (APPR-AAAA-MM-DD-nn); ADR-002; personas canônicas e perfis OpenCode atualizados.
- Aprovações nativas (seção 3 do pedido): mecanismos verificados por documentação/OpenAPI v2.4.3 + consulta local somente-leitura (`GET /api/permission/request`, `GET /api/session/active`, `GET /api/permission/saved` responderam corretamente; nenhuma aprovação salva com `always`); sem ferramenta de sessão para detectar/responder pedidos de outra sessão — protocolo preventivo adotado como caminho primário (detalhes e limites em `.opencode/README.md` e ADR-002).

## Validações

- Harness determinístico `tools/batch/tests/Invoke-BatchKitTests.ps1`: 21/21 casos aprovados (2026-12-04), incluindo os novos T17–T20 (recusa de commit de barreira sem escape; escape commita com aviso; reconhecimento de caminhos de barreira; aviso de barreira no merge; presença/ordem dos denies por perfil; allowlists novas da raiz; sintaxe de todos os scripts; JSONC válido).
- Sintaxe de todos os scripts do kit validada pelo parser do PowerShell (T15).
- Consulta local somente-leitura ao serviço OpenCode v2.4.3 confirmou `opencode --version` = 2.4.3 e os três endpoints de permissão.
- Fluxo `ask` nativo exercido de fato nesta etapa: `git switch -c` e `opencode api` (não-allowlistados) pediram e receberam aprovação pontual via TUI — evidência empírica da fronteira ask/allow.
- Pendentes para o próximo teste real: verificação do protocolo preventivo em execução (tarefa dependente de aprovação sem disparar pedido nativo), preservação de progresso e retomada após autorização, recusa técnica a implementador editando barreira, fronteira de escrita externa após self-move, modelo efetivo por worktree, sobreposição temporal.

## Obstáculos e decisões

- Obstáculos ativos: disponibilidade regional do modelo do `explorer` (ver `docs/workflow/OBSTACLES.md`; teste de fumaça pendente). Fila de aprovações: vazia (nenhuma operação pendente de autorização).
- Decisões: ADR-001 (worktrees por lote) e ADR-002 (matriz de permissões, barreiras protegidas, execução não bloqueante, fila de aprovações, protocolo preventivo para pedidos nativos).
- Sem orientação explícita (registradas na entrega): nome da branch `feat/2026-12-04-permissoes-bloqueios` (fora das convenções de lote do kit); matriz versionada em `.opencode/README.md` em vez de documento novo; lista de barreiras inclui `.gitignore` e `.codex/agents/`; escape `-AllowBarrierChanges` tecnicamente invocável por qualquer chamador do script (documentado como uso autorizado, não barreira criptográfica); aviso (não recusa) no merge de barreiras; `question` mantido em ask para subagentes (instrução em vez de deny); sem allowlists genéricas de teste/compilação — projetos concretos adicionam as suas no setup.

## Retomada

- Próxima ação concreta: revisão humana da branch `feat/2026-12-04-permissoes-bloqueios` e decisão sobre o merge na main; após o merge, executar o teste real recomendado (drill 2 — procedimento na entrega de 2026-12-04) para validar o protocolo preventivo, a proteção de barreiras em runtime e as verificações pendentes.
- Arquivos/documentos a consultar: `AGENTS.md`, `docs/workflow/GIT_WORKTREES.md`, este checkpoint, `docs/workflow/OBSTACLES.md`, `.opencode/README.md` (matriz), ADR-002.
- Informações necessárias: aprovação do merge na main e autorização para o drill 2 (condições: três tarefas sintéticas, incluindo uma dependente de aprovação; arquivos `drill2/`).
- Ações que ainda exigem autorização humana: merge na main; teste real drill 2; push ou publicação; limpeza do lote `batch-2026-12-03-drill`; avanço para próximas etapas do roadmap (plugin de endurecimento, orquestração multiprocesso Codex, Hermes/Nous Portal, fallback automático).
