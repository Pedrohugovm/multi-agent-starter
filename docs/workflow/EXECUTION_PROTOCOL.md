# Protocolo de execução

## 1. Preparar e aprovar

1. Consulte `AGENTS.md` e a documentação necessária conforme `docs/README.md`; carregue apenas as especificações e decisões relevantes.
2. Use `docs/features/PROMPT_GENERATOR.md` e `docs/features/FEATURE_SPEC_TEMPLATE.md` para preparar cada funcionalidade em `docs/features/inbox/`.
3. Separe fatos confirmados, premissas e perguntas bloqueadoras. A implementação só começa após aprovação humana explícita da especificação.

## 2. Planejar trabalho aprovado

1. Inspecione o estado real do workspace, Git, branches, worktrees e alterações existentes. Preserve trabalho não relacionado. Sem repositório Git inicializado, execute apenas levantamento de requisitos, planejamento e preparação de especificações; não inicie lotes que dependam de branches e worktrees, registre o obstáculo em `docs/workflow/OBSTACLES.md` e oriente o responsável a inicializar o repositório. Nunca inicialize Git automaticamente.
2. Consulte o checkpoint atual e identifique critérios de aceite, dependências, riscos, propriedade dos arquivos e validações.
3. O orquestrador escolhe o menor conjunto de personas adequado. O limite de três subagentes simultâneos é uma política inicial; só é um limite técnico quando a ferramenta usada o impõe.
4. Tarefas dependentes seguem ordem. Tarefas paralelas com edição exigem worktrees isoladas ou limites de arquivos sem sobreposição. Somente o orquestrador convoca subagentes; a delegação recursiva é proibida nesta versão e sua alteração exige revisão explícita da configuração e da arquitetura.

## 3. Executar

- Após aprovação da execução, podem ser criadas branches, worktrees e commits locais para o escopo aprovado; lotes com edição paralela operam conforme `docs/workflow/GIT_WORKTREES.md` (runbook canônico).
- Não faça push, publicação remota, merge no branch padrão nem operações destrutivas sem autorização humana explícita.
- Resolva lacunas reversíveis e de baixo risco com premissas registradas. Bloqueie apenas o trabalho dependente quando faltar decisão, permissão, acesso ou pré-requisito essencial.
- Valide os critérios de aceite com verificações disponíveis. Registre comandos e resultados reais; não declare verificações não executadas.
- Atualize `docs/workflow/CHECKPOINT.md` após marcos relevantes, antes de interrupções previsíveis e antes de transferir responsabilidade entre agentes. Em lotes, o checkpoint tem escritor único (orquestrador, ou integrator designado) e o arquivo vivo fica no worktree de integração; subagentes entregam relatório estruturado (ver `docs/workflow/GIT_WORKTREES.md`).
- Registre decisões duráveis como ADRs e obstáculos materiais em seus documentos. Os documentos versionados são a fonte de verdade.

## 4. Memória opcional

MegaMemory pode complementar a busca e a continuidade se estiver habilitado e conectado. Não é pré-requisito nem fonte de verdade. Se estiver ausente, continue usando os documentos do projeto; registre fatos e decisões relevantes neles primeiro. Não instale ou habilite servidores sem autorização e validação apropriadas.

## 5. Encerrar ou retomar

1. Confira cada critério como atendido, bloqueado ou pendente e faça uma revisão final do escopo.
2. Atualize checkpoint, log e estado conforme necessário.
3. Informe arquivos alterados, branches/worktrees/commits locais, verificações e resultados, decisões, obstáculos e riscos restantes.
4. Para retomar, leia primeiro `AGENTS.md` e `docs/workflow/CHECKPOINT.md`, confirme o estado real e continue da próxima ação concreta. Não presuma que a ferramenta recuperará sessões automaticamente. Em lotes com worktrees, reconcilie os registros com o estado real do Git antes de alterar (`tools/batch/Recover-Batch.ps1` e `docs/workflow/GIT_WORKTREES.md`).

