# Obstáculos e recuperação

Registre apenas problemas que mudaram o plano, exigiram uma alternativa ou dependem de ação externa. Não registre conjecturas como fatos.

## Modelo de registro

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
