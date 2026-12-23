---
name: Architecture Review
description: Use when evaluating architecture options, analyzing component dependencies, assessing coupling, comparing technical alternatives, or reviewing architectural impact of changes.
---

# Architecture Review

## When to use

Load this skill when a tarefa envolve avaliação de arquitetura, comparação de alternativas técnicas, análise de impacto transversal, avaliação de dívida técnica ou revisão de componentes e dependências.

## Workflow

1. **Coletar contexto**: Leia a especificação do systems_analyst (se disponível), ADRs existentes (`docs/architecture/decisions/`), e o estado atual do workspace. Não repita leituras já feitas.
2. **Modelar visualização (quando aplicável)**: Use C4 Model quando a arquitetura tiver mais de dois níveis de abstração relevantes — Context (sistema e atores externos), Container (aplicações e armazenamentos), Component (módulos internos). Pule se a visão for trivial.
3. **Avaliar componentes**: Para cada componente relevante, avalie: responsabilidade única, coesão interna, acoplamento externo, e se a interface está clara.
4. **Identificar dependências e acoplamento**: Mapeie quem depende de quem. Alta dependência circular ou acoplamento a detalhes internos (não interfaces) são riscos.
5. **Comparar alternativas**: Liste no mínimo duas abordagens viáveis. Para cada uma: benefícios, custos, riscos, complexidade de implementação e reversibilidade. Considere design patterns apenas quando resolvem um problema concreto — não aplique indiscriminadamente.
6. **Analisar impacto transversal**: Identifique quais outros componentes, fluxos ou personas são afetados pela mudança. Marque impacto em: trabalho paralelo, dados, migração, operação.
7. **Avaliar atributos não funcionais**: Desempenho (throughput, latência), escalabilidade (horizontal, vertical), custos operacionais (infra, manutenção), e disponibilidade.
8. **Avaliar dívida técnica**: Identifique atalhos existentes, abstrações inadequadas, ou decisões que precisarão revisão. Classifique: baixa (monitorar), média (planejar), alta (abordar).
9. **Recomendar**: Escolha uma abordagem com justificativa baseada em evidências, não em preferência. Indique riscos residuais e critérios de validação.

## Output format

```
## Avaliação de Arquitetura

### Abordagem recomendada
- **Decisão**: <abordagem escolhida>
- **Justificativa**: <evidências e racional>
- **Riscos**: <riscos aceitos e mitigação>
- **Critérios de validação**: <como verificar que funciona>

### Alternativa(s)
- <abordagem> — <por que não foi escolhida>

### Impacto transversal
- <componentes/fluxos afetados>

### Dívida técnica identificada
- <item> — <classificação>
```

## Rules

- Não implemente código.
- Não transforme preferências pessoais em requisitos — compare apenas opções que alterem a decisão materialmente.
- Registre ADRs para decisões duráveis (use a skill `adr-management`).
- Se a decisão exigir aprovação humana (risco alto, irreversibilidade, custo), identifique explicitamente.
