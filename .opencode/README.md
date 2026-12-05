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
- Commits e merges de **barreiras** são recusados **incondicionalmente** — não existe escape em lote. Mudança de barreira é mudança de infraestrutura e segue **procedimento administrativo separado**: fora de lotes, commits diretos sujeitos a aprovação nativa por operação, decisão registrada (ADR quando durável) e merge humano na main.

### C. Dependentes de aprovação humana (ask)

- **Qualquer shell não coberto por allow**: compiladores, testes/compilação ad hoc do produto, `npm` etc. Projetos concretos adicionam allowlist própria de testes/compilação **conhecidos** no setup (ver "Configuração inicial de projeto real") — nunca genérica.
- **Comandos encadeados** com qualquer subcomando fora das categorias A/B (o scanner avalia cada subcomando; cadeia inteira com componentes liberados é liberada).
- **Redirecionamentos/parâmetros de saída não inferíveis**, sintaxe malformada e avaliação dinâmica (`eval`): pedem aprovação única do comando inteiro mais `external_directory *`.
- **Acesso externo ao Location**: `external_directory *` ask para `read`/`edit`/`write`/`patch` e diretórios inferidos de shell.
- **Rede**: `webfetch`, `websearch`.
- **Ferramentas MCP** (`<server>_<tool>`).
- **Git não listado em A** (ex.: `git add`/`commit`/`merge` diretos, `git stash`, `git switch`): o orquestrador em trabalho solo pede e o humano decide; em lotes, o caminho é o kit (categoria B). É também o caminho do procedimento administrativo de mudança de barreira.

### D. Proibidas (deny)

- `git push *` — deny por regra **e** por policy; aprovações salvas nunca sobrepõem um deny. Publicação ocorre fora de sessões de agente.
- Code Mode (`execute *`) — negado em sessões de agente.
- **Credenciais e segredos** — leitura e edição negadas: `*.env*` (exceto `.env.example`), `*secret*`, `*credential*`, `*.pem|*.key|*.p12|*.pfx`, `*auth.json`, `.aws/*`, `.codex/auth.json`.
- **Barreiras de segurança** — edição negada **globalmente** na raiz para todos os agentes desta configuração (inclusive sessões com agentes padrão como `build`/`plan`/`general`): `opencode.jsonc`, `.gitignore`, `.opencode/agents/*`, `.opencode/commands/*`, `.opencode/opencode.jsonc`, `.opencode/opencode.local.*`, `.codex/*`, `tools/batch/*`. Exceção única: o perfil do orquestrador re-permite edição (regra de perfil vence a global) — mudança de barreira segue o procedimento administrativo da categoria B. Perfis de implementadores/integrator carregam denies adicionais **após** seu `edit * allow`, pois regras de perfil anexam depois das globais e venceriam a negação. O kit reforça: commits e merges de barreira recusados incondicionalmente.
- **`question` para subagentes** — negado globalmente; o orquestrador re-permite (regra de perfil). Interação com o usuário fica centralizada no orquestrador; subagentes devolvem dúvidas no relatório final. Sem incompatibilidade relevante identificada: subagentes já operavam por relatório; uma eventual tentativa recebe negação técnica do runtime e deve ser tratada no relatório.
- **Delegação recursiva** — `subagent` negado em todos os perfis subagentes; `subagent_depth` = 1; somente o orquestrador convoca, por persona específica.

### Configuração inicial de projeto real

O template não traz allowlists de testes/compilação — cada projeto real autoriza os **seus** comandos conhecidos no setup, com revisão humana explícita:

1. Liste os comandos efetivamente usados no projeto para testes, compilação, lint e typecheck (ex.: `npm test`, `npm run lint`, `dotnet build`, `pytest`, `ruff check`).
2. Verifique o que cada comando pode fazer (escrita de cache, rede, execução de código arbitrário) antes de autorizar.
3. Adicione regras de **prefixo exato** por comando na configuração do projeto (não no template genérico), uma a uma, com revisão do humano; prefira as variantes mais restritas (ex.: `npm test *` em vez de `npm *`).
4. Revisite a lista quando o build do projeto mudar; erros transitórios de comando não-allowlistado devem ser registrados na fila de aprovações, não resolvidos com allowlist genérica.

### Risco residual assumido (declaração honesta — não é sandbox)

- A allowlist de shell casa **prefixos de invocação**; argumentos de escrita de comandos liberados (ex.: `git diff --output=<caminho>`) e escritas internas de scripts são invisíveis à inferência do scanner (best-effort). Mitigações: commits somente pelo kit (lista exata de arquivos), QA revisa diffs por vazamento de escopo, merge na main é humano.
- A negação de edição de barreiras vale para as ferramentas do runtime (`edit`/`write`/`patch`) **nesta configuração de projeto**: sessões abertas em outra Location, outro repositório ou com configuração que não inclua estas regras não estão protegidas por elas. **Confirmado em runtime pelo drill 2 (2026-12-05)**: a descoberta de configuração caminha da raiz do sistema de arquivos até o diretório do Location e não varre subpastas — sessão aberta na pasta pai do projeto roda com agentes genéricos do harness (permissões `* → allow`, sem personas, sem matriz, sem barreiras); o pré-voo de personas do runbook (`docs/workflow/GIT_WORKTREES.md`) é obrigatório antes de lotes e retomadas, e a substituição de persona por agente genérico é proibida. Políticas adicionais de agentes padrão (ex.: `build` permite perguntas) vêm **antes** das regras de projeto, então os denies globais aqui prevalecem para elas também — exceto se um agente padrão re-permitir algo explicitamente; revise se depender de agentes fora do template.
- Escrita por **shell** (`Set-Content`, redirecionamento) continua possível, mas exige aprovação humana (categoria C) — o pedido nativo é a barreira. Escrita por **ferramentas externas ao runtime** (editores, scripts do próprio usuário, outros processos) está fora do alcance do OpenCode; o controle restante é a revisão de diffs (QA + merge humano) e o `git status` por inspeção.
- Commits de barreira por `git` direto no worktree continuam tecnicamente possíveis com aprovação humana; o kit os recusa, o `Merge-TaskBranch` recusa a integração e o QA trata como vazamento de escopo — mas nenhum mecanismo impede um usuário determinado do sistema operacional. Isto é redução de risco em camadas, não sandbox.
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

- **O log do serviço (nível INFO) não registra eventos de permissão** (drill 2, 2026-12-05): evidência de aprovações e de permissões efetivas deve ser coletada pela API (`GET /api/permission/saved`, `GET /api/session/{id}/permission`, `GET /api/agent?location[directory]=...`) ou pelos relatórios das sessões; o log serve para diagnóstico geral, não para auditoria de permissões.
- **Agentes genéricos do harness têm permissões default permissivas** (`* → allow`, verificado por `GET /api/agent`): uma sessão aberta fora da raiz do projeto — ou uma delegação substituta por agente genérico — executa comandos da categoria C **sem gerar pedido nativo algum** (drill 2: `node --version` rodou sem ask). A matriz protege somente sessões cuja configuração carregou; daí o pré-voo de personas obrigatório e a proibição de substituição silenciosa (runbook; ADR-002 rev. 3).
- **Nenhuma ferramenta de sessão** expõe, responde ou cancela a solicitação pendente **de outra sessão**: o orquestrador não detecta nem decide pedidos de subagentes de dentro da própria sessão. O acesso via `opencode api` exige shell (ask) e um agente que aprovasse o próprio pedido derrotaria o desenho — o respondente nativo é o humano no cliente.
- A ferramenta `subagent` não tem parâmetro de cancelamento de filho; interromper exige API/cliente.
- `POST /api/location/reload` cancela **todas** as permissões pendentes da Location: evite recarregar config com pedidos em espera.

Conclusão adotada (ADR-002): o caminho primário é o **protocolo preventivo** — implementadores identificam previamente operações da categoria C, registram na fila (`docs/workflow/OBSTACLES.md`) e devolvem o controle; pedidos nativos que ainda ocorram são respondidos pelo humano com `once` (nunca `always`) na TUI. Sem plugins, daemons ou serviços adicionais.

Autorização conversacional **não substitui** a aprovação nativa exigida pelo runtime: ela apenas legitima o orquestrador a tentar/encaminhar a operação; se o runtime pedir confirmação, o pedido permanece pendente até resposta humana no cliente. **Agentes jamais respondem ou aprovam seus próprios pedidos de permissão** — nem os de subagentes sob sua coordenação, nem via `opencode api`: um agente que respondesse `.../permission/.../reply` estaria concedendo permissão a si mesmo, derrotando o desenho. Responder pedidos é ato do humano no cliente (TUI/web) ou de um cliente dedicado com autorização humana explícita.
