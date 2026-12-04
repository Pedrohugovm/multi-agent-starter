# multi-agent-starter

Estrutura inicial, independente de produto, linguagem, framework e provedor, para projetos de software desenvolvidos com agentes de IA. O cliente principal pretendido é o OpenCode, mantendo compatibilidade com o Codex. Este repositório contém documentação de processo e adaptadores, sem código de aplicação.

## Escopo atual

**Disponível:** instruções compartilhadas em `AGENTS.md`, personas canônicas, modelos de funcionalidades e ADRs, documentação de execução e retomada, `.gitignore`, adaptador OpenCode (perfis, comandos e permissões de lote), arquivos de configuração/perfis do Codex (com modos de compatibilidade com worktrees C1/C2), repositório local na branch `main`, decisão ADR-001 e runbook de lotes com branches/worktrees (`docs/workflow/GIT_WORKTREES.md`) e kit PowerShell validado em `tools/batch/` (17/17 testes determinísticos).

**Política documentada e tecnicamente configurada:** após a aprovação de uma especificação para execução, os agentes operam lotes com branch de integração `int/<lote>` e worktrees temporários por tarefa, usando os scripts validados do kit; a ÁRVORE PRINCIPAL permanece intocada durante lotes; o checkpoint tem escritor único no worktree de integração. Push e publicação são negados estruturalmente em sessões de agente (regra e policy no `opencode.jsonc`); merge na `main` e operações destrutivas exigem autorização humana explícita.

**Planejado, ainda não implementado:** fallback automático entre provedores, integração com Hermes e Nous Portal, plugin de endurecimento de isolamento por sessão e orquestração multiprocesso no Codex (modo C2). Orquestração e checkpoints são conduzidos por agente e por instruções; não há execução automática em segundo plano. MegaMemory é opcional e não é requisito para usar este template.

## Estrutura

- `AGENTS.md` — regras compartilhadas e links para as fontes relevantes.
- `docs/agents/` — personas canônicas, independentes de ferramenta.
- `docs/product/PRODUCT_CONTEXT.md` — modelo vazio para contexto do produto.
- `docs/features/` — preparação, especificação e execução em lote de funcionalidades.
- `docs/architecture/decisions/` — modelo e decisões arquiteturais do projeto (ADR-001: worktrees por lote).
- `docs/workflow/` — execução, estado, obstáculos, log e checkpoint de retomada; `GIT_WORKTREES.md` é o runbook canônico das operações de lote.
- `tools/batch/` — kit PowerShell de lotes (inicialização, status, commit validado, integração, recuperação, limpeza segura, replicação de overlay) e testes determinísticos.
- `.codex/` — adaptador Codex: oito personas convocáveis em `agents/` e o orquestrador representado pela sessão principal; formato, modos C1/C2 e diferenças funcionais em `.codex/README.md`.
- `opencode.jsonc` e `.opencode/` — adaptador OpenCode compartilhado, perfis e comandos; `.opencode/opencode.jsonc` é uma sobreposição local de modelos/área de worktrees ignorada pelo Git, com exemplo versionável em `.opencode/opencode.models.example.jsonc`.

Consulte `docs/README.md` para encontrar apenas a documentação necessária a cada tarefa.

## Pré-requisitos

- Git é o sistema de versionamento previsto. O responsável pelo projeto deve inicializar ou criar o repositório durante a configuração; este template não o inicializa automaticamente. Sem repositório, apenas levantamento de requisitos, planejamento e preparação de especificações podem prosseguir; lotes que dependam de branches e worktrees não são iniciados, o obstáculo é registrado e o responsável é orientado a inicializar o repositório.
- Instale separadamente o cliente de desenvolvimento escolhido. Há configurações do Codex e do OpenCode. O OpenCode foi configurado para uso local; o template não fixa provedores, modelos ou credenciais.
- Nenhuma linguagem, runtime, framework, gerenciador de pacotes ou executor de testes é imposto.
- MegaMemory é opcional. Sua configuração MCP existente para Codex está desativada por padrão; habilitá-la requer Node.js/npm e acesso ao pacote configurado. O fluxo-base não depende dela.

## Fluxo pretendido

1. Preencha o contexto do produto e esclareça objetivos, atores, regras, restrições e perguntas abertas.
2. Prepare as especificações de funcionalidades e obtenha aprovação humana antes da implementação.
3. Para trabalho aprovado, o orquestrador identifica dependências e convoca apenas os papéis necessários. Edições paralelas seguem `docs/workflow/GIT_WORKTREES.md`: worktree e branch por tarefa, propriedade de arquivos sem sobreposição e commits/integração por scripts validados.
4. Implemente e valide os critérios de aceite; o checkpoint (escritor único) acompanha o lote no worktree de integração.
5. Registre decisões e obstáculos, integre o trabalho local e valide o resultado combinado (QA) antes da revisão humana.
6. Solicite autorização explícita antes de publicação externa, merge na main ou limpeza com trabalho não preservado.

Os comandos OpenCode acionam os fluxos documentados, mas a coordenação é executada pelo agente. Somente o orquestrador convoca subagentes; a delegação recursiva é proibida nesta versão e sua alteração exige revisão explícita da configuração e da arquitetura. A política de até três subagentes simultâneos não é tecnicamente imposta no OpenCode (o Codex impõe três threads por sessão); não há detecção automática de checkpoints nem fallback de provedor. Consulte `.opencode/README.md` para configuração local de modelos e limites do adaptador, `.codex/README.md` para os modos do Codex e `docs/workflow/GIT_WORKTREES.md` para as operações de lote e suas limitações.


