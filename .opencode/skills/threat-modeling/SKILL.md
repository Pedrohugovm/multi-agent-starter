---
name: Threat Modeling
description: Use when identifying assets, threats, attack surfaces, trust boundaries, or evaluating authentication, authorization, and data exposure risks.
---

# Threat Modeling

## When to use

Load this skill quando a tarefa envolve análise de segurança: identificação de ativos, ameaças e superfícies de ataque, avaliação de limites de confiança, ou análise de autenticação, autorização e isolamento.

## Workflow

1. **Identificar ativos**: O que precisa ser protegido? Dados (PII, credenciais, financeiros), funcionalidades (admin, pagamentos), disponibilidade (uptime), integridade (dados não corrompidos). Priorize por impacto de perda.
2. **Mapear superfícies de ataque**: Onde um ator malicioso pode interagir com o sistema? Endpoints, inputs de usuário, APIs, uploads, dependências externas, WebSocket/SSE, arquivos carregados.
3. **Definir limites de confiança**: Onde a autoridade muda? Frontend→Backend, Backend→Banco, Serviço→Serviço, Internet→DMZ. Cada cruzamento de fronteira é um ponto de validação obrigatório.
4. **Identificar ameaças por superfície**: Para cada superfície, enumere ameaças concretas (não genéricas):
   - **Spoofing**: alguém se passa por outro?
   - **Tampering**: dados modificados em trânsito ou em repouso?
   - **Repudiation**: ações negáveis sem log?
   - **Information Disclosure**: dados expostos indevidamente?
   - **Denial of Service**: recurso esgotável?
   - **Elevation of Privilege**: acesso além do autorizado?
5. **Analisar autenticação**: Como identidade é verificada? Tokens, sessões, chaves. Vida útil, rotação, revogação, multi-fator quando aplicável.
6. **Analisar autorização**: Cada ator acessa apenas o que deve? Verifique: RBAC/ABAC, defaults (deny vs allow), isolamento entre tenants/usuários, privilege escalation.
7. **Analisar fluxos de dados**: Onde dados sensíveis são criados, transformados, armazenados, transmitidos e destruídos? Cada etapa tem criptografia/mascaramento adequado?
8. **Priorizar riscos**: Classifique por: probabilidade × impacto. Alto (abordar antes de deploy), médio (planejar), baixo (monitorar).
9. **Propor mitigação**: Para cada risco, proponha medida concreta. Se a mitigação exigir mudança de infraestrutura, aprovação ou configuração externa, marque como "requer intervenção humana".

## Output format

```
## Threat Model

### Ativos
- <ativo> — <prioridade: crítica / alta / média / baixa>

### Superfícies de ataque
- <superfície> — <atosres com acesso>

### Limites de confiança
- <fronteira> — <validação aplicada>

### Ameaças identificadas
- <superfície> / <tipo> — <descrição> — risco: <alto/médio/baixo>

### Mitigações propostas
- <ameaça> → <mitigação> — <status: implementável / requer decisão humana>

### Riscos que exigem intervenção humana
- <risco> — <motivo>
```

## Rules

- Não presuma que o sistema já tem segurança adequada — verifique com evidências.
- Não invente ameaças irrelevantes para o contexto — priorize por impacto real.
- Se a análise revelar risco crítico sem mitigação imediata, registre bloqueio em `docs/workflow/OBSTACLES.md`.
- Não implemente correções de segurança durante a modelagem — isso é tarefa de implementadores.
