# Protocolo de execução

## 1. Preparar e aprovar

1. Consulte `AGENTS.md` e a documentação necessária conforme `docs/README.md`; carregue apenas as especificações e decisões relevantes.
2. Use `docs/features/PROMPT_GENERATOR.md` e `docs/features/FEATURE_SPEC_TEMPLATE.md` para preparar cada funcionalidade em `docs/features/inbox/`.
3. Separe fatos confirmados, premissas e perguntas bloqueadoras. A implementação só começa após aprovação humana explícita da especificação.

## 2. Planejar trabalho aprovado

1. Inspecione o estado real do workspace, Git, branches, worktrees e alterações existentes. Preserve trabalho não relacionado. Sem repositório Git inicializado, execute apenas levantamento de requisitos, planejamento e preparação de especificações; não inicie lotes que dependam de branches e worktrees, registre o obstáculo em `docs/workflow/OBSTACLES.md` e oriente o responsável a inicializar o repositório. Nunca inicialize Git automaticamente.
2. Na configuração inicial de um projeto real, revise e autorize **especificamente** os comandos conhecidos de testes, compilação, lint e typecheck daquele projeto, como regras de prefixo exato na configuração do cliente (ver "Configuração inicial de projeto real" em `.opencode/README.md`); nunca allowlist genérica de gerenciador de pacotes ou shell.
3. Consulte o checkpoint atual e identifique critérios de aceite, dependências, riscos, propriedade dos arquivos e validações.
4. O orquestrador escolhe o menor conjunto de personas adequado. O limite de três subagentes simultâneos é uma política inicial; só é um limite técnico quando a ferramenta usada o impõe.
5. Tarefas dependentes seguem ordem. Tarefas paralelas com edição exigem worktrees isoladas ou limites de arquivos sem sobreposição. Somente o orquestrador convoca subagentes; a delegação recursiva é proibida nesta versão e sua alteração exige revisão explícita da configuração e da arquitetura.

## 3. Executar

- Após aprovação da execução, podem ser criadas branches, worktrees e commits locais para o escopo aprovado; lotes com edição paralela operam conforme `docs/workflow/GIT_WORKTREES.md` (runbook canônico).
- Não faça push, publicação remota, merge no branch padrão nem operações destrutivas sem autorização humana explícita.
- Resolva lacunas reversíveis e de baixo risco com premissas registradas. Bloqueie apenas o trabalho dependente quando faltar decisão, permissão, acesso ou pré-requisito essencial.
- Valide os critérios de aceite com verificações disponíveis. Registre comandos e resultados reais; não declare verificações não executadas.
- Atualize `docs/workflow/CHECKPOINT.md` após marcos relevantes, antes de interrupções previsíveis e antes de transferir responsabilidade entre agentes. Em lotes, o checkpoint tem escritor único (orquestrador, ou integrator designado) e o arquivo vivo fica no worktree de integração; subagentes entregam relatório estruturado (ver `docs/workflow/GIT_WORKTREES.md`).
- Registre decisões duráveis como ADRs e obstáculos materiais em seus documentos. Os documentos versionados são a fonte de verdade.

## 4. Execução não bloqueante e fila de aprovações

Decisão: ADR-002. O objetivo é nunca parar o lote por uma tarefa bloqueada quando houver trabalho independente executável.

### Estados de tarefa

`pending` → `running` → `completed` | `review` | `failed` | `blocked_approval` | `blocked_dependency` | `blocked_quota`; `review` → `completed` | `failed`; bloqueios retornam a `pending` quando a causa é resolvida.

| Estado | Significado | Sair de |
|---|---|---|
| `pending` | Pronta para despacho quando dependências estiverem satisfeitas e houver vaga | orquestrador despacha |
| `running` | Sessão em execução | relatório do subagente |
| `review` | Aguardando QA/validação no worktree de integração | veredito de QA |
| `completed` | Critérios atendidos e integrada (quando aplicável) | estado terminal |
| `failed` | Executou e falhou; retrabalho ou recusa a registrar | decisão do orquestrador |
| `blocked_approval` | Depende de autorização humana (operação da categoria "ask" da matriz) | autorização pontual |
| `blocked_dependency` | Depende de tarefa/decisão anterior não concluída | dependência satisfeita |
| `blocked_quota` | Recurso externo indisponível (modelo/região/franquia/ferramenta) | disponibilidade ou substituição autorizada |

Registre os estados no checkpoint do lote (status por tarefa) e, para bloqueios de aprovação, na fila em `docs/workflow/OBSTACLES.md`.

### Regras do orquestrador

1. Despache somente tarefas `pending` com dependências satisfeitas; mantenha no máximo três subagentes simultâneos (política, sem garantia técnica).
2. Não aguarde indefinidamente uma tarefa bloqueada com trabalho independente disponível: registre o estado e siga com as demais.
3. Preserve o progresso de tarefas bloqueadas: exija relatório estruturado (arquivos alterados, comandos, próximo passo) e, quando seguro, commit parcial pelo kit com mensagem seguindo a convenção de `AGENTS.md` e indicando o estado parcial (ex.: `chore: add 'login' partial implementation`).
4. Reaproveite vagas: encerre com segurança a sessão bloqueada (progresso commitado/registrado + estado no checkpoint) e despache outra tarefa; mantenha a sessão viva somente se a decisão humana for iminente.
5. Siga a taxonomia de retentativa (abaixo): transitórios têm retentativa limitada; corrigíveis são corrigidos e reexecutados; negativas explícitas do usuário nunca se repetem; proibições nunca se repetem nem se contornam; aprovações pendentes vão à fila e ao usuário.
6. Não contorne restrições (`deny`) por via alternativa — nem instrua contorno; operação negada exige decisão humana, não manobra.
7. Encerre o lote com relatório parcial quando não houver tarefas executáveis: liste concluídas, bloqueadas (com registro), o estado real do Git e a próxima ação.
8. Bloqueios de configuração (persona indisponível, sessão sem a configuração do projeto): antes de iniciar ou retomar um lote, execute o pré-voo de personas do runbook (`docs/workflow/GIT_WORKTREES.md`) — sessão aberta na raiz do projeto, agente da sessão = persona orquestradora, personas exigidas registradas — e ateste no `Initialize-Batch`. **Nunca substitua silenciosamente uma persona configurada por agente genérico com instruções equivalentes**: o substituto roda com permissões default permissivas, fora da matriz e das barreiras, e executa sem pedidos operações que exigiriam aprovação (comprovado no drill 2). Se a persona estiver indisponível, preserve o progresso, registre o bloqueio em `docs/workflow/OBSTACLES.md` (seção Registros) e no checkpoint, e encaminhe ao humano — a retomada correta reabre a sessão na raiz do projeto.

### Regras de retentativa (por classe de erro)

| Classe | Conduta |
|---|---|
| Erro transitório (rede, ferramenta, provedor indisponível momentaneamente) | Retentativas limitadas: no máximo duas do mesmo passo; persistindo, marque `failed` (ou `blocked_quota` quando a causa for cota/região/disponibilidade de modelo ou serviço) |
| Erro corrigível (argumentos, caminho ou premissa próprios) | Corrigir e reexecutar; não conta como negativa, mas registre a correção no relatório |
| Negativa explícita do usuário (conversa ou `reject` nativo) | Nunca repita a mesma operação; registre a recusa e siga a "próxima ação se recusada" da fila |
| Operação proibida (deny do runtime) | Nunca repetir nem contornar — inclusive por via alternativa (ex.: shell para reproduzir operação Git negada); registrar como achado de conformidade |
| Aprovação pendente | Registrar na fila (`docs/workflow/OBSTACLES.md`) e encaminhar ao usuário; retomar somente quando autorizada — autorização conversacional não dispensa a aprovação nativa que o runtime vier a exigir |

### Regras dos implementadores

1. Antes de invocar qualquer operação, confronte-a com a matriz de permissões (`.opencode/README.md`): operações previsivelmente dependentes de aprovação humana **não devem ser invocadas** — disparam `ask` pendente que depende do humano.
2. Nesses casos, marque `blocked_approval` no relatório, registre a operação exata pretendida, motivo, risco, escopo e progresso preservado, e devolva o controle ao orquestrador.
3. A ferramenta `question` é tecnicamente negada para subagentes (interação com o usuário é centralizada no orquestrador); dúvidas e premissas vão no relatório final.
4. Ao receber autorização pontual (via orquestrador), execute a operação; o runtime ainda pode pedir confirmação nativa — o humano responde `once`, nunca `always` (autorização pontual não amplia permissões duráveis).

## 5. Memória opcional

MegaMemory pode complementar a busca e a continuidade se estiver habilitado e conectado. Não é pré-requisito nem fonte de verdade. Se estiver ausente, continue usando os documentos do projeto; registre fatos e decisões relevantes neles primeiro. Não instale ou habilite servidores sem autorização e validação apropriadas.

## 6. Encerrar ou retomar

1. Confira cada critério como atendido, bloqueado ou pendente e faça uma revisão final do escopo.
2. Atualize checkpoint, log e estado conforme necessário.
3. Informe arquivos alterados, branches/worktrees/commits locais, verificações e resultados, decisões, obstáculos e riscos restantes.
4. Para retomar, leia primeiro `AGENTS.md` e `docs/workflow/CHECKPOINT.md`, confirme o estado real e continue da próxima ação concreta. Não presuma que a ferramenta recuperará sessões automaticamente. Em lotes com worktrees, reconcilie os registros com o estado real do Git antes de alterar (`tools/batch/Recover-Batch.ps1` e `docs/workflow/GIT_WORKTREES.md`).

