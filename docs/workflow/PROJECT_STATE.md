# Estado do template

Este arquivo descreve o estado inicial esperado ao adotar o template. Substitua os itens pelos fatos do projeto após a configuração inicial. Os registros detalhados do ambiente de teste deste workspace ficam em `docs/workflow/EXECUTION_LOG.md` (seção "Registros do ambiente de teste") e não devem ser distribuídos com o template.

## Infraestrutura documental

- [x] Ponto de entrada compartilhado em `AGENTS.md`.
- [x] Personas canônicas em `docs/agents/`.
- [x] Modelo de contexto do produto.
- [x] Modelos de especificação, decisão, obstáculo e checkpoint.
- [ ] Contexto e regras do produto preenchidos e revisados.
- [ ] Repositório e branch-base configurados pelo responsável pelo projeto.

## Clientes de desenvolvimento

- [x] Perfis e configuração do Codex cobrindo as nove personas (oito convocáveis; orquestrador representado pela sessão principal — ver `.codex/README.md`).
- [x] Adaptador de projeto do OpenCode configurado (perfis, comandos e permissões-base).
- [x] Validação inicial de runtime executada no OpenCode 2.4.3 (descoberta, delegação paralela, execução assíncrona e consolidação); validações restantes listadas abaixo.
- [ ] Outros clientes configurados, se aplicável.

## Estado de validação do adaptador OpenCode

Os arquivos de configuração e perfis foram preparados para OpenCode V2.4.3. A validação inicial de runtime (2026-12-01) confirmou: orquestrador reconhecido e executado com GLM-5.3, oito subagentes personalizados descobertos, três delegações reais em bloco paralelo com execução assíncrona e consolidação de resultados. Resultados, limitações e correções estão registrados em `docs/workflow/EXECUTION_LOG.md`.

Pendências de validação: disponibilidade regional do novo modelo do `explorer` (`opencode-go/glm-5.3-flash`), validação adversarial das permissões, limite máximo de concorrência e comportamento sem fallback automático (por design). O overlay `.opencode/opencode.jsonc` é local e ignorado pelo Git; não contém credenciais. O exemplo versionável do formato está em `.opencode/opencode.models.example.jsonc`.

## Integrações opcionais

- [ ] MegaMemory habilitado e validado, se desejado.
- [ ] Integrações futuras avaliadas e aprovadas pelo projeto.

## Produto

Ainda não há requisitos de produto neste template. Não deduza produto, linguagem, framework, modelo ou provedor a partir da estrutura.
