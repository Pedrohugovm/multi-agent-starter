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

- [x] Kit PowerShell de lotes em `tools/batch/` (inicialização, status, commit validado, integração validada, recuperação, limpeza segura, replicação de overlay) com testes determinísticos (21/21), incluindo recusa incondicional de commits e merges de barreiras de segurança (ADR-002, sem escape em lote).
- [x] Área de worktrees por projeto fora da árvore (`~/opencode-worktrees/<id>/`) com unicidade entre checkouts.
- [x] Permissões classificadas em matriz de quatro categorias (`.opencode/README.md`): leitura/descoberta/inspeção Git/kit liberados; barreiras de segurança com edição negada globalmente (re-permitida só ao orquestrador, via procedimento administrativo separado) e denies por perfil pós-allow para implementadores; `question` negado para subagentes (interação centralizada no orquestrador); push negado estruturalmente (ADR-002).
- [x] Protocolo de execução não bloqueante com estados e taxonomia de retentativas (`docs/workflow/EXECUTION_PROTOCOL.md` §4) e fila de aprovações em `docs/workflow/OBSTACLES.md`; autorização conversacional não substitui aprovação nativa.
- [x] Etapa de configuração inicial documentada para projetos reais autorizarem especificamente seus comandos conhecidos de teste/compilação/lint/typecheck (`.opencode/README.md`); o template permanece sem allowlists genéricas.
- [ ] Verificações de runtime restantes (fronteira de escrita externa após self-move, modelo efetivo por worktree, sobreposição temporal exata, protocolo preventivo sob tarefa bloqueada) pendentes do próximo teste real — exclusivamente com arquivos sintéticos em repositório descartável.

## Clientes de desenvolvimento

- [x] Perfis e configuração do Codex cobrindo as nove personas (oito convocáveis; orquestrador representado pela sessão principal — ver `.codex/README.md`) e modos de compatibilidade com worktrees C1/C2 documentados.
- [x] Adaptador de projeto do OpenCode configurado (perfis, comandos e permissões de lote; push negado estruturalmente).
- [x] Validação inicial de runtime executada no OpenCode 2.4.3 (descoberta, delegação paralela, execução assíncrona e consolidação); validações restantes listadas abaixo.
- [ ] Outros clientes configurados, se aplicável.

## Estado de validação do adaptador OpenCode

Os arquivos de configuração e perfis foram preparados para OpenCode V2.4.3. A validação inicial de runtime (2026-12-01) confirmou: orquestrador reconhecido e executado com GLM-5.3, oito subagentes personalizados descobertos, três delegações reais em bloco paralelo com execução assíncrona e consolidação de resultados. O teste real do kit (2026-12-03, `batch-2026-12-03-drill`) confirmou adicionalmente: self-move em cinco sessões auxiliares, três implementadores em paralelo com worktree/branch próprios, integração via kit sem conflitos, QA aprovando, main preservada e nenhuma aprovação manual. Os arquivos sintéticos `drill/` ficam nas branches do lote e NÃO são integrados na main. Resultados, limitações e correções estão registrados em `docs/workflow/EXECUTION_LOG.md`; detalhes do ambiente de teste em `docs/workflow/EXECUTION_LOG.local.md` (ignorado pelo Git).

Mecanismos nativos de aprovação verificados em 2026-12-04 (documentação oficial, OpenAPI publicado e consulta local somente-leitura ao serviço 2.4.3): detecção/resposta de pedidos pendentes por cliente e API (`GET /api/permission/request`, `GET/POST /api/session/{id}/permission*`), interrupção e retomada por sessão (`POST /api/session/{id}/interrupt`, follow-up por `sessionID`), aprovações salvas inspecionáveis (`GET/DELETE /api/permission/saved`). Sem ferramenta de sessão para o orquestrador detectar/responder pedidos de subagentes: o protocolo preventivo (ADR-002) é o caminho primário e pedidos nativos são respondidos pelo humano com `once`.

Pendências de validação: disponibilidade regional do novo modelo do `explorer` (`opencode-go/glm-5.3-flash`), validação adversarial das permissões (fronteira de escrita externa após self-move, `grep`/`glob` externos), limite máximo de concorrência, modelo efetivo por worktree, sobreposição temporal exata e comportamento sem fallback automático (por design). O overlay `.opencode/opencode.jsonc` é local e ignorado pelo Git; não contém credenciais. O exemplo versionável do formato está em `.opencode/opencode.models.example.jsonc`.

## Integrações opcionais

- [ ] MegaMemory habilitado e validado, se desejado.
- [ ] Integrações futuras avaliadas e aprovadas pelo projeto.

## Produto

Ainda não há requisitos de produto neste template. Não deduza produto, linguagem, framework, modelo ou provedor a partir da estrutura.
