# Fallback de modelos e franquias (OpenCode Go)

Procedimento assistido para falhas de modelo e gestão de franquia, usando apenas capacidades nativas do OpenCode 2.4.3 — sem plugins, daemons ou serviços externos. O fallback é **coordenado pelo orquestrador** (ou pelo humano, se o orquestrador cairu) e nunca substitui a persona.

## Franquias do OpenCode Go (regras oficiais)

- **Todos os modelos Go compartilham a mesma franquia** (allowance única); trocar de modelo não recarrega limite.
- **Janela de 5 horas** = 20% da franquia mensal; inicia no primeiro uso do período.
- **Semanal** = 50% da mensal; reseta **segunda-feira 00:00 UTC**.
- **Mensal** reseta no início do novo período pago.
- **Extra Usage** (débito do saldo pay-as-you-go após esgotar limites) deve permanecer **DESLIGADO** — o template não contrata créditos nem ativa cobranças.
- Modelos free do provedor `opencode` têm **limite diário próprio** e continuam utilizáveis quando o Go esgota; `openrouter/openrouter/free` é alternativa quando configurada e disponível na conta. Modelos "contributor/free limited time" (Beam, Iceman, SubQ) ficam **excluídos** (treinam com os dados e são temporários).

### Consulta (autônoma, sem scraping)

| Fonte | Como | O que retorna |
|---|---|---|
| **Endpoint local** (servidor autenticado) | `opencode api get /api/experimental/usage/limits` | Medidores ao vivo: `go.rolling` (5 h), `go.weekly`, `go.monthly` — cada um com `percent`, `limited` (bool) e `resetsAt` |
| **Endpoint público documentado** | `GET https://opencode.ai/inference/go/v1/usage` (Bearer = chave pessoal do assinante) | `status` (`ok`/`rate-limited`), `percent`, `resetsAt` por medidor |
| Console web | Página Go do console | Mesmos medidores, uso corrente |

O orquestrador consulta o medidor **local** antes de delegar lotes longos e ao planejar o turno; valores verificados em 2026-12-06: rolling 6%, semanal 48%, mensal 24%.

### Distinção de erros

| Sinal | Diagnóstico | Ação |
|---|---|---|
| `RateLimit` com `retry-after` (o runtime retenta sozinho, ≤10×) | Limite transitório | Aguardar retentativa nativa — nada a fazer |
| Medidor `rate-limited` (rolling/semanal/mensal) | **Franquia esgotada** | Trocar de modelo Go **não resolve** (franja compartilhada) → ir a free models ou bloqueio recuperável |
| Falha de resolução "Model unavailable" | Modelo específico fora do catálogo/habilitado | Alternativa Go da persona |
| 403 por política de região/hospedagem | Indisponibilidade **regional** | Alternativa Go da persona (regiões padrão Europa/EUA; DeepSeek/LongCat exigem "Global" nas configurações de privacidade — verificado no caso do antigo `explorer`) |
| 401 / 403 `EntitlementError` | Credencial inválida / assinatura Go ausente | Bloqueio recuperável; decisão humana |
| `Transport`/`Timeout` (rede local) | Transitório | O runtime retenta; se persistir, bloqueio recuperável |

O evento `session.retry.scheduled` no transcript mostra o erro e a retentativa agendada — é a evidência de falha transitória.

## Estratégia de fallback por persona

Ordem de prioridade (conforme decisão do mantenedor):

1. **Modelo principal configurado** (overlay local, atual).
2. **Alternativa autorizada do OpenCode Go** (mesma persona, mesma franquia) — **somente quando a falha não é esgotamento da franquia**.
3. **Modelo explicitamente gratuito** (`opencode` free ou `openrouter/openrouter/free` configurado) — compatível com a tarefa.
4. **Bloqueio recuperável** — nenhum alternativa disponível.

| Persona | Principal (atual) | Alternativa Go |
|---|---|---|
| orchestrator | opencode-go/glm-5.3 | glm-5.3-flash → gpt-6-luna |
| systems_analyst | opencode-go/glm-5.3 | glm-5.3-flash → gpt-6-luna |
| tech_lead | opencode-go/kimi-k3.1-pro | kimi-k3 → glm-5.3 |
| explorer | opencode-go/glm-5.3-flash | glm-5.3 → gpt-6-luna |
| developer | opencode-go/deepseek-v4.1-flash#max | glm-5.3 → glm-5.3-flash → gpt-6-luna |
| backend_developer | opencode-go/deepseek-v4.1-flash#max | glm-5.3 → glm-5.3-flash → gpt-6-luna |
| frontend_developer | opencode-go/kimi-k3.1-pro | kimi-k3 → glm-5.3 |
| dba | opencode-go/glm-5.3 | glm-5.3-flash → gpt-6-luna |
| devops | opencode-go/glm-5.3 | glm-5.3-flash → gpt-6-luna |
| qa | opencode-go/gpt-6-luna | glm-5.3-flash → glm-5.3 |
| integrator | opencode-go/glm-5.3 | glm-5.3-flash → gpt-6-luna |

Escolhas de mesma família primeiro (GLM↔GLM-Flash, Kimi↔Kimi) para preservar estilo/comportamento e reduzir custo de franquia (flash tem ~2,4× mais requisições por janela que o principal).

**Nota sobre DeepSeek V4.1 Flash (`#max`)**: requer a configuração de **região Global** nas configurações de privacidade do workspace OpenCode Console (Settings → Privacy → Regions). O mantenedor habilitou esta opção manualmente em 2026-12-11; sem ela, o modelo é bloqueado na origem pela política regional. A escolha deste modelo é **opcional e substituível** — os fallbacks listados (GLM-5.3, GLM-5.3 Flash, GPT-6 Luna) operam em qualquer região padrão. A variante `#max` define esforço de raciocínio máximo (`reasoningEffort: "max"`), preservada nas trocas de sessão via `Model.Ref`.

### Como trocar (mecanismos nativos, sem tocar em config global)

- **Sessão primária (humano, na TUI):** `/models` — aplica à sessão corrente; não reescreve a config.
- **Sessão qualquer (orquestrador/humano, via API local):** `opencode api POST /api/session/{id}/model` (`switchModel`) — vale para a sessão do orquestrador e para filhos. **Verificado em runtime (2026-12-07)**. No Windows PowerShell 5.1, passe o corpo com aspas simples externas e `\"` interno (o mangling nativo de aspas descarta aspas duplas cruas e rejeita corpos válidos — verificado: `--data '{\"model\":{\"providerID\":\"opencode-go\",\"id\":\"<modelo>\"}}'`); a resposta de sucesso é vazia — confirme com `opencode api get /api/session/{id}`.
- **Retomada scriptada:** `opencode run --session <id> --model opencode-go/<alternativa> "Retome a partir do item X do checkpoint"`.
- **Subagente em nova delegação:** o orquestrador repassa o parâmetro `model` na ferramenta `subagent` somente com pedido explícito do humano; senão troca via API na sessão do filho.

A troca **não altera** agente, perfil nem permissões — a persona permanece; o transcript e o progresso ficam preservados na mesma sessão.

### Papel autônomo do orquestrador (implementado por instrução da persona)

O orquestrador **coordena o fallback sem autorização humana por troca entre modelos permitidos** (persona canônica `docs/agents/orchestrator.md` e perfil `.opencode/agents/orchestrator.md` instruem este papel; a matriz libera as consultas e a troca):

1. **Identificar falha persistente** de modelo em filhos ou na sessão principal: retentativas nativas esgotadas (o runtime tenta ≤10× por conta própria — falha transitória não é motivo de troca), `session.retry.scheduled` recorrente no transcript, falha de resolução "Model unavailable", bloqueio regional.
2. **Consultar a franquia quando pertinente** (`opencode api get /api/experimental/usage/limits`) — obrigatório quando o sintoma é `rate-limited`: esgotamento da franquia compartilhada **não se resolve trocando de modelo Go**.
3. **Selecionar a alternativa previamente autorizada** na tabela acima (mesma persona; OpenCode Go na mesma franquia quando a falha é do modelo, modelos free quando a franquia esgotou; nunca modelos pagos adicionais — Extra Usage permanece desligado).
4. **Aplicar por sessão** (`opencode api POST /api/session/{id}/model`) preservando persona, permissões, sessão e progresso — não recriar a tarefa, não substituir a persona por agente genérico (proibição do pré-voo).
5. **Sem alternativa**: registrar bloqueio recuperável (fila quando depender de decisão humana; registro com `resetsAt` quando depender de janela de franquia), preservar progresso, liberar a vaga, seguir com tarefas independentes.

A **falha do próprio orquestrador** permanece com retomada humana (abaixo) — ele registra a instrução exata e a âncora do checkpoint antes de encerrar.

### O que o fallback nunca faz

- Substituir a persona por agente genérico (proibição do pré-voo — o genérico roda com permissões default `* → allow`, fora da matriz).
- Usar OpenCode Zen ou modelos pagos do OpenRouter.
- Ativar cobranças (Extra Usage permanece desligado).
- Alterar configurações globais (trocas são por sessão ou pelo overlay local do projeto).
- Repetir indefinidamente operações malsucedidas (transitórios são do runtime, ≤10×; negativas explícitas seguem a taxonomia de retentativa do `docs/workflow/EXECUTION_PROTOCOL.md` §4).
- Reiniciar tarefas concluídas ou descartar alterações/commits parciais (a troca não toca o filesystem; Git/worktrees preservados).

## Falha do próprio orquestrador

O orquestrador não troca o próprio modelo sozinho (a troca pertence ao cliente/API, e o desenho centraliza no humano). Procedimento:

1. Ao detectar falha persistente do próprio modelo, o orquestrador registra no relatório/obstáculo a **instrução exata de retomada**: `/models` na TUI (mantém a sessão) ou `opencode run --session <ID> --model opencode-go/<alternativa> "Retome do item X do checkpoint"`.
2. O **checkpoint** (`docs/workflow/CHECKPOINT.md`) é a âncora de retomada — suficiente para continuar sem a sessão viva.
3. Se o orquestrador não conseguir nem reportar, o humano aplica o mesmo caminho a partir do checkpoint; a retomada mantém a persona (nunca substituída).

## Bloqueio recuperável (nenhuma alternativa disponível)

1. Registrar a pendência em `docs/workflow/OBSTACLES.md` (fila de aprovações quando depender de decisão humana; seção de registros quando depender de janela de franquia — anotar o `resetsAt` do medidor).
2. Preservar alterações e commits parciais (kit/`Save-TaskCommit`; nunca descartar trabalho).
3. Liberar a vaga do subagente e continuar tarefas independentes (`docs/workflow/EXECUTION_PROTOCOL.md` §4).
4. Encerrar o lote com relatório parcial quando nada for executável; retomar via checkpoint quando a janela resetar.

## Inicialização segura

`tools/Start-OpenCode.ps1` abre o OpenCode sempre na raiz do projeto derivado do template, validando configuração e perfis, com sessão nova por padrão — evita iniciar na pasta pai (onde a configuração não carrega e o runtime usa agentes genéricos permissivos, causa raiz do drill 2).

## Status de implementação

**Implementado e verificado em código/documentação:** regras de franquia (fonte: documentação oficial do Go); dois caminhos de consulta sem scraping (endpoint local verificado ao vivo em 2026-12-06; endpoint público documentado); tabela de alternativas previamente autorizadas; mecanismos nativos de troca por sessão (comprovados pela documentação/OpenAPI e pela API local: `POST /api/session/{id}/model`, `opencode run --model`); instrução explícita do papel autônomo do orquestrador na persona canônica e no perfil do runtime; matriz liberando as consultas e a troca; procedimento de bloqueio recuperável; caminho de retomada humana para a falha do orquestrador.

**Depende de validação em runtime (pendente):** identificação em runtime de falha regional persistente (`explorer`/`glm-5.3-flash`); comportamento do medidor local sob franquia esgotada. A retentativa nativa transitória (RateLimit/5xx/Transport) é comportamento do OpenCode 2.4.3 verificado em código-fonte, mas ainda não foi observada em operação neste workspace.

**Validado em runtime (2026-12-07, validação breve):** troca de modelo da sessão de um subagente (`qa`: `gpt-6-luna` → `glm-5.3-flash` → restaurado) preservando persona, sessão, transcript e permissões (sonda de barreira negada com `permission.rejected` sob o modelo alternativo); microtarefa de continuação executada pelo modelo alternativo na mesma sessão; consulta de franquia e toda a validação **sem nenhum pedido nativo**.
