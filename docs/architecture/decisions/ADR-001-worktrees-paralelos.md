# ADR-001: Worktrees temporários por lote para execução multiagente paralela

- Estado: aceita
- Data: 2026-12-03
- Funcionalidades relacionadas: infra-git-worktrees

## Contexto

O template coordena lotes de trabalho por meio de um orquestrador que pode convocar até três subagentes simultâneos. A auditoria de 2026-12-03 constatou que a política de "branches, worktrees e commits locais após autorização" era puramente comportamental: sem repositório inicializado, sem convenções de nomenclatura, sem allowlist de permissões para operações Git e sem procedimento de isolamento, criação, integração, recuperação e limpeza. No runtime OpenCode, subagentes herdam o Location (diretório da sessão) da sessão pai; sem posicionamento explícito das sessões, agentes paralelos dividem a mesma árvore de trabalho. No Codex, subagentes herdam o sandbox da sessão e não há diretório de trabalho por subagente. Editar arquivos em paralelo sem isolamento provocaria conflitos não controlados, mistura com alterações não commitadas do usuário e risco de perda de trabalho.

## Decisão

Adotar **worktrees temporários por tarefa, por lote**, com o runbook canônico em `docs/workflow/GIT_WORKTREES.md`:

1. Árvore principal é área do usuário e permanece intacta durante lotes; todo o trabalho de lote vive em worktrees externos e em branches locais.
2. Um branch de integração `int/<lote>` por lote; branches `task/<lote>/<tarefa>` por tarefa, todas criadas do mesmo commit base.
3. Worktrees em área externa ao projeto, sob `~/opencode-worktrees/<identificador-do-projeto>/`, onde o identificador é `<slug-da-pasta>-<6 hex do SHA-256 do caminho absoluto do checkout principal>` — único por checkout, inclusive entre repositórios de mesmo nome. Nenhum caminho absoluto pessoal é gravado em arquivos versionados.
4. Isolamento em runtime: sessão do subagente posicionada no worktree designado (self-move com `opencode_session_move`, a validar em runtime) e fronteira de diretórios `external_directory` como controle duro do OpenCode; o modo sequencial permanece alternativa segura se o self-move não funcionar; o paralelo com isolamento apenas comportamental deve ser declarado como tal, nunca adotado silenciosamente.
5. Operações sensíveis de lote (commitar tarefa, integrar, limpar) passam por scripts validados em `tools/batch/` que conferem identidade do repositório, diretório real, worktree registrado, branch atual, identificador do lote, origem/destino, escopo e arquivos incluídos — em vez de allowlists genéricas como `git commit *` ou `git merge *`.
6. Checkpoint com escritor único: orquestrador (ou integrator designado) atualiza o checkpoint vivo no worktree de integração; subagentes entregam relatórios estruturados.
7. Overlay local de modelos (`.opencode/opencode.jsonc`, ignorado pelo Git) é replicado para cada worktree por procedimento validado; falha de modelo interrompe o lote.
8. Publicação (`git push`) é negada estruturalmente nas permissões (regra deny + policy); merge na `main`, operações destrutivas e limpeza com trabalho não preservado exigem autorização humana específica.
9. OpenCode é o runtime primário do paralelo isolado; Codex opera nos modos documentados C1 (soft-isolado em sessão única) e C2 (multiprocesso, não implementado nesta etapa).

## Alternativas consideradas

- Worktree permanente por persona — rejeitada: acoplaria infraestrutura a papéis em vez de tarefas, criando acúmulo e limpeza arriscada.
- Área de worktrees dentro da árvore do projeto — rejeitada: indexação recursiva, commits acidentais e descoberta aninhada de configuração.
- Allowlists genéricas (`git add *`, `git commit *`, `git merge *`) — rejeitadas por não expressarem contexto (worktree, branch, escopo, arquivos).
- Plugin de endurecimento com regras de sessão por filho — adiada: solução válida e futura, mas acrescentaria complexidade antes da validação em runtime do self-move e das fronteiras.
- Mover o roteamento de modelos para configuração global do OpenCode — rejeitado: a escolha de modelos é específica por projeto; o overlay local é replicado em vez disso.

## Consequências

- Benefícios: paralelismo real com fronteira técnica de diretórios; árvore principal e alterações do usuário preservadas; rastreabilidade por lote/tarefa; integração e limpeza com critérios verificáveis; publicação estruturalmente bloqueada em sessões de agente.
- Custos e riscos: autoaprovções de leitura Git e prefixos de script admitem risco residual de redirecionamento/encadeamento (inferência do scanner é best-effort); utilitários nativos de worktree/sessão do OpenCode não têm ação de permissão documentada; isolamento entre worktrees no modo sem self-move é comportamental; recarga do overlay após `session_move` é verificação pendente de runtime.
- Migração/compatibilidade: comandos existentes (`/plan-batch`, `/execute-batch`, `/resume`, `/status`, `/checkpoint`) continuam válidos e passam a referenciar o runbook; Codex preserva compatibilidade com os modos C1/C2 documentados em `.codex/README.md`.

## Validação

- Testes determinísticos locais em repositórios temporários (`tools/batch/tests/Invoke-BatchKitTests.ps1`), sem chamadas de IA: criação de lote, colisões, base comum, replicação e validação de overlay, proteção da árvore principal, preservação de alterações não commitadas, commits e integração, conflito intencional, recuperação, limpeza segura e recusas (trabalho não preservado, operações fora do lote, merge na main, caminhos inválidos).
- Verificações pendentes em runtime (execução real de delegação): self-move de subagente, fronteira de permissões após movimentação, recarga do overlay, comportamento de `grep`/`glob` externos, limite de concorrência, detecção de worktree pelo Codex.
