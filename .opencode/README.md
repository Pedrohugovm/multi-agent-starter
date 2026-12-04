# Adaptador OpenCode

Este diretório contém perfis e comandos do OpenCode. As definições completas das responsabilidades permanecem em `docs/agents/`; cada perfil aponta para sua persona canônica para evitar fontes concorrentes.

## Configuração compartilhada e local

- `../opencode.jsonc` contém configuração compartilhada, permissões base e o agente principal.
- `agents/` define os perfis e seus limites específicos.
- `commands/` define atalhos de fluxo que reutilizam esses perfis e documentos versionados.
- `opencode.jsonc` neste diretório é um overlay local ignorado pelo Git para preferências de modelo deste workspace. Não inclua credenciais nele.
- `opencode.models.example.jsonc` é um exemplo versionável desse overlay: demonstra o formato e a substituição de provedor/modelo, mas não é carregado automaticamente. Copie-o para `opencode.jsonc` neste diretório para aplicar localmente e liste apenas os agentes que deseja sobrescrever.

OpenCode combina o arquivo raiz com a configuração em `.opencode/`, que tem precedência para sobreposições. Credenciais devem ser geridas pelo mecanismo de autenticação do cliente ou pelo ambiente, nunca commitadas no template. Para escolher um modelo manualmente no OpenCode, use `/models`; `openrouter/openrouter/free` é uma opção de roteador gratuito quando disponível na conta. O template não configura fallback automático. Modelos podem estar sujeitos a restrições de hospedagem/região da conta (por exemplo, política de privacidade da organização); valide a disponibilidade de cada modelo no próprio OpenCode antes de depender dele.

## Limites de automação

As permissões reduzem ações sensíveis e impedem ferramentas de execução genérica. Git somente-leitura (`status/diff/log/show/branch --list/worktree list/merge-base/rev-parse/ls-files/check-ignore`) e o kit validado `tools/batch/*.ps1` + harness determinístico `tools/batch/tests/Invoke-BatchKitTests.ps1` (prefixos exatos de invocação) são liberados; escrita Git (`add/commit/merge/worktree add/remove`) passa somente por esses scripts, que validam lote, worktree, branch, escopo e arquivos — ver `docs/workflow/GIT_WORKTREES.md`. Push é negado por regra e por policy. A concorrência máxima de três subagentes e os limites dinâmicos de propriedade de arquivos são políticas descritas nos prompts/documentos, não garantias técnicas do OpenCode. O limite de profundidade de subagentes é configurado em um nível, e cada perfil de subagente nega nova delegação; a delegação recursiva é proibida por política nesta versão do template e sua alteração exige revisão explícita da configuração e da arquitetura. Comandos de shell continuam sujeitos a confirmação quando não cobertos por regra específica. Os utilitários nativos de worktree/sessão do OpenCode não têm ação de permissão documentada; instruções e revisão de diffs são o controle. Este diretório também pode receber `worktree.directory` no overlay local para alinhar a ferramenta nativa de worktree à área do runbook.

As diferenças funcionais entre os adaptadores OpenCode e Codex estão documentadas em `.codex/README.md`.

## Matriz de permissões

Classificação canônica das operações em quatro categorias (decisão: `docs/architecture/decisions/ADR-002-permissoes-categorias-execucao-nao-bloqueante.md`). A regra final é a última que casa; regras por perfil (frontmatter em `agents/*.md`) são anexadas depois das regras raiz e as refinam.

### A. Permitidas automaticamente (allow)

- **Leitura e descoberta**: `read`/`glob`/`grep` em qualquer caminho não credencial; `skill` (instruções e documentação).
- **Edição dentro do Location**: implementadores (`developer`, `backend_developer`, `frontend_developer`) e `integrator` têm `edit *` liberado, **exceto barreiras** (categoria D). `qa` edita somente arquivos de teste atribuídos; `explorer`, `systems_analyst` e `tech_lead` não editam código (exceto documentos de sua atribuição).
- **Inspeção Git somente-leitura**: `git status|diff|log|show|branch --list|worktree list|merge-base|rev-parse|ls-files|check-ignore`, com qualquer argumento.
- **Kit validado e harness**: os 7 scripts `tools/batch/*.ps1` e o harness `tools/batch/tests/Invoke-BatchKitTests.ps1` (prefixos exatos `powershell`/`pwsh`). A confiança é no **conteúdo validado** do kit, protegido por negação de edição (categoria D) — a allowlist casa o prefixo de invocação, não o conteúdo.

### B. Permitidas dentro de um lote autorizado

- Operações do kit (`Initialize-Batch`, `Save-TaskCommit`, `Merge-TaskBranch`, `Sync-ModelsOverlay`, `Recover-Batch`, `Get-BatchStatus`, `Remove-BatchWorktrees` com `-ConfirmValidated`): o allow técnico é incondicional na config, mas os scripts recusam qualquer operação fora de um lote registrado/validado; a autorização do lote pelo humano habilita essas operações sem pedidos adicionais. Lote não autorizado ⇒ os próprios scripts recusam (técnico de processo, contornável fora do kit).
- Commit/integração do trabalho aprovado no escopo atribuído (`-Scope`, lista exata de arquivos).
- Commits de **barreiras** são recusados dentro desta categoria: exigem o escape explícito `-AllowBarrierChanges`, reservado a mudança de infraestrutura autorizada pelo orquestrador/humano com decisão registrada.

### C. Dependentes de aprovação humana (ask)

- **Qualquer shell não coberto por allow**: compiladores, testes/compilação ad hoc do produto, `npm` etc. Projetos concretos adicionam allowlist própria de testes/compilação **conhecidos** no setup — nunca genérica.
- **Comandos encadeados** com qualquer subcomando fora das categorias A/B (o scanner avalia cada subcomando; cadeia inteira com componentes liberados é liberada).
- **Redirecionamentos/parâmetros de saída não inferíveis**, sintaxe malformada e avaliação dinâmica (`eval`): pedem aprovação única do comando inteiro mais `external_directory *`.
- **Acesso externo ao Location**: `external_directory *` ask para `read`/`edit`/`write`/`patch` e diretórios inferidos de shell.
- **Rede**: `webfetch`, `websearch`.
- **`question` em subagentes** (o orquestrador tem `question *` liberado; subagentes devem devolver dúvidas no relatório, não perguntar).
- **Ferramentas MCP** (`<server>_<tool>`).
- **Git não listado em A** (ex.: `git add`/`commit`/`merge` diretos, `git stash`, `git switch`): o orquestrador em trabalho solo pede e o humano decide; em lotes, o caminho é o kit (categoria B).

### D. Proibidas (deny)

- `git push *` — deny por regra **e** por policy; aprovações salvas nunca sobrepõem um deny. Publicação ocorre fora de sessões de agente.
- Code Mode (`execute *`) — negado em sessões de agente.
- **Credenciais e segredos** — leitura e edição negadas: `*.env*` (exceto `.env.example`), `*secret*`, `*credential*`, `*.pem|*.key|*.p12|*.pfx`, `*auth.json`, `.aws/*`, `.codex/auth.json`.
- **Barreiras de segurança** — edição negada **por perfil** para implementadores e integrator: `opencode.jsonc`, `.gitignore`, `.opencode/agents/*`, `.opencode/commands/*`, `.opencode/opencode.jsonc`, `.opencode/opencode.local.*`, `.codex/*`, `tools/batch/*`. O orquestrador permanece o único editor (mudança de infraestrutura: escopo autorizado, escape `-AllowBarrierChanges` no commit, ADR quando durável).
- **Delegação recursiva** — `subagent` negado em todos os perfis subagentes; `subagent_depth` = 1; somente o orquestrador convoca, por persona específica.

### Risco residual assumido (declaração honesta)

- A allowlist de shell casa **prefixos de invocação**; argumentos de escrita de comandos liberados (ex.: `git diff --output=<caminho>`) e escritas internas de scripts são invisíveis à inferência do scanner (best-effort). Mitigações: commits somente pelo kit (lista exata de arquivos), QA revisa diffs por vazamento de escopo, merge na main é humano.
- A negação de edição de barreiras vale para a ferramenta `edit` do runtime; escrita por shell (ex.: `Set-Content`) ou por ferramentas externas ao runtime exige aprovação ou acontece fora do alcance dele — o runtime não impede o usuário do sistema operacional.
- Utilitários nativos (`opencode_session_move`, `opencode_worktree_*`) sem ação de permissão documentada: controle por instrução e revisão de diffs.
- Arquivos ignorados (overlay local) podem ser modificados fora do Git; o kit os exclui de commits e valida provedores/completeza ao replicar.

## Aprovações nativas pendentes (OpenCode 2.4.3)

Mecanismos verificados (documentação oficial + OpenAPI v2.4.3 + consulta local somente-leitura ao serviço em 2026-12-04):

- Um `ask` cria uma solicitação pendente e o cliente conectado (TUI) a apresenta; eventos `permission.asked`/`permission.replied` e endpoints HTTP existem: `GET /api/permission/request?location[directory]=<projeto>` (por Location), `GET /api/session/{id}/permission`, `POST /api/session/{id}/permission/{requestID}/reply` (`once`/`always`/`reject`).
- Cada solicitação carrega `sessionID`, `action`, `resources`, padrões `save` propostos e mensagem — a sessão (e a tarefa) é identificável; `GET /api/session?parentID=...` lista filhos.
- Subagentes rodam em background: um `ask` pendente em um filho **não bloqueia** o orquestrador; o filho só reporta ao resolver (não vai a idle com pedido pendente).
- `reject` recusa a solicitação **e todas as pendentes daquela sessão**. `POST /api/session/{id}/interrupt` interrompe somente o agente daquela sessão, preservando sessão/transcript/worktree; retomada posterior por follow-up ao `sessionID` (ferramenta `subagent`) ou `POST /api/session/{id}/prompt`.
- Aprovações salvas com `always` viram regras `allow` duráveis do projeto; inspecione/remova com `GET /api/permission/saved` e `DELETE /api/permission/saved/{id}`.

Limitações (sem equivalente nativo):

- **Nenhuma ferramenta de sessão** expõe, responde ou cancela a solicitação pendente **de outra sessão**: o orquestrador não detecta nem decide pedidos de subagentes de dentro da própria sessão. O acesso via `opencode api` exige shell (ask) e um agente que aprovasse o próprio pedido derrotaria o desenho — o respondente nativo é o humano no cliente.
- A ferramenta `subagent` não tem parâmetro de cancelamento de filho; interromper exige API/cliente.
- `POST /api/location/reload` cancela **todas** as permissões pendentes da Location: evite recarregar config com pedidos em espera.

Conclusão adotada (ADR-002): o caminho primário é o **protocolo preventivo** — implementadores identificam previamente operações da categoria C, registram na fila (`docs/workflow/OBSTACLES.md`) e devolvem o controle; pedidos nativos que ainda ocorram são respondidos pelo humano com `once` (nunca `always`) na TUI. Sem plugins, daemons ou serviços adicionais.
