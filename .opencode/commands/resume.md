---
description: Retomar trabalho interrompido após reconciliar checkpoint e workspace real.
agent: orchestrator
---
Leia `AGENTS.md` e `docs/workflow/CHECKPOINT.md`. Compare o checkpoint com os arquivos, Git, branches e worktrees atuais antes de continuar. Em lotes com worktrees, o checkpoint vivo fica no worktree de integração: reconcile com `tools/batch/Recover-Batch.ps1` e `tools/batch/Get-BatchStatus.ps1` antes de qualquer alteração, e confirme overlay de modelos e estado por worktree. Trate checkpoints como orientação potencialmente desatualizada; não descarte ou sobrescreva trabalho não relacionado. Identifique a próxima ação concreta e continue somente se já houver autorização vigente.
