# Obstáculos, recuperação e fila de aprovações

Registre apenas problemas que mudaram o plano, exigiram uma alternativa ou dependem de ação externa. Não registre conjecturas como fatos. A fila de aprovações (abaixo) é escrita somente pelo orquestrador; autorizações do usuário em conversa não alteram as permissões do runtime.

## Fila de aprovações pendentes

Toda operação previsivelmente dependente de autorização humana (categoria "ask" da matriz em `.opencode/README.md`) identificada antes da invocação entra aqui — preferencialmente **sem** disparar o pedido nativo. Use um identificador sequencial por dia (`APPR-AAAA-MM-DD-nn`).

### Modelo de registro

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
2. Autorização pontual **não amplia permissões do runtime**: na execução, a operação pode gerar pedido nativo de confirmação — responda com `once`. Nunca use `always` em sessões de agente (salva regra `allow` durável no projeto; revise/remova com `GET/DELETE /api/permission/saved` se já houver).
3. Ao autorizar ou recusar, o orquestrador atualiza o campo "Estado" e a próxima ação; a entrada resolvida permanece como histórico.
4. Pedidos nativos que ocorram sem registro prévio (inesperados) viram entrada retroativa ao serem detectados, com a sessão/tarefa identificada.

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

### 2026-12-01 TEST-2026-12-01 — Explorer bloqueado por política regional do provedor

- Sintoma/evidência: erro do runtime ao despachar o subagente `explorer` — o modelo configurado está hospedado fora de EUA/Europa e a política de região da organização exige alteração na console (configuração de privacidade/regiões) para liberá-lo.
- Causa confirmada: o modelo então configurado (`opencode-go/deepseek-v4.1-flash`) está hospedado em região não permitida pela política de privacidade da organização; a execução foi bloqueada na origem, sem produzir leituras.
- Tentativas: uma única delegação; nenhum contorno foi tentado (alterar a região da conta ou trocar o modelo sem autorização).
- Alternativa ou dependência externa: modelo do `explorer` substituído no overlay local por `opencode-go/glm-5.3-flash` (identificador confirmado no catálogo do provedor em 2026-12-01); a disponibilidade regional do novo modelo ainda não foi verificada.
- Verificação da alternativa: pendente — teste de fumaça do `explorer` quando autorizado.
- Impacto no checkpoint/próxima ação: a auditoria estrutural do teste não foi realizada por esse papel; validar o novo modelo é pré-requisito para reexecutá-la.
- Estado: aguardando
