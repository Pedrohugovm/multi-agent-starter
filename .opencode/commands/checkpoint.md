---
description: Atualizar o checkpoint com progresso e estado confirmado para uma retomada segura.
agent: orchestrator
---
Leia `AGENTS.md` e `docs/workflow/CHECKPOINT.md`; confira o estado real antes de registrar. Atualize somente fatos confirmados, tarefas pendentes, validações executadas, obstáculos, decisões e próxima ação concreta. Escritor único: em lote com worktrees, o orquestrador (ou integrator explicitamente designado) atualiza o arquivo vivo no worktree de integração com identificador do lote, commit base, branch de integração, tarefas, worktrees, branches/commits, status, validações, bloqueios e próxima ação (`docs/workflow/GIT_WORKTREES.md`). Não inclua credenciais, dados privados ou suposições como fatos.
