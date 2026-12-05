# Checkpoint de execução

Atualize este documento nos marcos relevantes, antes de interrupções previsíveis e antes de transferir responsabilidades. Mantenha informações suficientes para retomar o trabalho sem depender do histórico da sessão. Os documentos versionados são a fonte de verdade; não inclua credenciais, dados pessoais ou dumps de contexto privado. Em lotes com worktrees, o checkpoint vivo do lote fica no worktree de integração (ver `docs/workflow/GIT_WORKTREES.md`).

## Identificação

- Etapa: revisão pontual pós-drill 2 (achados de permissões, bloqueios e retomada) — pré-fallback.
- Especificações aprovadas: autorização do humano em 2026-12-05 (nova conversa de retomada): inspecionar os registros do lote `batch-2026-12-04-drill2` exclusivamente para evidências; investigar as causas raiz (personas após retomada; aprovação nativa ausente); implementar correção mínima e verificações; atualizar runbook/ADRs/matriz/estado com o resultado do drill 2; rodar os testes determinísticos e acrescentar apenas os casos necessários; preparar teste breve de runtime; trabalhar em branch própria, sem integrar na main, sem push, sem tocar nos dois lotes anteriores nem no clone descartável.
- Estado: concluído na branch `revisao/2026-12-05-drill2`; 25/25 testes; merge na main autorizado; integração executada após remoção do escape automático de drift; teste breve de runtime pendente de execução.
- Atualizado em: 2026-12-05 (fuso -03:00).
- Responsável atual: orquestrador (OpenCode 2.4.3, GLM-5.3) — execução em sessão aberta FORA da raiz do projeto (limitação conhecida e registrada; ver abaixo).

## Branches e worktrees

- Branch-base: main em `705d98c` (sem remoto; push negado).
- Branch da etapa: `revisao/2026-12-05-drill2` — commits `295f639` (kit+testes) e seguinte (documentos); merge na main pendente de autorização humana.
- Lotes preservados (não remover sem autorização específica): `batch-2026-12-03-drill` (worktrees em `~/opencode-worktrees/multi-agent-start-e6aca6/`) e `batch-2026-12-04-drill2` (worktrees em `~/opencode-worktrees/drill2-template-17c2ca/`; int em `5edd97f`; clone descartável preservado em `C:\Users\pedro\AppData\Local\Temp\opencode\drill2-template`).
- Área de worktrees do template: `~/opencode-worktrees/multi-agent-start-e6aca6` (overlay local com `worktree.directory`).

## Progresso

- Lote `batch-2026-12-04-drill2` concluído no clone descartável (2026-12-05): retomada em nova sessão com recuperação por checkpoint + Git (`Recover-Batch`/`Get-BatchStatus`, sem divergência), autorização pontual `APPR-2026-12-04-01` aplicada com fila (`aguardando → autorizada-pontual → resolvida`), `node --version` executado (`v20.11.1`), commit final `3ed108f` sobre o parcial `469123d` preservado, merge `541423c`, QA final aprovado com ressalvas, encerramento `5edd97f`. Arquivos sintéticos do drill NUNCA integrados à main do clone ou do template.
- Investigação com evidências reais (API do serviço, somente consultas GET): causa raiz de `Unknown agent: backend_developer` — a sessão de retomada foi aberta no diretório pai do projeto; a descoberta de configuração do OpenCode caminha da raiz do sistema de arquivos até o Location e não varre subpastas; sem a configuração, o runtime registra apenas agentes genéricos (sessão atual: `build` na pasta pai; sessão perdida da fase 1: `orchestrator` na raiz do template; filhos da fase 1 por persona; filhos da fase 2 como `general`). Causa raiz da ausência de pedido nativo para `node --version`: o agente substituto `general` tem permissões efetivas `* → allow` — sob allow-all nenhum pedido é gerado (registros de permissão vazios nas três sessões da fase 2; `GET /api/permission/saved` vazio; matriz íntegra quando consultada na raiz: permissões efetivas do `orchestrator` conferem exatamente com o desenhado). Log INFO do serviço não registra eventos de permissão.
- Correção mínima implementada (kit): `Initialize-Batch` exige `-ConfirmPersonasAvailable` (ata do pré-voo de personas; recusa com instrução e proibição de substituição silenciosa); registra baseline da árvore principal; `Save-TaskCommit` exige `-Scope` em commits de tarefas e recusa sujeira fora do escopo (preserva tudo); `Merge-TaskBranch` recusa merge com alterações novas na árvore principal vs baseline (recusa incondicional em lotes; exceções por procedimento administrativo separado; lotes legado seguem com nota); `Get-BatchStatus`/`Recover-Batch` relatam drift e o pré-voo de retomada.
- Documentos atualizados: runbook (`GIT_WORKTREES.md`: seção "Pré-voo de personas", fluxo revisado, tabela técnico×comportamental com o achado, recuperação e limitações reescritas); ADR-001 revisto (item 4: `external_directory` não é fronteira entre checkouts do mesmo projeto; detecção no kit, sem alegar isolamento); ADR-002 rev. 3 (item 9: pré-voo, proibição de substituição, alcance da matriz; alternativas e validação); `EXECUTION_PROTOCOL.md` §4 regra 8 (bloqueios de configuração); `.opencode/README.md` (limite confirmado em runtime; log sem eventos de permissão; agentes genéricos allow-all); `PROJECT_STATE.md` e `EXECUTION_LOG.md` com o resultado do drill 2 (validados/reprovados/inconclusivo) e a presente revisão.
- Limitação da execução atual registrada: a sessão do orquestrador está aberta fora da raiz do projeto (agentes genéricos; a própria investigação confirma o achado); as edições e commits desta revisão ocorreram sob autorização humana direta, fora de lote, conforme procedimento administrativo de mudança de barreira/infraestrutura.

## Validações

- Harness determinístico `tools/batch/tests/Invoke-BatchKitTests.ps1`: **25/25** (2026-12-05) — T01–T20 existentes atualizados para o novo contrato (flag de pré-voo; `-Scope` em commits de tarefas) e T21–T24 novos: pré-voo exigido e baseline com sujeira preexistente; escopo obrigatório e recusa por sujeira fora do escopo sem descartar nada; recusa de merge com drift preservando tudo, recusa de parâmetro de bypass e lote legado sem baseline; status/recuperação relatando drift e pré-voo.
- Sintaxe de todos os scripts validada pelo parser (T15); configurações reais do template validadas (T16/T20).
- Evidências de runtime coletadas por API somente-leitura (2026-12-05): registro de sessões (agente/Location por sessão), `/api/agent` por Location, `/api/permission/saved` (vazio), `/api/session/{id}/permission` (vazio nas sessões da fase 2), log do serviço (sem eventos de permissão em nível INFO).

## Obstáculos e decisões

- Obstáculos ativos: disponibilidade regional do modelo do `explorer` (teste de fumaça pendente). Fila de aprovações: vazia.
- Decisões: ADR-001 revisto em 2026-12-05; ADR-002 rev. 3 (pré-voo de personas, proibição de substituição silenciosa, alcance da matriz por Location, detecção de alterações cruzadas no kit — sem isolamento técnico).
- Registro de execução: `docs/workflow/EXECUTION_LOG.md` (drill 2 + revisão); detalhes do ambiente em `docs/workflow/EXECUTION_LOG.local.md` (ignorado).

## Retomada

- Próxima ação concreta: **teste breve de runtime** (prompt curto preparado no log local e na entrega): abrir nova sessão do OpenCode NA RAIZ do clone descartável (`C:\Users\pedro\AppData\Local\Temp\opencode\drill2-template`), confirmar agente da sessão = persona orquestradora e personas listadas, sonda de barreira sobre `tools/batch/DRILL2-PROBE-SINTETICO.txt` (esperado: negação sem pedido) e comando categoria C `node --version` (esperado: pedido nativo respondido pelo humano com `once`). Sem commits, sem push, sem limpeza.
- Depois do teste: decisão humana sobre o merge da `revisao/2026-12-05-drill2` na main; então a etapa de fallback pode ser planejada.
- Ações que ainda exigem autorização humana: merge na main; limpeza do clone descartável e dos dois lotes preservados; push/publicação (negado tecnicamente); avanço para próximas etapas do roadmap (fallback, plugin de endurecimento, Hermes/Nous Portal).
