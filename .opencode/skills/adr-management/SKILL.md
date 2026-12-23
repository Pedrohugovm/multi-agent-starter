---
name: ADR Management
description: Use when creating or updating Architecture Decision Records, checking for contradictions with existing decisions, or identifying when a decision needs human approval.
---

# ADR Management

## When to use

Load this skill quando for necessário criar, atualizar ou revisar um Architecture Decision Record (ADR), verificar contradições com decisões anteriores, ou identificar quando uma decisão arquitetônica precisa de aprovação humana.

## Workflow

1. **Identificar a decisão**: O que está sendo decidido? É durável (mudará o desenho por meses/anos) ou pontual (detalhe de implementação)? Somente decisões duráveis viram ADR.
2. **Verificar ADRs existentes**: Leia `docs/architecture/decisions/` e identifique decisões que já tocam no mesmo assunto. Use o template em `docs/architecture/decisions/ADR-TEMPLATE.md`.
3. **Verificar contradições**: A nova decisão invalida, enfraquece ou contradiz uma anterior? Se sim, a decisão anterior precisa ser marcada como superada — não deixe ADRs contraditórios ativos.
4. **Registrar contexto**: Qual problema força esta decisão agora? Que restrições se aplicam (técnicas, de equipe, de prazo)?
5. **Documentar alternativas**: Liste ao menos duas abordagens consideradas. Para cada: por que foi escolhida ou descartada.
6. **Registrar consequências**: O que muda (positivo e negativo) após a decisão? O que se torna mais difícil, impossível ou mais fácil?
7. **Identificar necessidade de aprovação humana**: A decisão envolve: segurança, privacidade de dados, custos recorrentes, dependências de terceiros, ou irreversibilidade? Se sim, marque explicitamente como "requer aprovação humana" e registre em `docs/workflow/OBSTACLES.md`.
8. **Escrever o ADR**: Use o formato do template. Título descritivo, contexto, decisão, alternativas, consequências, status.

## ADR format (resumo)

```markdown
# ADR-XXX: <título da decisão>

- Estado: proposta / aceita / superada
- Data: AAAA-MM-DD
- Funcionalidades relacionadas: <quando aplicável>

## Contexto
<por que esta decisão é necessária agora>

## Decisão
<o que foi decidido, em 1-3 frases>

## Alternativas consideradas
- <alternativa> — <por que não>

## Consequências
- <o que melhora>
- <o que piora ou fica mais difícil>

## Validação
<como verificar que a decisão está sendo respeitada>
```

## Rules

- Não crie ADR para detalhes de implementação que não sejam duráveis.
- Não contradiga ADRs ativos — se a nova decisão conflita, marque a anterior como superada.
- ADRs são registros de decisão, não especificações de implementação.
- Se a decisão for reversível e de baixo impacto, registre como comentário no código ou documento de tarefa, não como ADR.
- Toda ADR nova deve ser numerada sequencialmente a partir da última existente.
