# Lotes com branches e worktrees (runbook canônico)

Este é o runbook canônico das operações Git de lote do template. Perfis, comandos e adaptadores apontam para aqui; não duplique estas regras em outros arquivos. Decisão arquitetural: `docs/architecture/decisions/ADR-001-worktrees-paralelos.md`.

Os scripts referenciados estão em `tools/batch/` e são **mecanismos de apoio e validação** — não são sandbox: o runtime e o sistema operacional permanecem capazes de contorná-los. Fronteiras reais de execução são as permissões do runtime (OpenCode/Codex) e o sandbox do processo; veja "Técnico x comportamental".

## Papéis

- **Orquestrador**: único escritor do checkpoint global do lote; planeja tarefas, propriedade de arquivos e dependências; convoca subagentes (max. 3 simultâneos, política); nunca convoca a si mesmo para operações destrutivas.
- **Subagentes implementadores** (`developer`, `backend_developer`, `frontend_developer`): trabalham somente no worktree e nos arquivos atribuídos; entregam relatório estruturado; não editam o checkpoint compartilhado.
- **Integrator**: integra somente via script validado, a partir do worktree de integração; pode atualizar o checkpoint quando explicitamente designado (sem concorrência com o orquestrador).
- **QA**: valida o resultado integrado no worktree de integração; não corrige código de produto.

## Pré-voo de personas (antes de iniciar ou retomar um lote)

Achado do drill 2 (`batch-2026-12-04-drill2`, 2026-12-04/05): a sessão de retomada foi aberta no diretório **pai** do projeto e o runtime respondeu `Unknown agent: backend_developer` ao despacho da persona. A descoberta de configuração do OpenCode caminha da raiz do sistema de arquivos **até o diretório do Location** e não varre subpastas: a configuração do projeto (`opencode.jsonc` + `.opencode/agents/`) só carrega em sessões abertas **na raiz do checkout**. Sessão fora da raiz roda com agentes genéricos do harness — permissões default permissivas (`* → allow`), sem personas, sem a matriz de categorias e sem barreiras. A substituição ad hoc de persona por agente genérico com instruções equivalentes no prompt **contorna as fronteiras de permissão do perfil** e é **proibida** (foi o que de fato ocorreu na fase 2 do drill: `node --version` executou sem pedido nativo porque o agente substituto tem allow-all).

Antes de `Initialize-Batch` ou de retomar um lote, o orquestrador verifica e registra no checkpoint:

1. Sessão aberta na raiz do checkout (Location = raiz do projeto), não em pasta pai.
2. Agente da própria sessão = persona orquestradora: `opencode api get /api/session/$env:OPENCODE_SESSION_ID` → campo `agent` deve responder a persona, não `build`/`general` (evidência drill 2: sessão correta respondeu `orchestrator`; sessão na pasta pai respondeu `build`).
3. Personas exigidas registradas no runtime: `opencode api get "/api/agent?location[directory]=<raiz>"` deve listar as personas do lote (atenção: a primeira consulta de um Location ainda não carregado pode retornar vazio — reconsulte ou confirme pelo agente da sessão).

Se qualquer verificação falhar: **não** inicie/retome o lote e **não** substitua a persona; preserve o progresso existente, registre o bloqueio de configuração em `docs/workflow/OBSTACLES.md` (seção Registros, estado `bloqueando`) e no checkpoint, e encaminhe ao humano — a retomada correta reabre a sessão na raiz do projeto. O `Initialize-Batch` exige a ata explícita `-ConfirmPersonasAvailable` após essa verificação; o `Recover-Batch` lembra o pré-voo na saída. Autorização de lote não cobre sessão aberta fora da raiz: as permissões que sustentam o lote não estão carregadas.

## Convenções de identificação e nomenclatura

| Elemento | Regra | Exemplo |
|---|---|---|
| Lote (BatchId) | `batch-AAAA-MM-DD-<slug>`, data válida, só minúsculas, dígitos e hífen, sem hífen nas pontas, max. 60 caracteres | `batch-2026-12-05-auth` |
| Tarefa (slug) | `^[a-z0-9]+(-[a-z0-9]+)*$`, max. 30 caracteres, nunca `int` | `login` |
| Branch de integração | `int/<BatchId>` | `int/batch-2026-12-05-auth` |
| Branch de tarefa | `task/<BatchId>/<slug>` | `task/batch-2026-12-05-auth/login` |
| Worktree de integração | `<área>/<BatchId>-int` | …`/batch-2026-12-05-auth-int` |
| Worktree de tarefa | `<área>/<BatchId>-<slug>` | …`/batch-2026-12-05-auth-login` |

**Área de worktrees** (fora da árvore do projeto, por checkout):

```
$HOME/opencode-worktrees/<identificador-do-projeto>/
```

- `identificador-do-projeto` = `<slug-do-nome-da-pasta>-<6 hex do SHA-256 do caminho absoluto do checkout principal em minúsculas>`. Ex.: `multi-agent-start-3f2a1b`. O sufixo derivado do caminho garante unicidade entre projetos, inclusive entre dois repositórios com o mesmo nome; nenhum caminho absoluto pessoal é gravado em arquivo versionado.
- O parâmetro opcional `-WorktreeArea <caminho>` dos scripts sobrepõe a área para testes ou local alternativo; o padrão é sempre a fórmula acima.
- `worktree.directory` do OpenCode para este checkout fica no overlay local `.opencode/opencode.jsonc` (ignorado pelo Git), apontando para a mesma área; o template versionado não fixa caminho.

Regras gerais: sem sobreposição de arquivos entre tarefas paralelas; tarefas dependentes executam em sequência; quando a sobreposição for inevitável, una as tarefas ou serialize-as.

## Fluxo do lote

1. **Aprovação**: o humano autoriza expressamente o lote e o escopo. Sem autorização, nada abaixo é executado.
2. **Inspecionar estado**: worktree principal limpo ou com alterações do usuário registradas (não descartadas); `main` no estado esperado; sem lote ativo conflitante.
3. **Inicializar** (orquestrador, a partir da árvore principal):

   ```
   powershell -NoProfile -ExecutionPolicy Bypass -File tools/batch/Initialize-Batch.ps1 -BatchId batch-2026-12-05-auth -Tasks login,perfil -ConfirmPersonasAvailable
   ```

   Cria `int/<BatchId>` e `task/.../<slug>` a partir do mesmo commit base (HEAD da `main` por padrão; `-BaseRef` para outro ancestral), cria os worktrees na área, replica o overlay de modelos para cada worktree, registra o **baseline da árvore principal** (estado corrente, inclusive sujeira preexistente do usuário, para detecção posterior de alterações cruzadas) e imprime a base e os caminhos. Recusa identificadores inválidos, colisões de branch/worktree, overlay inválido (o lote não inicia com modelos não configurados ou de provedor não autorizado) e a invocação **sem** `-ConfirmPersonasAvailable` (pré-voo de personas, ver seção própria). Idempotente: se o lote já existe completo com a mesma base e as mesmas tarefas, relata "já inicializado" sem alterar nada.
4. **Delegar** (max. 3 simultâneos): cada prompt de subagente contém o worktree designado, a branch, os arquivos atribuídos, os critérios e o formato de relatório. O subagente deve mover a própria sessão para o worktree designado (ferramenta `opencode_session_move`) **antes de editar**; sem o self-move, as edições gravariam na árvore principal e a tarefa deve ser interrompida e refeita. Verificação de runtime pendente: disponibilidade do self-move para cada perfil e se a fronteira de permissões passa a seguir o novo Location.
5. **Executar tarefas**: edições apenas nos arquivos atribuídos; commits locais por tarefa:

   ```
   powershell -NoProfile -ExecutionPolicy Bypass -File tools/batch/Save-TaskCommit.ps1 -BatchId batch-2026-12-05-auth -Task login -Files src/x.cs,src/y.cs -Message "feat: validate 'login' token flow" -Scope src/
   ```

   O script valida worktree registrado, branch atual, caminhos dentro do worktree, arquivos não ignorados e a restrição de propriedade; prepara exatamente os arquivos listados (nunca "commitar tudo") e cria o commit na branch da tarefa. **`-Scope` é obrigatório em commits de tarefas** (achado do drill 2: o escopo declarado é o que permite detectar escritas cruzadas): além de recusar arquivos fora dos prefixos autorizados, o script **recusa o commit** se houver alterações modificadas/não rastreadas no worktree **fora do escopo** e fora da lista do commit — nada é commitado nem descartado; a recusa lista os arquivos e orienta registrar o bloqueio para revisão (possível escrita cruzada comprovada no drill 2). O valor especial `-Task int` opera no worktree de integração, sem exigência de escopo, e é a forma validada de commitar o checkpoint vivo e outras alterações da `int/<BatchId>`. Mensagens de commit seguem a convenção de mensagens de commit de `AGENTS.md` (`<prefix>: <message>` com prefixos `feat`/`fix`/`chore`, inglês no modo imperativo, minúscula e sem ponto final; destaques entre aspas simples).
6. **Relatório estruturado** (todo subagente, na mensagem final):

   ```
   Tarefa/branch: task/<lote>/<tarefa>
   Worktree: <caminho>
   Status: concluído / bloqueado / parcial
   Arquivos alterados: <lista>
   Commits: <shas>
   Validações executadas e resultados: <comandos e resultados reais>
   Premissas e ressalvas: <se houver>
   Bloqueios e próxima ação: <se houver>
   ```
7. **Integrar** (integrator, no worktree de integração), na ordem planejada:

   ```
   powershell -NoProfile -ExecutionPolicy Bypass -File tools/batch/Merge-TaskBranch.ps1 -BatchId batch-2026-12-05-auth -Task login
   ```

   Valida destino `int/<BatchId>` (nunca `main`), worktree registrado, branch atual e worktree da tarefa sem alterações não commitadas (recusa com lista de arquivos pendentes; `-IgnoreDirtyTaskWorktree` é escape explícito). Verifica também **alterações inesperadas na árvore principal** desde o início do lote, comparando o estado corrente com o baseline registrado pelo `Initialize-Batch` (achado do drill 2: escrita cruzada na árvore principal foi permitida sem pedido nativo): itens preexistentes do usuário não contam; novas entradas **recusam o merge** com a lista preservada para revisão (nenhuma flag de lote contorna essa recusa; exceÃ§Ãµes exigem procedimento administrativo separado, fora de lote, com aprovaÃ§Ã£o humana por operaÃ§Ã£o e decisÃ£o registrada); lotes iniciados antes da revisão (sem baseline) seguem com nota informativa. Idempotente: relata "já integrada" quando a branch já é ancestral. Em conflito, **falha sem descartar estado**: reporta o código de saída e os caminhos conflitantes e instrui resolução manual ou `git merge --abort` (com aprovação) — ver "Conflitos".
8. **Validar** (QA, no worktree de integração): confere o resultado combinado contra os critérios de aceite, incluindo alterações fora do escopo atribuído; relata achados ao orquestrador. Alterações não intencionais voltam ao dono da tarefa.
9. **Checkpoint** (orquestrador; integrator se designado): mantém a seção do lote no checkpoint **dentro do worktree de integração** com: identificador; commit base; branch de integração; tarefas e dependências; worktrees; branches e commits; status por tarefa (use o vocabulário de estados de `docs/workflow/EXECUTION_PROTOCOL.md` §4 — `pending`/`running`/`review`/`completed`/`failed`/`blocked_approval`/`blocked_dependency`/`blocked_quota`); validações; bloqueios; próxima ação. Commite as atualizações do checkpoint na `int/<BatchId>` com `Save-TaskCommit.ps1 -Task int -Files docs/workflow/CHECKPOINT.md` antes de novos merges — o `Merge-TaskBranch` recusa integração com worktree de integração sujo.
10. **Encerrar**: relatório ao humano com commits, branches e verificação de escopo; decisão humana sobre o destino do lote (merge autorizado na `main`, continuação ou descarte); limpeza conforme "Limpeza segura". O branch de integração e seu worktree só são removidos após decisão humana sobre o destino final do lote.

## Overlay de modelos (replicação por worktree)

O roteamento de modelos por persona é configuração local do projeto (`.opencode/opencode.jsonc`, ignorado pelo Git) e não existe automaticamente nos worktrees. `Sync-ModelsOverlay.ps1` replica e valida:

```
powershell -NoProfile -ExecutionPolicy Bypass -File tools/batch/Sync-ModelsOverlay.ps1 -BatchId batch-2026-12-05-auth
```

- Copia byte a byte **somente** o overlay de modelos; nunca credenciais ou outros arquivos locais.
- Antes de copiar valida: sintaxe JSONC; presença das onze personas com modelo definido (nenhuma persona cai silenciosamente em modelo default); provedor autorizado — padrão `opencode-go`; `openrouter` somente aceito com modelo explicitamente `free`; provedor `opencode` (Zen) sempre negado. Falha de validação interrompe o lote.
- Não altera modelos existentes nem configurações globais; não instala nada.
- `Initialize-Batch` executa a mesma validação/replicação ao criar cada worktree.
- **Verificação de runtime pendente**: copiar o arquivo não garante que uma sessão movida para o worktree recarregue o overlay. No próximo teste real, confirme o modelo efetivo após o self-move (ver "Limitações e verificações pendentes").

## Permissões e autorização do lote

Uma autorização inicial de lote habilita, sem pedido adicional: criação de branches/worktrees do lote via `Initialize-Batch`; implementação no escopo autorizado; testes; commits locais via `Save-TaskCommit`; integração via `Merge-TaskBranch`; atualização do checkpoint; replicação de overlay; inspeção Git somente-leitura (`git status/diff/log/show/branch --list/worktree list/merge-base/rev-parse/ls-files/check-ignore`). A classificação completa das operações (automáticas, de lote, dependentes de aprovação e proibidas) está na matriz em `.opencode/README.md` (ADR-002).

Exigem autorização humana específica (permanecem em `ask` ou negados): push e publicação (negados estruturalmente — publica-se fora de sessões de agente); merge na `main`; operações destrutivas (`reset --hard`, `clean`, `restore`, `checkout --`, exclusão forçada manual de branches com `git branch -D` fora do kit); descarte de qualquer alteração; exclusão de worktree com trabalho não preservado; alterações em credenciais e configurações globais. A exclusão de branch pelo `Remove-BatchWorktrees.ps1` só ocorre após comprovação explícita de preservação na branch de integração (`merge-base --is-ancestor`) e atestado `-ConfirmValidated`.

**Barreiras de segurança (ADR-002)**: os arquivos que sustentam as próprias restrições — `opencode.jsonc`, `.gitignore`, `.opencode/agents/`, `.opencode/commands/`, overlays locais, `.codex/config.toml`, `.codex/agents/` e `tools/batch/` — têm edição negada **globalmente** na raiz para todos os agentes desta configuração, com re-permissão exclusiva no perfil do orquestrador; perfis de implementadores/integrator adicionam denies após seu `edit * allow` (regras de perfil vencem as globais). O `Save-TaskCommit` recusa **incondicionalmente** commits desses caminhos e o `Merge-TaskBranch` recusa a integração de branches que os alterem — **não existe escape em lote**. Mudança de barreira é mudança de infraestrutura e segue **procedimento administrativo separado**: fora de lotes, commits diretos sujeitos a aprovação nativa por operação, decisão registrada (ADR quando durável) e merge humano na main.

Não há allowlist genérica de `git add/commit/merge`: essas operações passam exclusivamente pelos scripts, que validam contexto (identidade do repositório via `git-common-dir`, diretório real, worktree registrado, branch atual, BatchId, origem/destino, escopo, arquivos incluídos). A ÁRVORE PRINCIPAL nunca é alvo de edição durante lotes; alterações não commitadas do usuário são preservadas por não-toque.

## Técnico x comportamental

| Controle | Natureza | Observação |
|---|---|---|
| Permissões do OpenCode (`permissions`, `policies`, `external_directory`, `subagent` por perfil, `subagent_depth=1`) | Técnico | Imposto pelo runtime |
| Negação de edição de barreiras (global na raiz + denies por perfil pós-allow; re-permissão exclusiva do orquestrador) para `opencode.jsonc`, `.gitignore`, `.opencode/agents|commands`, overlays, `.codex/`, `tools/batch/` (ADR-002) | Técnico | Vale para as ferramentas do runtime nesta configuração; não impede escrita por shell aprovada nem ferramentas externas ao runtime |
| Recusa incondicional de commits de barreira pelo kit e recusa de merge de branches que as alterem (sem escape em lote) | Técnico (do processo) | Contornável fora do kit; merge na main continua humano |
| `max_concurrent_threads_per_session = 3` (Codex) | Técnico | Limite real de threads |
| Sandbox Codex (`read-only`/`workspace-write` + `writable_roots`/`rules`) | Técnico | Fronteira da sessão inteira |
| Negativa estrutural de push (deny + policy) | Técnico | Publicação só fora de sessões |
| Validações dos scripts (`tools/batch`) | Técnico (do processo) | Validam antes de agir; contornáveis fora deles |
| Deteção de alterações cruzadas pelo kit: escopo obrigatório, recusa por sujeira fora do escopo no commit, baseline/drift da árvore principal no merge e no status | Técnico (do processo) | Detecta e recusa cedo, preservando tudo; **não é isolamento de escrita** — funciona porque o fluxo passa pelos scripts; contornável fora do kit |
| Max. 3 subagentes no OpenCode | Comportamental | Política; sem garantia do runtime |
| Pré-voo de personas (`-ConfirmPersonasAvailable`) | Técnico (do processo) + comportamental | O script recusa sem atestado; a verificação em si (sessão na raiz, personas registradas) é do orquestrador; substituição silenciosa é proibida por instrução e revisão |
| Propriedade de arquivos / "só o worktree atribuído" | Comportamental | Sem barreira por arquivo no runtime; o kit detecta violações no commit/merge |
| Protocolo não bloqueante (estados, fila de aprovações, não-repetição de negativas) | Comportamental | Registrado em checkpoint/OBSTACLES; o runtime não impõe |
| Não usar `worktree_create`/`session_move` indevidamente | Comportamental | Sem ação de permissão documentada para esses utilitários |
| **Isolamento de escrita entre worktrees/árvore principal do mesmo projeto (mesmo com self-move)** | **Comportamental — sem barreira técnica (comprovado no drill 2)** | As sondas de edição cruzada (worktree vizinho e árvore principal) foram PERMITIDAS sem pedido nativo; `external_directory` ask vale entre projetos distintos, não entre checkouts do mesmo projeto nestas condições; mitigação por detecção (linha acima) + revisão de diffs + QA |
| Worktrees como sandbox de SO | Não são | Processos mantêm autoridade do usuário |

## Conflitos

1. **Prevenir**: propriedade sem sobreposição; base comum; lotes pequenos; tarefas dependentes em série.
2. **Detectar**: `Merge-TaskBranch` falha com estado conflitante reportado; nada é descartado nem abortado automaticamente.
3. **Classificar**: (a) mecânico e não semântico — integrator resolve preservando as duas intenções, registro por huno no checkpoint; (b) mesma linha/intenção concorrente ou semântico — **parar** e reportar ao orquestrador; re-delegar a tarefa contra a base atualizada ou escalar ao humano.
4. **Nunca**: resolução em massa `--ours`/`--theirs` sem revisão por huno; descarte de lado; auto-aborto silencioso. `git merge --abort` exige aprovação individual.

## Recuperação (lote interrompido)

1. Worktrees, branches e commits persistem em disco; o checkpoint vivo está no worktree de integração.
2. Ao retomar, **reconcilie registros com o estado real antes de alterar** e execute o **pré-voo de personas** (seção própria): abra a sessão do orquestrador **na raiz do projeto** (a janela anterior pode ter sido aberta em outro diretório — sem a configuração carregada não há personas, nem matriz, nem barreiras), confirme o agente da sessão e as personas registradas; sem persona disponível, preserve o progresso e registre o bloqueio de configuração — nunca substitua por agente genérico:

   ```
   powershell -NoProfile -ExecutionPolicy Bypass -File tools/batch/Recover-Batch.ps1 -BatchId batch-2026-12-05-auth [-AsMarkdown]
   ```

   Relata: branches do lote; worktrees registrados x existentes; sujeira por worktree; ancestralidade das tasks vs `int`; presença e igualdade do overlay; alterações novas na árvore principal desde o baseline do lote; checkpoint vivo presente. `-AsMarkdown` emite bloco factual pronto para colar no checkpoint. Orphan (worktree registrado com pasta sumida) é apenas relatado; `git worktree prune` é decisão manual e específica, nunca automática. Pasta existente sem registro também é relatada.
3. `Get-BatchStatus.ps1` fornece o resumo factual corrente do lote (inclui drift da árvore principal); `-All` lista todos os lotes do projeto.
4. Não há recuperação automática além desta reconciliação; a próxima ação vem do checkpoint reconciliado.

## Limpeza segura

Rotineira (worktrees de tarefa), apenas com comprovação por script:

1. Worktree limpo — `git status --porcelain` vazio, incluindo arquivos não rastreados (o overlay replicado é arquivo ignorado; é excluído com a pasta e pode ser replicado de novo).
2. Trabalho commitado e **ancestralidade explícita** da branch da tarefa na branch de integração correta (`git merge-base --is-ancestor`), não apenas HEAD ou `git branch -d` padrão.
3. Validação concluída e ausência de sessão ativa no worktree atestadas pelo orquestrador com `-ConfirmValidated` (o script não consegue tecnicamente verificar sessões do runtime).

```
powershell -NoProfile -ExecutionPolicy Bypass -File tools/batch/Remove-BatchWorktrees.ps1 -BatchId batch-2026-12-05-auth            # previa (padrão)
powershell -NoProfile -ExecutionPolicy Bypass -File tools/batch/Remove-BatchWorktrees.ps1 -BatchId batch-2026-12-05-auth -ConfirmValidated
```

- Sem `-ConfirmValidated` o script apenas prevê; `-WhatIf` também é suportado.
- Recusa worktree sujo (lista os arquivos), branch não integrada, worktree fora do lote e tentativa de remover o worktree/branch de integração — estes permanecem preservados até decisão apropriada.
- O branch de integração **nunca** é removido por script; destino final do lote é decisão humana (merge autorizado, arquivamento ou descarte explícito).
- Worktrees sujos, abandonados, órfãos ou com commits não integrados permanecem preservados.

## Limitações e verificações pendentes de runtime

Verificado em execução real (drill `batch-2026-12-03-drill`, OpenCode 2.4.3, 2026-12-03): self-move de subagente funcionou nas cinco sessões auxiliares; três implementadores trabalharam em paralelo, cada um em worktree/branch próprio; três commits integrados via kit; QA aprovou; main preservada; nenhuma aprovação manual necessária.

Verificado adicionalmente pelo drill 2 (`batch-2026-12-04-drill2`, clone descartável, 2026-12-04/05, duas sessões): recuperação de lote por checkpoint + estado real do Git (`Recover-Batch`/`Get-BatchStatus`, reconciliação sem divergência); continuidade não bloqueante com tarefa `blocked_approval` sem disparar pedido nativo; preservação de commit parcial (`469123d`) e retomada pós-autorização com commit final + merge via kit; reaproveitamento de vaga no mesmo lote; fila centralizada com escritor único e trilha `aguardando → autorizada-pontual → resolvida`; QA final aprovado com ressalvas. Achados críticos comprovados: (1) **isolamento entre worktrees/árvore principal do mesmo projeto não é técnico** — sondas de escrita cruzada permitidas sem pedido nativo, mesmo com self-move (mitigado nesta revisão por detecção no kit); (2) **personas dependem da sessão estar aberta na raiz do projeto** — retomada em nova janela aberta fora da raiz roda com agentes genéricos do harness (`Unknown agent`), sem a matriz e sem as barreiras, e a substituição por agente genérico executa operações sem os pedidos esperados (`node --version` sem ask) — mitigado pelo pré-voo de personas e pela proibição de substituição silenciosa; (3) o log do serviço (nível INFO) não registra eventos de permissão — evidência de aprovações deve ser coletada pela API (`GET /api/permission/saved`, `GET /api/session/{id}/permission`) ou pelos conjuntos de permissões por Location (`GET /api/agent`).

Pendências para o próximo teste real — **teste breve** (sem novo drill abrangente): abrir nova sessão na raiz do clone descartável e validar o reconhecimento das personas e as permissões efetivas:

1. Sessão aberta na raiz do projeto: agente da sessão = persona orquestradora (`GET /api/session/{id}`); personas exigidas listadas em `GET /api/agent?location[directory]=<raiz>`; sonda de barreira sobre arquivo sintético negada pelo runtime sem pedido; comando da categoria B (residuais em ask) gerando pedido nativo respondido pelo humano com `once` (nunca `always`).
2. Recarga do overlay e da configuração após `session_move`: modelo efetivo e permissões da sessão movida (ainda autodeclarados/não verificados por API) e sobreposição temporal exata dos paralelos.
3. `grep`/`glob` fora do Location: a documentação do OpenCode lista o check `external_directory` para `read`/`edit`/`write`/`patch`, não para `grep`/`glob` — verificar comportamento adversarial (repositório descartável).
4. Utilitários `worktree_create`/`worktree_list`/`session_move` sem ação de permissão documentada: instrução é o único controle; QA revisa diffs por vazamento de escopo.
5. Limite de concorrência 3 no OpenCode: política; validar com quarto despacho se desejado.
6. Codex: detecção de project root em worktree (`.git` arquivo), confiança por worktree, `max_depth` em backends recentes — ver `.codex/README.md`.

## Codex

Compatibilidade e modos C1 (soft-isolado em sessão única) e C2 (multiprocesso, não implementado) estão documentados em `.codex/README.md`. Não há orquestração multiprocesso nesta etapa; sem isolamento duro por subagente, prefira sequencial ou declare o paralelo como comportamental.
