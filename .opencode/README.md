# Adaptador OpenCode

Este diretório contém perfis e comandos do OpenCode. As definições completas das responsabilidades permanecem em `docs/agents/`; cada perfil aponta para sua persona canônica para evitar fontes concorrentes.

## Configuração compartilhada e local

- `../opencode.jsonc` contém configuração compartilhada, permissões base e o agente principal.
- `agents/` define os perfis e seus limites específicos.
- `commands/` define atalhos de fluxo que reutilizam esses perfis e documentos versionados.
- `opencode.jsonc` neste diretório é um overlay local ignorado pelo Git para preferências de modelo deste workspace. Não inclua credenciais nele.
- `opencode.models.example.jsonc` é um exemplo versionável desse overlay: demonstra o formato e a substituição de provedor/modelo, mas não é carregado automaticamente. Copie-o para `opencode.jsonc` neste diretório para aplicar localmente e liste apenas os agentes que deseja sobrescrever.

OpenCode combina o arquivo raiz com a configuração em `.opencode/`, que tem precedência para sobreposições. Credenciais devem ser geridas pelo mecanismo de autenticação do cliente ou pelo ambiente, nunca commitadas no template. Para escolher um modelo manualmente no OpenCode, use `/models`. O template não configura fallback automático de modelo; o procedimento de fallback coordenado pelo orquestrador está em `docs/workflow/MODEL_FALLBACK.md`. Modelos podem estar sujeitos a restrições de hospedagem/região da conta (por exemplo, política de privacidade da organização); valide a disponibilidade de cada modelo no próprio OpenCode antes de depender dele.

## Skills

Skills são instruções especializadas carregadas sob demanda pela ferramenta `skill` do OpenCode — não são incorporadas aos prompts permanentes das personas. O diretório `.opencode/skills/<id>/SKILL.md` é a fonte canônica; o Codex acessa as mesmas instruções por leitura direta (referenciada nos `developer_instructions` dos perfis em `.codex/agents/`).

| Skill | Persona | Uso |
|---|---|---|
| `requirements-engineering` | systems_analyst | Refinamento de requisitos, critérios de aceite, rastreabilidade, ambiguidades |
| `domain-analysis` | systems_analyst | DDD, entidades, agregados, bounded contexts, Event Storming |
| `architecture-review` | tech_lead | C4 Model, dependências, dívida técnica, comparação de alternativas |
| `adr-management` | tech_lead | Criar/atualizar ADRs, contradições, decisões que exigem aprovação |
| `threat-modeling` | tech_lead | Ativos, ameaças, superfícies de ataque, limites de confiança |
| `playwright-qa` | qa | Validação web em três modos (LIGHT/DEFAULT/HIGH) com Playwright opcional |

A skill `playwright-qa` suporta três modos definidos pelo orquestrador na delegação (`qa_mode=light`, `qa_mode=default`, `qa_mode=high`; **DEFAULT** quando ausente). LIGHT não usa navegador; DEFAULT valida happy path; HIGH amplia cobertura proporcionalmente ao risco. O QA não rebaixa silenciosamente. Playwright é do projeto em validação, não dependência do template.

## Filosofia: autonomia operacional (ADR-002 rev. 4)

O objetivo do template é permitir que uma equipe de agentes execute o ciclo completo de desenvolvimento — planejamento, delegação paralela, implementação, testes, commits, integração, QA, correções e relatório final — **sem supervisão humana contínua**. A revisão humana acontece predominantemente no início (definição de escopo) e no final (revisão de entregas e merge na main).

Aceitamos riscos **recuperáveis** de implementação dentro do projeto: Git, branches, worktrees, commits parciais, checkpoints, QA e mecanismos de recuperação contêm os danos. Não buscamos isolamento de sistema operacional nem aprovação por operação rotineira; também não usamos allow-all irrestrito — o desconhecido continua pedindo aprovação (`ask`) e o claramente proibido é negado (`deny`), sem gerar pedido.

## Limites de automação

Git somente-leitura, Git rotineiro de escrita, kit validado `tools/batch/*.ps1`, harness determinístico, utilitários PowerShell de arquivos do projeto, pilha de desenvolvimento padrão, consultas locais ao OpenCode e rede de consulta são liberados por prefixo exato na raiz (ver matriz abaixo). A concorrência máxima de três subagentes e os limites dinâmicos de propriedade de arquivos são políticas descritas nos prompts/documentos, não garantias técnicas do OpenCode. O limite de profundidade de subagentes é configurado em um nível, e cada perfil de subagente nega nova delegação; a delegação recursiva é proibida por política nesta versão do template e sua alteração exige revisão explícita da configuração e da arquitetura. A confiança das allowlist de shell é no **prefixo de invocação**; argumentos de escrita de comandos liberados e escritas internas de scripts são invisíveis à inferência do scanner (best-effort). Utilitários nativos de worktree/sessão do OpenCode não têm ação de permissão documentada; instruções e revisão de diffs são o controle. As diferenças funcionais entre os adaptadores OpenCode e Codex estão documentadas em `.codex/README.md`.

## Matriz de permissões

Classificação canônica em três grupos (decisão: `docs/architecture/decisions/ADR-002-permissoes-categorias-execucao-nao-bloqueante.md`, rev. 4). A regra final é a última que casa; regras por perfil (frontmatter em `agents/*.md`) são anexadas depois das regras raiz e as refinam. Os `deny` ficam **após** os `allow` na raiz, para vencerem.

### A. Autônomas (allow — sem intervenção humana)

- **Leitura e descoberta**: `read`/`glob`/`grep` em qualquer caminho não credencial; `skill`.
- **Edição de código dentro do Location**: implementadores (`developer`, `backend_developer`, `frontend_developer`) e `integrator` têm `edit *` liberado, **exceto barreiras** (grupo C). `qa` edita somente arquivos de teste atribuídos; `explorer`, `systems_analyst` e `tech_lead` não editam código (exceto documentos da própria atribuição).
- **Git somente-leitura**: `status`, `diff`, `log`, `show`, `branch --list`, `worktree list`, `merge-base`, `rev-parse`, `ls-files`, `check-ignore`.
- **Git rotineiro local**: `git add`, `git commit`, criação/listagem de branches (`git branch`), `git switch`, `git checkout` (exceto main e descartes — grupo C), `git stash list`. Commits e merges de **barreiras** continuam recusados pelo kit; a edição das barreiras é negada no nível de ferramenta.
- **Kit de lotes e harness**: os 7 scripts `tools/batch/*.ps1` e o harness `tools/batch/tests/Invoke-BatchKitTests.ps1` (prefixos exatos `powershell`/`pwsh`). A integração de branches de trabalho é **via kit** (`Merge-TaskBranch`: valida lote, branch e destino; recusa barreiras) — autônoma, sem pedidos.
- **PowerShell utilitário de arquivos do projeto**: `Get-ChildItem`, `Get-Content`, `Get-Item`, `Test-Path`, `Select-String`, `Copy-Item`, `Move-Item`, `New-Item`, `Remove-Item`, `Rename-Item`, `Measure-Object`, `Sort-Object`, `Where-Object`, `ForEach-Object`, `Compare-Object`, `Group-Object`, `Format-Table`, `Format-List` (com argumentos). Caminhos fora do projeto seguem pedindo via `external_directory`. **Exclusão destrutiva negada sem pedido**: `Remove-Item` com caminho absoluto (`*:\*`), UNC (`*\\*`) ou `-Force` (que inclui ocultos e poderia remover `.git`) — no fluxo por worktrees use caminho **relativo** ao cwd; massas relativas permanecem recuperáveis (`Remove-Item *` não expande ocultos; `.git` é oculto no Windows; Git recupera rastreados). **Credenciais por cmdlets negadas**: `Get-Content`/`Select-String` sobre `*.env*`, `*auth.json*`, `*secret*`, `*credential*` — espelhando os denies das ferramentas nativas nos vetores realistas de leitura por shell.
- **Pilha de desenvolvimento padrão**: `node`, `npm`, `npx`, `pnpm`, `yarn`, `python`, `pip`, `pytest`, `ruff`, `dotnet`, `cargo`, `go`, `deno`, `bun`, `make` — testes, builds, lint, formatação, dependências e scripts conhecidos. **Risco aceito e documentado**: dependências e scripts podem executar código arbitrário; a contenção é Git/checkpoints/QA, não aprovação por comando.
- **Consultas locais ao OpenCode (restritas)**: `opencode api get` limitado a `/api/experimental/usage/limits*` (franquias), `/api/model*` (catálogo para fallback), `/api/session*` (estado/retomada) e `/api/agent*` (personas por Location) — nos formatos com e sem aspas —, além de `opencode api POST /api/session/*/model*` (**switchModel**, o mecanismo do fallback coordenado); `opencode models`, `opencode stats`. Endpoints administrativos (permissões salvas/reply, reload, credential, config PATCH) e comandos de estado do serviço (`opencode service/auth/upgrade`) seguem em ask.
- **Rede de consulta**: `webfetch` e `websearch` liberados — documentação e pesquisa; `webfetch` é leitura e a consulta fica no transcript. Não liberam envio de conteúdo de arquivos.
- **Subagentes**: o orquestrador convoca personas específicas (regras do perfil); `subagent_depth` = 1.

### B. Residuais em ask (aprovação humana pontual)

- **Qualquer shell não coberto por A**: `Set-Content` e escrita por shell em geral (prefira `edit`/`write` nativos — auditados no transcript; o pedido nativo é a barreira para escrita fora deles, inclusive sobre barreiras), `curl`, `wget`, `git fetch`/`pull`/`rebase`/`merge` direto (a integração autônoma é via kit), `git worktree add/remove` direto (idem), comandos de sistema, encadeados com componente não liberado, sintaxe não-analisável pelo scanner.
- **Acesso externo ao Location**: `external_directory` ask para `read`/`edit`/`write`/`patch` e diretórios inferidos de shell.
- **Ferramentas MCP** (`<server>_<tool>`), `generate_image`, `generate_video`.
- **Git não listado em A** fora do kit (ex.: `git stash push` — prefira commits parciais; `git tag`).

### C. Proibidas (deny — sem pedido; falham com negação técnica)

- `git push *` — deny por regra **e** por policy; aprovações salvas nunca sobrepõem um deny. Publicação ocorre fora de sessões de agente.
- **Git destrutivo** (descarte de trabalho não preservado): `git clean`, `git reset --hard`, `git restore`, `git checkout --`, `git stash drop`, `git stash clear`, `git branch -D`. Alternativas: commits parciais, `git stash list`, recuperação via kit/`Recover-Batch`.
- **Checkout da main em sessão de agente**: `git switch main*`, `git checkout main*` — negados para todos os agentes de execução; **exceção por perfil**: o orquestrador re-permite o retorno à main apenas para integração autorizada (procedimento administrativo — o próprio `git merge` na main segue em `ask`, respondido pelo humano; ver ADR-002 rev. 4/ajuste 2026-12-07). Trabalho em branches/worktrees; merge na main é revisado por humano.
- Code Mode (`execute *`) — negado em sessões de agente.
- **Credenciais e segredos** — leitura e edição negadas: `*.env*` (exceto `.env.example`), `*secret*`, `*credential*`, `*.pem|*.key|*.p12|*.pfx`, `*auth.json`, `.aws/*`, `.codex/auth.json`.
- **Barreiras de segurança** — edição negada **globalmente** na raiz para todos os agentes desta configuração (inclusive sessões com agentes padrão como `build`/`plan`/`general`): `opencode.jsonc`, `.gitignore`, `.opencode/agents/*`, `.opencode/commands/*`, `.opencode/opencode.jsonc`, `.opencode/opencode.local.*`, `.codex/*`, `tools/batch/*`. Exceção única: o perfil do orquestrador re-permite edição (regra de perfil vence) — mudança de barreira segue o **procedimento administrativo separado** (fora de lotes, decisão registrada em ADR, merge humano na main). Perfis de implementadores/integrator carregam denies adicionais **após** seu `edit * allow`. O kit reforça: commits e merges de barreira são recusados incondicionalmente.
- **`question` para subagentes** — negado globalmente; o orquestrador re-permite (regra de perfil). Interação com o usuário fica centralizada no orquestrador; subagentes devolvem dúvidas no relatório final.
- **Delegação recursiva** — `subagent` negado em todos os perfis subagentes; `subagent_depth` = 1; somente o orquestrador convoca, por persona específica.

### Configuração inicial de projeto real

O template já traz a **pilha padrão** acima. No setup de um projeto concreto, revise e ajuste com revisão humana explícita:

1. **Remova** os stacks não utilizados (ex.: sem Rust → remova `cargo *`) — superfície menor.
2. **Adicione** os comandos conhecidos do projeto ainda não cobertos (ex.: `gradle *`, `terraform *`, `mvn *`) como prefixos exatos, um a um, verificando o que cada comando pode fazer.
3. Erros transitórios de comando não-allowlistado seguem para a fila de aprovações, não para allowlist genérica.

### Aprovações salvas (`always`) — política

Respostas `always` criam regras `allow` duráveis **por projeto** (projectID do repositório — vale para todos os checkouts do mesmo repositório, inclusive worktrees e clones locais). Com a matriz versionável cobrindo as rotinas, as aprovações salvas tornam-se redundantes e **não devem acumular**: responda pedidos residuais com `once`; revise `GET /api/permission/saved` periodicamente e remova o que a matriz já cobre (`DELETE /api/permission/saved/{id}`). Autorizações amplas acumuladas localmente (ex.: `opencode *`, `git merge *`) devem ser transferidas para a config versionável — onde são revisáveis, auditáveis e portáveis — e removidas.

### Exceção do scanner de shell (comportamento V2.4.3, verificado em runtime)

A permissão de shell é avaliada a partir dos **subcomandos extraídos** pelo scanner embutido. Comandos que o scanner não decompõe em recursos podem executar **sem pedido** mesmo caindo em `ask` na matriz — reproduzido com personas e regras íntegras (`node --version` executou sem ask em sessão primária e em subagente, 2026-12-06). Os `deny` continuam fiéis (sonda de barreira negada com `permission.rejected` na mesma sessão). Consequências: a categoria B é barreira de interação sujeita ao scanner; **a barreira técnica confiável são os `deny**; e a auditoria de segurança deve contar com transcript + Git + QA, não com a suposição de que todo comando pede. Este comportamento é do runtime e não é configurável pelo projeto.

### Risco residual assumido (declaração honesta — não é sandbox)

- A allowlist de shell casa **prefixos de invocação**; argumentos de escrita de comandos liberados (ex.: `git diff --output=<caminho>`) e escritas internas de scripts/dependências são invisíveis à inferência do scanner (best-effort). Mitigações: commits somente pelo kit em lotes (lista exata de arquivos), QA revisa diffs, merge na main é humano. **Limitação adicional declarada (2026-12-07)**: o scanner do V2.4.3 não infere argumentos de caminho de comandos como diretórios externos — `Remove-Item C:\pessoal` seria checado apenas pelos denies de absolutos/UNC/`-Force`; leituras de credenciais por cmdlets são negadas nos vetores realistas (`Get-Content`/`Select-String` + padrões de segredo), mas outros vetores de shell seguem cobertos por instrução + transcript, não por garantia técnica.
- Um agente comprometido pode tentar contornar barreiras por shell não-allowlistado (`Set-Content opencode.jsonc`) — isso **pede** aprovação humana; por git direto (`git add`/`commit` são allow) é tecnicamente possível commitar deleção/alteração de barreira sem pedido, mas para isso precisaria editar o arquivo primeiro — e a edição é `deny` para todos exceto o orquestrador. Camadas restantes: kit recusa commit/merge de barreira, QA revisa, merge humano, ADR auditável, Git recupera. Isto é redução de risco em camadas, **não sandbox**.
- A negação de edição de barreiras vale para as ferramentas do runtime **nesta configuração de projeto**: sessões abertas em outra Location, outro repositório ou com configuração que não inclua estas regras não estão protegidas por elas. **Confirmado em runtime (drill 2)**: a descoberta de configuração caminha da raiz do sistema de arquivos até o diretório do Location e não varre subpastas — sessão aberta na pasta pai roda com agentes genéricos (permissões default `* → allow`); o pré-voo de personas do runbook (`docs/workflow/GIT_WORKTREES.md`) é obrigatório antes de lotes e retomadas, e a substituição de persona por agente genérico é proibida. Políticas adicionais de agentes padrão vêm antes das regras de projeto; os denies globais aqui prevalecem — exceto se um agente padrão re-permitir algo explicitamente.
- Escrita por ferramentas externas ao runtime (editores, scripts do próprio usuário) está fora do alcance do OpenCode; o controle restante é a revisão de diffs (QA + merge humano).
- **ProjectID compartilhado entre checkouts do mesmo repositório** (verificado em runtime, 2026-12-06): sessões, aprovações salvas e medidores atravessam raiz/clone/worktrees do mesmo repositório — mais uma razão para manter as permissões **versionáveis** em vez de acumuladas localmente.
- Arquivos ignorados (overlay local) podem ser modificados fora do Git; o kit os exclui de commits e valida provedores/completeza ao replicar.

## Aprovações nativas pendentes (OpenCode 2.4.3)

Mecanismos verificados (documentação oficial + OpenAPI v2.4.3 + consulta local somente-leitura ao serviço em 2026-12-04/06):

- Um `ask` cria uma solicitação pendente e o cliente conectado (TUI) a apresenta; eventos `permission.asked`/`permission.replied` e endpoints HTTP existem: `GET /api/permission/request?location[directory]=<projeto>` (por Location), `GET /api/session/{id}/permission`, `POST /api/session/{id}/permission/{requestID}/reply` (`once`/`always`/`reject`).
- Cada solicitação carrega `sessionID`, `action`, `resources`, padrões `save` propostos e mensagem — a sessão (e a tarefa) é identificável; `GET /api/session?parentID=...` lista filhos.
- Subagentes rodam em background: um `ask` pendente em um filho **não bloqueia** o orquestrador; o filho só reporta ao resolver (não vai a idle com pedido pendente).
- `reject` recusa a solicitação **e todas as pendentes daquela sessão**. `POST /api/session/{id}/interrupt` interrompe somente o agente daquela sessão, preservando sessão/transcript/worktree; retomada posterior por follow-up ao `sessionID` (ferramenta `subagent`) ou `POST /api/session/{id}/prompt`.
- Aprovações salvas com `always` viram regras `allow` duráveis do projeto; inspecione/remova com `GET /api/permission/saved` e `DELETE /api/permission/saved/{id}`.
- **Verificação local de estado** (autônoma): `opencode api get /api/permission/saved`, `GET /api/session/{id}/permission`, `GET /api/agent?location[directory]=...`, `GET /api/experimental/usage/limits` (franquias Go ao vivo).

Limitações (sem equivalente nativo):

- **O log do serviço (nível INFO) não registra eventos de permissão** (drill 2, 2026-12-05): evidência de aprovações e permissões efetivas vem da API ou dos relatórios das sessões; o log serve para diagnóstico geral.
- **O scanner de shell pode executar comandos sem pedir** (ver seção própria acima) — barreira técnica confiável são os `deny`.
- **Nenhuma ferramenta de sessão** expõe, responde ou cancela a solicitação pendente **de outra sessão**: o orquestrador não decide pedidos de subagentes de dentro da própria sessão. Responder pedidos é ato do humano no cliente (TUI/web).
- A ferramenta `subagent` não tem parâmetro de cancelamento de filho; interromper exige API/cliente.
- `POST /api/location/reload` cancela **todas** as permissões pendentes da Location: evite recarregar config com pedidos em espera. A recarga automática de config **aplica as novas regras nas próximas avaliações** — mudanças versionadas precisam de merge/checkout para valerem na árvore principal.

Conclusão adotada (ADR-002): o caminho primário é a **matriz autônoma versionável** — as rotinas não dependem de aprovação; pedidos nativos residuais (categoria B) são respondidos pelo humano com `once` (nunca `always`) quando chegar à TUI; antes de invocar operações previsivelmente ask, os agentes registram a pendência em `docs/workflow/OBSTACLES.md`, preservam progresso e seguem com tarefas independentes (protocolo não bloqueante). Sem plugins, daemons ou serviços adicionais.

Autorização conversacional **não substitui** a aprovação nativa exigida pelo runtime: ela apenas legitima o orquestrador a tentar/encaminhar a operação; se o runtime pedir confirmação, o pedido permanece pendente até resposta humana no cliente. **Agentes jamais respondem ou aprovam seus próprios pedidos de permissão** — nem os de subagentes sob sua coordenação, nem via `opencode api`: um agente que respondesse `.../permission/.../reply` estaria concedendo permissão a si mesmo, derrotando o desenho. Responder pedidos é ato do humano no cliente (TUI/web) ou de um cliente dedicado com autorização humana explícita.

## Fallback de modelos e franquias

O procedimento de fallback coordenado pelo orquestrador (alternativas por persona, consulta de franquias do OpenCode Go, bloqueio recuperável e recuperação do próprio orquestrador) está em `docs/workflow/MODEL_FALLBACK.md`. A inicialização sempre-na-raiz do projeto está em `tools/Start-OpenCode.ps1`.
