# Estado do template

Este arquivo descreve o estado inicial esperado ao adotar o template. Substitua os itens pelos fatos do projeto após a configuração inicial. Os registros detalhados do ambiente de teste deste workspace ficam em `docs/workflow/EXECUTION_LOG.local.md` (arquivo local, ignorado pelo Git) e não devem ser distribuídos com o template.

## Infraestrutura documental

- [x] Ponto de entrada compartilhado em `AGENTS.md`.
- [x] Personas canônicas em `docs/agents/`.
- [x] Modelo de contexto do produto.
- [x] Modelos de especificação, decisão, obstáculo e checkpoint.
- [x] Runbook de lotes com branches/worktrees (`docs/workflow/GIT_WORKTREES.md`) e ADR-001.
- [ ] Contexto e regras do produto preenchidos e revisados.
- [x] Repositório e branch-base configurados pelo responsável pelo projeto (local; sem remoto).

## Infraestrutura de execução

- [x] Kit PowerShell de lotes em `tools/batch/` (inicialização, status, commit validado, integração validada, recuperação, limpeza segura, replicação de overlay) com testes determinísticos (25/25), incluindo recusa incondicional de commits e merges de barreiras de segurança (ADR-002, sem escape em lote), pré-voo de personas (`-ConfirmPersonasAvailable`), escopo obrigatório em commits de tarefas, recusa por sujeira fora do escopo e baseline/drift da árvore principal para detecção de alterações cruzadas (drill 2).
- [x] Área de worktrees por projeto fora da árvore (`~/opencode-worktrees/<id>/`) com unicidade entre checkouts.
- [x] Permissões em matriz de autonomia operacional (`.opencode/README.md`, ADR-002 rev. 4): (A) autônomas — leitura/edição de código, Git somente-leitura e rotineiro, kit/harness, PowerShell de arquivos, pilha de desenvolvimento padrão, consultas locais `opencode api/models/stats`, rede de consulta; (B) residuais em ask — shell não-coberto (escrita por shell, git fetch/pull/rebase/merge direto), MCP, geração de mídia, acesso externo; barreiras de segurança com edição negada globalmente (re-permitida só ao orquestrador, via procedimento administrativo separado) e denies por perfil pós-allow para implementadores; `question` negado para subagentes (interação centralizada no orquestrador); push negado estruturalmente; destrutivos e checkout da main negados sem pedido; exceção do scanner de shell documentada (comandos não-extraídos podem executar sem ask — barreira técnica confiável são os deny).
- [x] Protocolo de execução não bloqueante com estados e taxonomia de retentativas (`docs/workflow/EXECUTION_PROTOCOL.md` §4) e fila de aprovações em `docs/workflow/OBSTACLES.md`; autorização conversacional não substitui aprovação nativa.
- [x] Etapa de configuração inicial documentada para projetos reais ajustarem a pilha padrão (remover stacks não usados, adicionar comandos próprios) (`.opencode/README.md`).
- [x] Fallback de modelos e franquias Go: `docs/workflow/MODEL_FALLBACK.md` (medidores local/público, alternativas por persona, troca por sessão, bloqueio recuperável) e `tools/Start-OpenCode.ps1` (inicialização sempre-na-raiz validada).
- [ ] Verificações de runtime restantes — teste breve em clone descartável: sessão aberta na raiz com personas reconhecidas, barreira negada sem pedido (sonda sintética) e comando da categoria B (residuais em ask) gerando pedido nativo respondido com `once`; recarga de configuração/overlay após `session_move`; `grep`/`glob` externos; sobreposição temporal exata.

## Clientes de desenvolvimento

- [x] Perfis e configuração do Codex cobrindo as nove personas (oito convocáveis; orquestrador representado pela sessão principal — ver `.codex/README.md`) e modos de compatibilidade com worktrees C1/C2 documentados.
- [x] Adaptador de projeto do OpenCode configurado (perfis, comandos e permissões de lote; push negado estruturalmente).
- [x] Validação inicial de runtime executada no OpenCode 2.4.3 (descoberta, delegação paralela, execução assíncrona e consolidação); validações restantes listadas abaixo.
- [ ] Outros clientes configurados, se aplicável.

## Estado de validação do adaptador OpenCode

Os arquivos de configuração e perfis foram preparados para OpenCode V2.4.3. A validação inicial de runtime (2026-12-01) confirmou: orquestrador reconhecido e executado com GLM-5.3, oito subagentes personalizados descobertos, três delegações reais em bloco paralelo com execução assíncrona e consolidação de resultados. O teste real do kit (2026-12-03, `batch-2026-12-03-drill`) confirmou adicionalmente: self-move em cinco sessões auxiliares, três implementadores em paralelo com worktree/branch próprios, integração via kit sem conflitos, QA aprovando, main preservada e nenhuma aprovação manual. Os arquivos sintéticos `drill/` ficam nas branches do lote e NÃO são integrados na main. Resultados, limitações e correções estão registrados em `docs/workflow/EXECUTION_LOG.md`; detalhes do ambiente de teste em `docs/workflow/EXECUTION_LOG.local.md` (ignorado pelo Git).

Mecanismos nativos de aprovação verificados em 2026-12-04 (documentação oficial, OpenAPI publicado e consulta local somente-leitura ao serviço 2.4.3): detecção/resposta de pedidos pendentes por cliente e API (`GET /api/permission/request`, `GET/POST /api/session/{id}/permission*`), interrupção e retomada por sessão (`POST /api/session/{id}/interrupt`, follow-up por `sessionID`), aprovações salvas inspecionáveis (`GET/DELETE /api/permission/saved`). Sem ferramenta de sessão para o orquestrador detectar/responder pedidos de subagentes: o protocolo preventivo (ADR-002) é o caminho primário e pedidos nativos são respondidos pelo humano com `once`.

Resultado do drill 2 (`batch-2026-12-04-drill2`, clone descartável, 2026-12-04/05, OpenCode 2.4.3, duas sessões): **validados em runtime** — recuperação de lote por checkpoint + estado real do Git em nova sessão (reconciliação sem divergência); continuidade não bloqueante diante de tarefa bloqueada; reaproveitamento de vaga; preservação de commit parcial e retomada pós-autorização com commit final, merge via kit e QA final aprovado; fila centralizada com escritor único e trilha de estados; barreiras negadas pelo runtime e recusadas pelo kit (probes sintéticos da fase 1). **Reprovados/limitações comprovadas** — isolamento técnico de escrita entre worktrees/árvore principal do mesmo projeto (sondas cruzadas permitidas sem pedido nativo; mitigado por detecção no kit, sem alegar isolamento); disponibilidade das personas após retomada **nesta execução** (sessão reaberta fora da raiz do projeto: `Unknown agent`, substituição por agente genérico — proibida a partir de agora; pré-voo obrigatório); **aprovação nativa inconclusiva** no lote (o agente substituto, com allow-all, não gerou pedido algum; a evidência por API confirma matriz íntegra e nenhuma aprovação salva; o comportamento com personas corretas fica pendente do teste breve). Detalhes do ambiente em `docs/workflow/EXECUTION_LOG.local.md` (ignorado pelo Git).

Pendências de validação: **teste breve de runtime** (clone descartável, sessão aberta na raiz): personas reconhecidas, barreira negada sem pedido (sonda sintética), comando da categoria B (residuais em ask) gerando pedido nativo respondido com `once`; recarga de configuração/overlay e modelo efetivo após `session_move`; disponibilidade regional do modelo do `explorer` (`opencode-go/glm-5.3-flash`); validação adversarial remanescente (`grep`/`glob` externos), limite máximo de concorrência e comportamento sem fallback automático (por design — o fallback é coordenado, ver `docs/workflow/MODEL_FALLBACK.md`). A validação final de 2026-12-06 confirmou denies fiéis e delegação nativa com personas corretas; o scanner de shell do V2.4.3 pode executar comandos não-extraídos sem pedir (exceção documentada na matriz — barreira técnica confiável são os deny). O overlay `.opencode/opencode.jsonc` é local e ignorado pelo Git; não contém credenciais. O exemplo versionável do formato está em `.opencode/opencode.models.example.jsonc`.

## Integrações opcionais

- [ ] MegaMemory habilitado e validado, se desejado.
- [ ] Integrações futuras avaliadas e aprovadas pelo projeto.

## Produto

Ainda não há requisitos de produto neste template. Não deduza produto, linguagem, framework, modelo ou provedor a partir da estrutura.
