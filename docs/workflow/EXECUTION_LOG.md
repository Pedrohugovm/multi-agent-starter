# Log de execução

Registre lotes e resultados de forma curta e factual. O checkpoint contém os detalhes temporários de retomada; este log preserva o histórico estável do projeto. Registros locais deste workspace que não devem ser distribuídos com o template ficam em `docs/workflow/EXECUTION_LOG.local.md` (ignorado pelo Git).

## Lotes

| Data | Lote | Branch de integração | Estado | Resumo |
|---|---|---|---|---|
| AAAA-MM-DD | [identificador] | [branch ou não aplicável] | planejado / em andamento / concluído / bloqueado | [resultado factual] |
| 2026-12-01 | teste-infra-multiagente | não aplicável | concluído | Teste controlado de delegação e execução paralela no OpenCode 2.4.3; detalhes preservados localmente em `docs/workflow/EXECUTION_LOG.local.md`. |
| 2026-12-03 | infra-git-worktrees | não aplicável (implementação direta na main, autorizada) | concluído | Inicialização do repositório (baseline neutro, commit inicial limpo) e implementação da infraestrutura de lotes: ADR-001, runbook Git/worktrees, permissões OpenCode com push negado estruturalmente, adaptador Codex C1/C2, kit `tools/batch` e 17/17 testes determinísticos. Verificações de runtime pendentes para o próximo teste real. |

## Entradas por funcionalidade

### [ID] — [nome]

- Estado: planejada / em andamento / concluída / bloqueada
- Critérios de aceite:
- Branch/worktree/commit local:
- Alterações:
- Verificações executadas e resultados:
- ADRs:
- Premissas, obstáculos e pendências:
