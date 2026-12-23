---
name: Requirements Engineering
description: Use when refining requirements, defining acceptance criteria, identifying ambiguities, or establishing traceability between requirements, tasks, and tests.
---

# Requirements Engineering

## When to use

Load this skill when the task involves levantamento, refinamento, rastreabilidade ou verificação de requisitos — funcionais e não funcionais — ou quando é necessário identificar ambiguidades, contradições e requisitos implícitos.

## Workflow

1. **Coletar contexto**: Leia as especificações existentes (`docs/features/inbox/`), o contexto do produto (`docs/product/PRODUCT_CONTEXT.md`) e os requisitos previamente aprovados. Não repita leituras já feitas na mesma tarefa.
2. **Identificar atores e objetivos**: Quem usa o sistema, o que cada ator precisa realizar e quais restrições se aplicam.
3. **Classificar requisitos**: Separe funcionais (o que o sistema faz) de não funcionais (como o sistema se comporta: desempenho, segurança, usabilidade, compatibilidade). Marque cada requisito com identificador único para rastreabilidade.
4. **Derivar critérios de aceite**: Cada requisito deve produzir pelo menos um critério verificável — observável, mensurável ou testável. Se não for possível derivar critério verificável, marque como "requer decisão".
5. **Identificar ambiguidades e contradições**: Liste termos vagos ("rápido", "seguro", "amigável"), requisitos conflitantes e lacunas. Cada ambiguidade deve virar pergunta explícita ou premissa declarada.
6. **Descobrir requisitos implícitos**: Identifique o que o sistema precisa fazer mas que ninguém pediu explicitamente — validação de dados, tratamento de erros, auditoria, permissões, persistência. Marque como "implícito — confirmar".
7. **Estabelecer rastreabilidade**: Cada requisito deve rastrear para: tarefa(s) que o implementam, teste(s) que o verificam e decisão(ões) que o justificam. Use identificadores simples (ex.: REQ-01 → TASK-03 → TEST-07).

## Output format

```
## Requisitos

### REQ-01 (funcional) — <título>
- **Descrição**: <o que o sistema faz>
- **Ator**: <quem interage>
- **Critério de aceite**: <verificável>
- **Rastreia para**: TASK-XX, TEST-XX
- **Status**: confirmado / premissa / requer decisão

### REQ-02 (não funcional) — <título>
...
```

## Rules

- Não invente fatos — diferencie fatos confirmados, premissas e perguntas abertas.
- Não decida arquitetura técnica definitiva (isso é do tech_lead com `architecture-review`).
- Não implemente código.
- Pergunte somente quando a resposta alterar materialmente o comportamento, a segurança, os dados ou a compatibilidade.
- Registre bloqueios em `docs/workflow/OBSTACLES.md` quando a falta de informação impedir uma especificação segura.
