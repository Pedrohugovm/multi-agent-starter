---
name: Domain Analysis
description: Use when modeling business domains, identifying entities, aggregates, bounded contexts, or mapping actors, events, commands, and processes.
---

# Domain Analysis

## When to use

Load this skill when a tarefa envolve modelagem de domínio, identificação de entidades e agregados, delimitação de bounded contexts, mapeamento de processos de negócio ou análise de dependências entre domínios (Domain-Driven Design).

## Workflow

1. **Mapear atores**: Identifique todos os papéis que interagem com o domínio — usuários, sistemas externos, serviços automatizados.
2. **Identificar entidades**: Objetos de negócio com identidade própria e ciclo de vida (ex.: `Pedido`, `Usuário`, `Fatura`). Cada entidade tem atributos e invariantes.
3. **Identificar value objects**: Objetos imutáveis sem identidade, definidos por seus valores (ex.: `Email`, `Endereço`, `Dinheiro`). Se dois value objects têm os mesmos valores, são intercambiáveis.
4. **Definir agregados**: Agrupe entidades e value objects sob uma raiz de agregado que garante consistência transacional (ex.: `Pedido` contém `Itens`). A raiz é a única via de acesso externo.
5. **Delimitar bounded contexts**: Identifique fronteiras onde um modelo de domínio é válido. O mesmo termo pode ter significados diferentes em contextos distintos (ex.: "Cliente" no contexto de vendas vs. suporte).
6. **Mapear eventos**: Liste eventos de domínio que já ocorreram ou devem ocorrer (ex.: `PedidoCriado`, `PagamentoAprovado`). Use Event Storming quando o fluxo for complexo.
7. **Mapear comandos e processos**: Para cada evento, identifique o comando que o dispara e o processo que o orquestra. Diferencie comandos (intenção de mudança) de queries (leitura sem efeito colateral).
8. **Identificar dependências entre domínios**: Onde um contexto depende de outro, documente a interface (eventos compartilhados, APIs, dados replicados).

## Output format

```
## Bounded Contexts

### <Contexto>
- **Entidades**: <lista com invariantes>
- **Value objects**: <lista>
- **Agregados**: <raiz e membros>
- **Eventos**: <lista com gatilho e efeito>
- **Comandos**: <lista com ator e validações>
- **Dependências**: <contextos adjacentes e interfaces>
```

## Rules

- Não decida arquitetura técnica (isso é do tech_lead).
- Não implemente código.
- Priorize a linguagem do domínio (ubiquitous language) sobre jargão técnico.
- Event Storming é opcional — use quando o fluxo tiver mais de 5 eventos inter-relacionados.
- Diferencie fatos confirmados de premissas sobre o comportamento do negócio.
