---
description: Executar um lote previamente aprovado pelo usuário.
agent: orchestrator
---
Leia `AGENTS.md`, `docs/workflow/EXECUTION_PROTOCOL.md`, `docs/workflow/GIT_WORKTREES.md`, o checkpoint e as especificações aprovadas aplicáveis. Esta chamada autoriza execução apenas do lote e escopo que o usuário identificou como aprovado. Se não for possível confirmar essa aprovação, pare antes de editar e solicite esclarecimento. Inspecione o estado real, inicialize o lote com `tools/batch/Initialize-Batch.ps1`, atribua propriedade, delegue no máximo três tarefas simultâneas com worktree/branch atribuídos, mantenha o checkpoint como escritor único no worktree de integração, integre via `tools/batch/Merge-TaskBranch.ps1` e valide com QA. Limpeza somente com `tools/batch/Remove-BatchWorktrees.ps1` após validação; o branch de integração aguarda decisão humana. Relate fatos observados.
