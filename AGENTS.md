# Instruções compartilhadas do projeto

Este arquivo é o ponto de entrada compartilhado para ferramentas de desenvolvimento agêntico. Mantenha aqui as regras independentes de ferramenta; configurações específicas ficam nos diretórios dos respectivos adaptadores. As responsabilidades canônicas das personas estão em `docs/agents/`.

## Escopo e fontes de verdade

- Mantenha o template independente de produto, linguagem, framework e provedor de IA.
- Os documentos versionados do projeto são a fonte de verdade para contexto do produto, requisitos aprovados, decisões, progresso e checkpoints.
- Leia somente os documentos necessários à tarefa. Consulte `docs/README.md` para o mapa; não carregue toda a documentação por padrão.
- Use `docs/product/PRODUCT_CONTEXT.md` para o contexto confirmado do produto. Não invente fatos; diferencie fatos confirmados, premissas e perguntas abertas.
- Especificações de funcionalidades aprovadas ficam em `docs/features/inbox/`. Preserve seus requisitos originais durante a implementação.
- Registre decisões arquiteturais duráveis em `docs/architecture/decisions/` e obstáculos materiais em `docs/workflow/OBSTACLES.md`.

## Execução do trabalho

- Antes de alterar arquivos, inspecione os documentos relevantes e o estado atual do workspace. Preserve trabalho não relacionado.
- Siga a especificação aprovada. Resolva lacunas reversíveis e de baixo risco com premissas conservadoras explícitas; bloqueie somente o trabalho dependente quando faltar decisão, acesso, permissão ou pré-requisito essencial.
- Após aprovação de uma especificação para execução, trabalhe com autonomia dentro do escopo. Respeite dependências e defina propriedade clara ou isolamento antes de editar arquivos em paralelo.
- Mantenha execução não bloqueante (`docs/workflow/EXECUTION_PROTOCOL.md`): priorize tarefas disponíveis cujas dependências estejam satisfeitas, registre bloqueios por estado, preserve o progresso de tarefas bloqueadas e não aguarde indefinidamente aprovações quando houver trabalho independente executável; autorizações pontuais do usuário não ampliam as permissões do runtime.
- Use `docs/agents/` como orientação canônica dos papéis. O orquestrador delega somente quando a complexidade ou a independência das tarefas justificar. Somente o orquestrador convoca subagentes; a delegação recursiva é proibida nesta versão do template e sua alteração exige revisão explícita da configuração e da arquitetura.
- Valide as alterações com verificações relevantes disponíveis. Relate somente verificações executadas e seus resultados; não afirme que verificações não executadas passaram.
- Atualize `docs/workflow/CHECKPOINT.md` após marcos relevantes, antes de interrupções previsíveis e antes de transferir trabalho a outro agente. Registre informação suficiente para retomar a partir de uma próxima ação concreta.

## Git e ações externas

- Git é o sistema de versionamento padrão. Após autorização da execução, agentes podem criar branches, worktrees e commits locais necessários ao trabalho aprovado.
- Lotes com edição paralela seguem o runbook canônico `docs/workflow/GIT_WORKTREES.md` (decisão: `docs/architecture/decisions/ADR-001-worktrees-paralelos.md`): worktrees temporários por tarefa, branch de integração `int/<lote>`, commits e integração por scripts validados de `tools/batch/`, checkpoint com escritor único no worktree de integração e área de worktrees externa ao projeto.
- Sem repositório inicializado, execute apenas levantamento de requisitos, planejamento e preparação de especificações; não inicie lotes que dependam de branches e worktrees, registre o obstáculo em `docs/workflow/OBSTACLES.md` e oriente o responsável a inicializar o repositório. Nunca inicialize Git automaticamente.
- Push, publicação remota, merge no branch padrão e operações destrutivas exigem autorização humana explícita.
- Nunca versione credenciais, arquivos reais de ambiente, dados privados do usuário, bancos locais, logs, caches ou estado de sessão de agentes. Siga `.gitignore` e revise os arquivos preparados antes de um commit.

### Convenção de mensagens de commit

- Formato: `<prefix>: <message>`, com prefixos permitidos `feat`, `fix` ou `chore` — extensível apenas com aprovação explícita do mantenedor; sem escopo entre parênteses por padrão (use `fix: adjust QA workflows`, não `fix(qa): ...`).
- Idioma inglês, no modo infinitivo/imperativo (`add`, `adjust`, `remove`, `update`, `refactor`, `document`); primeira letra após `: ` em minúscula e sem ponto final.
- Destaques de termos, arquivos, comandos ou identificadores dentro da mensagem usam aspas simples `'...'`.
- Exemplos válidos: `feat: add 'playwright-qa' skill with three modes`; `fix: adjust QA workflows`; `chore: update models example in '.opencode/opencode.models.example.jsonc'`.
- Não reescreva commits anteriores (`rebase`/`amend` de commits já publicados é proibido); a convenção vale para commits novos.

## Integração de memória opcional

MegaMemory é opcional e complementar. Os documentos do projeto continuam sendo a fonte de verdade, e o trabalho deve prosseguir normalmente quando MegaMemory estiver indisponível. Consulte-o somente quando estiver configurado e conectado; registre primeiro o conhecimento durável verificado nos documentos do projeto. Não trate um servidor indisponível como bloqueio por si só.

## Referências

- Responsabilidades dos agentes: `docs/agents/`
- Mapa de documentação: `docs/README.md`
- Contexto do produto: `docs/product/PRODUCT_CONTEXT.md`
- Preparação de funcionalidades: `docs/features/README.md` e `docs/features/PROMPT_GENERATOR.md`
- Processo de execução: `docs/workflow/EXECUTION_PROTOCOL.md`
- Operações de lote com branches/worktrees: `docs/workflow/GIT_WORKTREES.md`
- Retomada: `docs/workflow/CHECKPOINT.md`
- Configuração por ferramenta: `.opencode/` e `.codex/`, quando presentes
