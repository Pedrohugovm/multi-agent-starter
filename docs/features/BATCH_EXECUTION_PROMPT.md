# Prompt para executar um lote aprovado

Use este prompt somente depois que as especificações em `docs/features/inbox/` tiverem sido revisadas e aprovadas para execução.

---

Leia `AGENTS.md`, `docs/workflow/EXECUTION_PROTOCOL.md`, o checkpoint existente e somente as especificações/decisões relevantes. Execute o escopo aprovado com autonomia conforme o protocolo.

Antes de implementar, inspecione o estado real do workspace e do Git, preserve alterações existentes, liste critérios de aceite, dependências, riscos, validações e propriedade dos arquivos. Planeje a sequência e delegue somente partes independentes que se beneficiem da delegação.

Durante a execução, mantenha tarefas dependentes em ordem; isole trabalho paralelo por worktree ou propriedade de arquivos conforme `docs/workflow/GIT_WORKTREES.md` (branch `int/<lote>`, worktree por tarefa, commits e integração via scripts validados de `tools/batch/`). Atualize `docs/workflow/CHECKPOINT.md` em marcos, antes de interrupções previsíveis e antes de handoffs, com escritor único no worktree de integração. Use o mínimo de personas necessárias; somente o orquestrador convoca subagentes e a delegação recursiva é proibida nesta versão.

Use MegaMemory apenas se já estiver configurado e conectado; não é requisito e não substitui documentos versionados. Registre decisões duráveis, obstáculos materiais, validações reais e progresso.

Ao concluir, integre apenas o trabalho autorizado em branch local apropriada, sem push/publicação remota/merge no branch padrão sem autorização. Revise o resultado e informe entregas, bloqueios, branches/commits, verificações e riscos restantes. Não declare concluído o que não foi implementado ou verificado.
