# Adaptador Codex

Este diretório contém a configuração do Codex como adaptador do template. As responsabilidades completas das personas permanecem em `docs/agents/`; cada arquivo de agente aponta para sua persona canônica. As regras compartilhadas ficam em `AGENTS.md`.

## Cobertura das personas

- **Orquestrador:** representado pela sessão principal do Codex, que assume a persona `docs/agents/orchestrator.md` por meio de `AGENTS.md`. O Codex não possui equivalente ao `default_agent` do OpenCode; não existe `agents/orchestrator.toml` porque um orquestrador convocável como subagente contradiz a política de delegação (somente o orquestrador convoca).
- **Oito personas convocáveis** em `agents/*.toml`: `systems_analyst`, `tech_lead`, `explorer`, `developer`, `backend_developer`, `frontend_developer`, `qa` e `integrator`.

## Formato dos agentes

Conforme a documentação oficial do Codex (Subagents e Configuration Reference): cada arquivo em `agents/` define um agente com campos obrigatórios `name`, `description` e `developer_instructions`; `name` é o identificador real e o nome do arquivo é apenas convenção. Campos opcionais (`model`, `model_reasoning_effort`, `sandbox_mode`, `mcp_servers`, `skills.config`) são herdados da sessão principal quando omitidos. Um agente personalizado com o nome de um agente embutido (por exemplo, `explorer`) tem precedência sobre ele. Arquivos de projeto só são carregados quando o projeto é confiável (trusted).

## Delegação e limites

- Somente a sessão principal (orquestrador) convoca agentes; cada perfil em `agents/` é instruído a não delegar.
- `config.toml` define `max_concurrent_threads_per_session = 3` (não conta a thread principal), alinhado à política documentada de até três subagentes simultâneos.
- `config.toml` fixa `max_depth = 1`. Limitação: relatos de terceiros sobre backends recentes do Codex indicam que essa chave pode ser ignorada e que subagentes podem receber ferramentas de spawn; a proibição documental é o controle primário e a profundidade deve ser revalidada em runtime.
- O template não fixa `model` nem `agents.default_subagent_model`: permanece independente de provedor.

## Diferenças funcionais em relação ao adaptador OpenCode

| Aspecto | OpenCode | Codex |
|---|---|---|
| Perfis de agente | Markdown com frontmatter em `.opencode/agents/*.md` | TOML em camadas em `.codex/agents/*.toml` |
| Agente principal | `default_agent: orchestrator` em `opencode.jsonc` | Sem equivalente; a sessão principal assume o orquestrador via `AGENTS.md` |
| Permissões por agente | Frontmatter `permissions` com allow/deny por ação/recurso | Sem permissões por agente; sandbox/aprovações vêm da sessão principal e instruções não são limites técnicos |
| Impedir subdelegação | Perfis negam a ação `subagent` e `experimental.subagent_depth = 1` | `max_depth = 1` no backend v1; possivelmente ignorado em backends atuais — instruções são o controle primário |
| Roteamento de modelos | Overlay local `.opencode/opencode.jsonc` (ignorado pelo Git; exemplo versionável em `opencode.models.example.jsonc`) | Campo `model` por agente ou `agents.default_subagent_model`; o template não fixa nenhum |

## Memória opcional

O servidor MCP MegaMemory permanece desativado por padrão (`enabled = false` em `config.toml`); habilitá-lo requer Node.js/npm, acesso ao pacote e autorização. O fluxo-base não depende dele.
