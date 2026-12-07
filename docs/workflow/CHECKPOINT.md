# Checkpoint de execução

Atualize este documento nos marcos relevantes, antes de interrupções previsíveis e antes de transferir responsabilidades. Mantenha informações suficientes para retomar o trabalho sem depender do histórico da sessão. Os documentos versionados são a fonte de verdade; não inclua credenciais, dados pessoais ou dumps de contexto privado. Em lotes com worktrees, o checkpoint vivo do lote fica no worktree de integração (ver `docs/workflow/GIT_WORKTREES.md`).

## Identificação

- Etapa: **encerramento da infraestrutura** — autonomia operacional integrada à main; fallback de modelos e franquias implementados; inicialização segura documentada.
- Especificações aprovadas: instrução humana de 2026-12-06 (autonomia operacional, com auditoria de atritos) e revisão de aprovação de 2026-12-07 (restrições pontuais: `opencode api` limitado a consultas de fallback/recuperação + switchModel; Remove-Item destrutivo e credenciais por cmdlets negados; orquestrador instruído ao fallback autônomo; Start-OpenCode com `-SessionId` validado por Location e caminho explícito; integração por fast-forward autorizada e executada; limpeza de aprovações salvas aplicada).
- Estado: **concluída** — main em `4063be0` (fast-forward `21e5392..abbb397` + complemento de rotina); 26/26 testes determinísticos (executados após cada ajuste); configuração nova confirmada carregada em runtime (`GET /api/agent/orchestrator?location…`); aprovações salvas deste Location limpas (`GET /api/permission/saved?location…` → vazio; 34 entradas removidas conforme APPR-2026-12-06-01 resolvida). Próxima etapa: produtos reais.
- Atualizado em: 2026-12-07 (fuso -03:00).
- Responsável atual: orquestrador (OpenCode 2.4.3, GLM-5.3), sessão aberta na raiz do projeto.

## Branches e worktrees

- Branch-base: main em `21e5392` (revisão drill 2 integrada por fast-forward; sem remoto; push negado).
- **Integrada:** `impl/2026-12-06-autonomia-permissoes-fallback` → main por fast-forward (`21e5392..abbb397`; 5 commits: matriz de autonomia + ADR-002 rev. 4 + T25, runbook de fallback + Start-OpenCode + registros, restrições de `opencode api`/Remove-Item/credenciais + persona instruída, papel autônomo do orquestrador + script com `-SessionId`, retorno à main re-permitido por perfil do orquestrador); complemento pós-merge `4063be0` (rotina `Select-Object *`/`Get-Date *` como substituição adequada antes da limpeza das saved).
- Lotes preservados (não remover sem autorização específica): `batch-2026-12-03-drill` (worktrees em `~/opencode-worktrees/multi-agent-start-e6aca6/`) e `batch-2026-12-04-drill2` (worktrees em `~/opencode-worktrees/drill2-template-17c2ca/`; int em `5edd97f`; clone descartável preservado em `C:\Users\pedro\AppData\Local\Temp\opencode\drill2-template`).
- Área de worktrees do template: `~/opencode-worktrees/multi-agent-start-e6aca6` (overlay local com `worktree.directory`).

## Progresso

- Diagnóstico da inconsistência de permissões (2026-12-06, evidências em registros/EXECUTION_LOG): o `ask` funciona quando emitido (webfetch e external_directory respondidos no dia); os `deny` funcionam com personas íntegras (sonda de barreira → `permission.rejected` na validação final); o scanner de shell do V2.4.3 executa sem pedido comandos que não decompõe em recursos (`node --version` reproduzido sem ask em sessão primária e em subagente, `created→ran ≈ +4–5 ms`); aprovações salvas resolvem `ask` por fallback (`shell: opencode *`); **projectID compartilhado entre checkouts do mesmo repositório** (raiz/clone/worktrees compartilham saved approvals).
- Auditoria de atritos: ~20 saved approvals amplas acumuladas entre 12-03 e 12-06 (git add/commit/merge/switch/worktree, opencode, npx vitest, Get-Content e outros) + pedidos recorrentes de webfetch/external_directory — supervisão humana de minutos, incompatível com o objetivo de autonomia.
- Implementada a matriz de autonomia (ADR-002 rev. 4): `opencode.jsonc` com grupos (A) autônomas — git rotineiro (add/commit/branch/switch/checkout/stash list), PowerShell de arquivos, pilha de desenvolvimento padrão (node/npm/npx/pnpm/yarn/python/pip/pytest/ruff/dotnet/cargo/go/deno/bun/make), consultas `opencode api/models/stats`, webfetch/websearch; (B) residuais em ask — shell não-coberto (escrita por shell, git fetch/pull/rebase/merge direto, worktree add/remove direto), MCP, geração de mídia, external_directory; (C) proibidas sem pedido — push (regra+policy), git destrutivo (clean/reset --hard/restore/checkout --/stash drop/stash clear/branch -D), checkout da main (switch/checkout main*), Code Mode, credenciais, barreiras de edição, question para subagentes, delegação recursiva. Matriz canônica reescrita em `.opencode/README.md`.
- Fallback/franquias/inicialização implementados: `docs/workflow/MODEL_FALLBACK.md` (medidores locais `GET /api/experimental/usage/limits` + endpoint público `/inference/go/v1/usage`; tabela de alternativas Go por persona; procedimentos de troca por sessão — `/models`, `POST /api/session/{id}/model`, `opencode run --session --model`; falha do próprio orquestrador; bloqueio recuperável; Extra Usage OFF); `tools/Start-OpenCode.ps1` (inicialização sempre-na-raiz validada, sessão nova por padrão); `.opencode/opencode.models.example.jsonc` com alternativas documentadas.
- Harness: novo caso T25 (matriz de autonomia — allowlists presentes, destrutivos negados **após** os allows, integração/worktree direto não-allowlistados, catch-all e external_directory em ask) — total 26 casos.

## Validações

- Harness determinístico `tools/batch/tests/Invoke-BatchKitTests.ps1`: **26/26** (2026-12-06) — T01–T24 inalterados (drill 2) + T25 novo; T16/T20 permanecem válidos (push deny, kit, barreiras por perfil, overlay com 9 personas, JSONC válido).
- Evidências de runtime da investigação (2026-12-06): `/api/agent?location…` (matriz íntegra no clone), transcripts com `time.ran−time.created` (ask pendente vs. execução direta), `/api/permission/saved?location…` (auditoria dos atritos com timestamps), `/api/experimental/usage/limits` (franquias Go ao vivo: rolling 6%, semanal 48%, mensal 24%), depoimento humano (asks respondidos com once/always no mesmo dia).
- Verificações de runtime pendentes (teste breve, clone descartável, pós-merge): sessão na raiz com personas; sonda de barreira negada sem pedido; comando da categoria B gerando pedido respondido com `once`; recarga de configuração/overlay após `session_move`.

## Obstáculos e decisões

- Obstáculos ativos: disponibilidade regional do modelo do `explorer` (teste de fumaça pendente). Fila de aprovações: ver `docs/workflow/OBSTACLES.md` (limpeza de saved amplas **após o merge** — condição explícita do ADR-002 rev. 4).
- Decisões: ADR-002 rev. 4 (autonomia operacional; riscos aceitos: pilha de desenvolvimento executa código arbitrário, contenção por Git/checkpoints/QA; `git add/commit` liberados tornam possível commitar deleção de barreira por agente comprometido que já tenha contornado a negação de edição — camadas: kit recusa commit/merge de barreira, drift-check, QA, merge humano, Git recupera).
- Registro de execução: `docs/workflow/EXECUTION_LOG.md`; detalhes do ambiente em `docs/workflow/EXECUTION_LOG.local.md` (ignorado).

## Retomada

- Próxima ação concreta: **validação breve de runtime** (prompt preparado na entrega de 2026-12-07; sem novos prompts de IA executados nesta etapa): abrir sessão nova com `tools\Start-OpenCode.ps1`, confirmar operações Git rotineiras sem aprovação, consulta de franquia sem aprovação, delegação às personas corretas, troca de sessão para modelo autorizado preservando a persona, e sonda de barreira (arquivo de infraestrutura negado sem pedido). O teste abrangente de autonomia acontece no primeiro produto real.
- Depois: desenvolvimento do primeiro produto real (o ciclo completo sem supervisão contínua é o critério de sucesso); a validação de fumaça do `explorer`/fallback entra no fluxo quando pertinente.
- Ações que ainda exigem autorização humana: limpeza do clone descartável e dos dois lotes preservados; push/publicação (negado tecnicamente); remoção de permissões rotineiras da matriz (sempre com substituição adequada).
