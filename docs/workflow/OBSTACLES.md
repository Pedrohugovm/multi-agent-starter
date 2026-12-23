# Obstáculos, recuperação e fila de aprovações

Registre apenas problemas que mudaram o plano, exigiram uma alternativa ou dependem de ação externa. Não registre conjecturas como fatos. A fila de aprovações (abaixo) é escrita somente pelo orquestrador; autorizações do usuário em conversa não alteram as permissões do runtime.

## Fila de aprovações pendentes

Toda operação previsivelmente dependente de autorização humana identificada antes da invocação entra aqui — preferencialmente **sem** disparar o pedido nativo. Use um identificador sequencial por dia (`APPR-AAAA-MM-DD-nn`).

### APPR-2026-12-06-01 — Limpeza de aprovações salvas amplas (pós-merge da matriz de autonomia)
- Tarefa/persona: orquestrador; etapa autonomia-fallback.
- Operação exata pretendida: para cada ID listado por `opencode api get "/api/permission/saved?location[directory]=<raiz do projeto>"`, executar `DELETE /api/permission/saved/{id}` das entradas amplas redundantes (`shell: opencode *`, `git add *`, `git commit *`, `git merge *`, `git switch *`, `git worktree *`, `git -C *`, `git branch *`, `git stash list *`, `git status *`, `git diff *`, `git log *`, `npx vitest *`, `Get-Content *`, `Get-ChildItem *`, `Select-String *`, `Test-Path *`, `ForEach-Object *`, `$line.ToCharArray(*`, `webfetch https://github.com*`, `webfetch https://api.github.com*`, `webfetch https://raw.githubusercontent.com*`, `webfetch https://grep.app*`, `webfetch https://opencode.ai*`, `external_directory` para `.config/opencode`, `.hermes/pixel-office`, `opencode-plugins`).
- Motivo: transferir rotinas para a **configuração versionável** (ADR-002 rev. 4); saved amplas acumuladas localmente não são auditáveis nem portáveis e atravessam todos os checkouts do mesmo repositório (projectID compartilhado).
- Risco e mitigação: remover antes do merge recriaria o atrito de supervisão — por isso a condição é **após o merge e recarga da configuração**; a matriz versionável cobre as mesmas rotinas (verificação: relatar contagem antes/depois).
- Diretório/escopo: projectID do repositório (vale para raiz, clone e worktrees).
- Progresso preservado: nenhuma alteração de trabalho; lista completa salva no log local.
- Tarefas dependentes: nenhuma (higiene).
- Próxima ação se aprovada: executar os `DELETE` após recarga da config na TUI; reexecutar `GET /api/permission/saved` para conferência.
- Próxima ação se recusada: manter as saved e registrar decisão.
- Estado: **resolvida** (2026-12-07) — condições verificadas: integração fast-forward na main (`21e5392..abbb397`, +complemento `4063be0` com `Select-Object *`/`Get-Date *` como substituição adequada das saved correspondentes), 26/26 testes, e confirmação da config carregada em runtime (`GET /api/agent/orchestrator?location…` exibindo a matriz nova no perfil). Execução: 34 `DELETE /api/permission/saved/{id}` deste Location (approvals de shell/webfetch/external_directory); conferência final `GET /api/permission/saved?location…` → **vazio**. Nenhum outro projeto tocado (filtro por Location).

### Modelo de registro (referência)

```
### APPR-AAAA-MM-DD-nn — [resumo da operação]
- Tarefa/persona: [tarefa, persona e lote quando aplicável]
- Operação exata pretendida: [comando/ação literal]
- Motivo: [por que é necessária para o escopo aprovado]
- Risco e mitigação: [o que pode dar errado; como contê-lo]
- Diretório/escopo: [worktree/branch/arquivos afetados]
- Progresso preservado: [estado da tarefa: arquivos, commits parciais, próxima etapa]
- Tarefas dependentes: [o que aguarda esta operação]
- Próxima ação se aprovada: [execução + integração]
- Próxima ação se recusada: [alternativa ou fechamento da tarefa]
- Estado: aguardando / autorizada-pontual / recusada / resolvida
```

Regras:

1. O humano autoriza individualmente (por identificador) ou em conjunto (lista de identificadores), em conversa com o orquestrador.
2. Autorização pontual **não substitui a aprovação nativa** do runtime e não amplia permissões duráveis: ela apenas legitima o orquestrador a tentar/encaminhar a operação. Se o runtime exigir confirmação na execução, o pedido permanece pendente até resposta humana — responda com `once`. Nunca use `always` em sessões de agente (salva regra `allow` durável no projeto; revise/remova com `GET/DELETE /api/permission/saved` se já houver). Agentes jamais respondem aos próprios pedidos de permissão (nem os de subagentes coordenados, nem via `opencode api`); respostas pertencem ao humano no cliente.
3. Ao autorizar ou recusar, o orquestrador atualiza o campo "Estado" e a próxima ação; a entrada resolvida permanece como histórico.
4. Pedidos nativos que ocorram sem registro prévio (inesperados) viram entrada retroativa ao serem detectados, com a sessão/tarefa identificada.
5. Retentativa após recusa explícita é proibida (ver taxonomia em `docs/workflow/EXECUTION_PROTOCOL.md` §4); a próxima ação da entrada orienta o desdobramento.

## Modelo de registro de obstáculos

### [Data] [ID da tarefa] — [resumo]

- Sintoma/evidência:
- Causa confirmada ou hipótese:
- Tentativas:
- Alternativa ou dependência externa:
- Verificação da alternativa:
- Impacto no checkpoint/próxima ação:
- Estado: resolvido / aguardando / bloqueando

## Registros

### 2026-12-06 SCANNER-EXCEPTION — Scanner de shell do V2.4.3 executa comandos sem pedido

- Sintoma/evidência: `node --version` executou sem pedido nativo com personas e matriz íntegras — na sessão filha da validação final (backend_developer, clone descartável; `created→ran = +5 ms`) e reproduzido na sessão primária do orquestrador na raiz (`+4 ms`); sem erro e sem registro de permissão; a sonda de barreira na MESMA sessão foi negada com `permission.rejected` (deny fiel); webfetch/external_directory na mesma sessão pediram e foram respondidos (ask funciona quando emitido).
- Causa confirmada ou hipótese: hipótese forte (código V2.4.3 `shell/permissions.ts` + `shell/scan.ts`) — o scanner só gera request `shell` para comandos que decompõe em recursos; comandos não-extraídos executam sem assert. Teste residual: se o pedido de um comando de controle (ex.: `Get-Date`) aparece, a exceção restringe-se ao formato não-extraído; se não aparece, a classe é maior.
- Tentativas: reprodução 2× com transcript (`time.ran−time.created`); auditoria de saved approvals; `/api/agent?location…` (matriz íntegra); plugin `agent-office-bridge` examinado (somente-observador, eliminado como causa); código-fonte V2.4.3 (`permission.ts`, `policy.ts`, `shell/permissions.ts`, `shell/scan.ts`) — sem log de eventos de permissão disponível (serviço nível INFO não registra; caminho por sessão é SSE).
- Alternativa ou dependência externa: nenhuma — comportamento do runtime, não configurável pelo projeto.
- Verificação da alternativa: monitorar releases futuras do OpenCode; reavaliar na migração de versão.
- Impacto no checkpoint/próxima ação: documentado na matriz canônica (`.opencode/README.md`, seção "Exceção do scanner") e no ADR-002 rev. 4 — a barreira técnica confiável são os `deny`; a categoria B (ask) é barreira de interação sujeita ao scanner; auditoria usa transcript+Git+QA.
- Estado: resolvido (documentado; comportamento do runtime aceito)

### 2026-12-01 TEST-2026-12-01 — Explorer bloqueado por política regional do provedor

- Sintoma/evidência: erro do runtime ao despachar o subagente `explorer` — o modelo configurado está hospedado fora de EUA/Europa e a política de região da organização exige alteração na console (configuração de privacidade/regiões) para liberá-lo.
- Causa confirmada: o modelo então configurado (`opencode-go/deepseek-v4.1-flash`) está hospedado em região não permitida pela política de privacidade da organização; a execução foi bloqueada na origem, sem produzir leituras.
- Tentativas: uma única delegação; nenhum contorno foi tentado (alterar a região da conta ou trocar o modelo sem autorização).
- Alternativa ou dependência externa: modelo do `explorer` substituído no overlay local por `opencode-go/glm-5.3-flash` (identificador confirmado no catálogo do provedor em 2026-12-01); a disponibilidade regional do novo modelo ainda não foi verificada. **Região Global habilitada pelo mantenedor em 2026-12-11** — DeepSeek V4.1 Flash agora utilizável (ver `docs/workflow/MODEL_FALLBACK.md`, nota sobre região Global).
- Verificação da alternativa: concluída (2026-12-23) — sonda de fumaça autorizada pelo mantenedor e executada pelo orquestrador: subagente `explorer` com `opencode-go/glm-5.3-flash` respondeu "SONDA-OK glm-5.3-flash operacional" (evidência preservada no transcript local da sessão do subagente; franquia Go saudável no momento do teste: rolling 29%, semanal 11%, mensal 56% — nenhum medidor limitado).
- Impacto no checkpoint/próxima ação: a auditoria estrutural do teste não foi realizada por esse papel; validar o novo modelo é pré-requisito para reexecutá-la.
- Estado: resolvido (2026-12-23) — disponibilidade regional do `opencode-go/glm-5.3-flash` verificada em runtime (sonda de fumaça bem-sucedida); contingência `google/gemini-3.5-flash-lite` permanece registrada apenas como fallback opcional (registro local `docs/workflow/MODEL_FALLBACK.local.md`, não distribuído).
