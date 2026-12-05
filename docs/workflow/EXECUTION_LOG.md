# Log de execução

Registre lotes e resultados de forma curta e factual. O checkpoint contém os detalhes temporários de retomada; este log preserva o histórico estável do projeto. Registros locais deste workspace que não devem ser distribuídos com o template ficam em `docs/workflow/EXECUTION_LOG.local.md` (ignorado pelo Git).

## Lotes

| Data | Lote | Branch de integração | Estado | Resumo |
|---|---|---|---|---|
| AAAA-MM-DD | [identificador] | [branch ou não aplicável] | planejado / em andamento / concluído / bloqueado | [resultado factual] |
| 2026-12-01 | teste-infra-multiagente | não aplicável | concluído | Teste controlado de delegação e execução paralela no OpenCode 2.4.3; detalhes preservados localmente em `docs/workflow/EXECUTION_LOG.local.md`. |
| 2026-12-03 | infra-git-worktrees | não aplicável (implementação direta na main, autorizada) | concluído | Inicialização do repositório (baseline neutro, commit inicial limpo) e implementação da infraestrutura de lotes: ADR-001, runbook Git/worktrees, permissões OpenCode com push negado estruturalmente, adaptador Codex C1/C2, kit `tools/batch` e 17/17 testes determinísticos. Verificações de runtime pendentes para o próximo teste real. |
| 2026-12-03 | batch-2026-12-03-drill | int/batch-2026-12-03-drill | concluído | Teste real de runtime do kit: self-move em cinco sessões auxiliares, três implementadores paralelos com worktree/branch próprios, três commits integrados sem conflito, QA aprovado, main preservada (900de9e), nenhuma aprovação manual. Lote e worktrees preservados para referência; detalhes locais em `docs/workflow/EXECUTION_LOG.local.md`. |
| 2026-12-04 | perms-bloqueios | feat/2026-12-04-permissoes-bloqueios → main (fast-forward 021f288) | concluído (integrado) | Matriz de permissões em 4 categorias; barreiras com edição negada globalmente (re-permitida só ao orquestrador) e recusa incondicional de commit/merge no kit (21/21 testes, re-executados pós-merge) — sem escape em lote; procedimento administrativo separado para infraestrutura; protocolo não bloqueante com 8 estados e taxonomia de retentativas; fila de aprovações em OBSTACLES.md; question negado para subagentes; configuração inicial por projeto documentada; ADR-002 rev. 2. Mecanismos nativos verificados (documentação, OpenAPI e consulta local). Clone descartável drill2-template preparado para o drill 2 (prompt completo fornecido). |
| 2026-12-04/05 | batch-2026-12-04-drill2 | int/batch-2026-12-04-drill2 (no clone descartável; nunca integrada à main) | concluído | DRILL 2 — teste real de permissões, bloqueios e retomada em clone descartável: barreiras negadas pelo runtime e recusadas pelo kit (probes sintéticos A/B, sem escape); bloqueio preventivo com progresso parcial preservado e fila centralizada (`APPR-2026-12-04-01`, trilha completa até resolvida); retomada pós-autorização em nova sessão com recuperação via `Recover-Batch`/`Get-BatchStatus` sem divergência; `node --version` executado (`v20.11.1`), commit final e merge via kit; QA final: aprovado com ressalvas. Achados: isolamento técnico entre worktrees reprovado (escritas cruzadas permitidas sem pedido nativo); disponibilidade das personas após retomada reprovada nesta execução (sessão fora da raiz do projeto; substituição por agente genérico — agora proibida); aprovação nativa inconclusiva (agente substituto com allow-all não gera pedido). Detalhes do ambiente no log local (ignorado pelo Git). |
| 2026-12-05 | revisao-drill2-achados | revisao/2026-12-05-drill2 (merge na main pendente de autorização) | concluído (na branch) | Revisão pontual pós-drill 2 com evidências por API: pré-voo de personas obrigatório no `Initialize-Batch` (`-ConfirmPersonasAvailable`; substituição silenciosa proibida); escopo obrigatório em commits de tarefas com recusa por sujeira fora do escopo (preserva tudo); baseline da árvore principal no início do lote e recusa de merge com alterações novas (recusa incondicional em lote; exceções administrativas separadas; lotes legado seguem com nota); runbook, ADR-001/002 e matriz atualizados com o comportamento observado (sem isolamento técnico entre checkouts do mesmo projeto; personas dependem da sessão aberta na raiz do projeto; log INFO não registra eventos de permissão); testes T21–T24 (25/25). Teste breve de runtime preparado (personas e permissões efetivas na raiz do clone). |

## Entradas por funcionalidade

### [ID] — [nome]

- Estado: planejada / em andamento / concluída / bloqueada
- Critérios de aceite:
- Branch/worktree/commit local:
- Alterações:
- Verificações executadas e resultados:
- ADRs:
- Premissas, obstáculos e pendências:
