# multi-agent-starter

Estrutura inicial, independente de produto, linguagem, framework e provedor, para projetos de software desenvolvidos com agentes de IA. O cliente principal pretendido é o OpenCode, mantendo compatibilidade com o Codex. Este repositório contém documentação de processo e adaptadores, sem código de aplicação.

## Escopo atual

**Disponível:** instruções compartilhadas em `AGENTS.md`, personas canônicas, modelos de funcionalidades e ADRs, documentação de execução e retomada, `.gitignore`, adaptador OpenCode (perfis, comandos e permissões de lote), arquivos de configuração/perfis do Codex (com modos de compatibilidade com worktrees C1/C2), repositório Git na branch `main`, decisões ADR-001/ADR-002 e runbook de lotes com branches/worktrees (`docs/workflow/GIT_WORKTREES.md`), kit PowerShell validado em `tools/batch/` (29/29 testes determinísticos), matriz de permissões de **autonomia operacional** (`.opencode/README.md`; rotinas versionáveis, destrutivos e main negados sem pedido), fallback de modelos coordenado pelo orquestrador com consulta de franquias do OpenCode Go (`docs/workflow/MODEL_FALLBACK.md`) e inicialização sempre-na-raiz (`tools/Start-OpenCode.ps1`), **seis skills especializadas** em `.opencode/skills/` — `requirements-engineering` e `domain-analysis` (systems_analyst), `architecture-review`, `adr-management` e `threat-modeling` (tech_lead) e `playwright-qa` (qa; modos LIGHT/DEFAULT/HIGH acionados por `qa_mode` na delegação). **Onze personas canônicas** (um orquestrador + dez especialistas): systems_analyst, tech_lead, explorer, developer, backend_developer, frontend_developer, **dba**, **devops**, qa, integrator.

**Política documentada e tecnicamente configurada:** após a aprovação de uma especificação para execução, os agentes operam o ciclo completo — planejamento, delegação paralela, implementação, testes, commits, integração via kit, QA, correções e relatório — **sem supervisão humana contínua**; a revisão humana acontece no início (escopo) e no fim (entregas). A ÁRVORE PRINCIPAL permanece intocada durante lotes (worktree e branch `int/<lote>` por script validado; o kit recusa merge com drift e barreiras). Push é negado estruturalmente em sessões de agente (regra e policy); operações destrutivas, checkout da main, escrita por shell sobre barreiras e endpoints administrativos são negados ou pedem aprovação; merge na `main` é humano. As permissões do OpenCode são redução de risco em camadas, **não** sandbox de sistema operacional (limitações declaradas na matriz).

**Planejado, ainda não implementado:** integração com Hermes e Nous Portal, plugin de endurecimento de isolamento por sessão e orquestração multiprocesso no Codex (modo C2). Orquestração e checkpoints são conduzidos por agente e por instruções; não há execução automática em segundo plano. MegaMemory é opcional e não é requisito para usar este template. O fallback de modelos é **coordenado pelo orquestrador** (não automático de provedor) — ver `docs/workflow/MODEL_FALLBACK.md`.

## Estrutura

- `AGENTS.md` — regras compartilhadas e links para as fontes relevantes.
- `docs/agents/` — personas canônicas, independentes de ferramenta.
- `docs/product/PRODUCT_CONTEXT.md` — modelo vazio para contexto do produto.
- `docs/features/` — preparação, especificação e execução em lote de funcionalidades.
- `docs/architecture/decisions/` — modelo e decisões arquiteturais do projeto (ADR-001: worktrees por lote).
- `docs/workflow/` — execução, estado, obstáculos, log e checkpoint de retomada; `GIT_WORKTREES.md` é o runbook canônico das operações de lote.
- `tools/batch/` — kit PowerShell de lotes (inicialização, status, commit validado, integração, recuperação, limpeza segura, replicação de overlay) e testes determinísticos.
- `.codex/` — adaptador Codex: dez personas convocáveis em `agents/` e o orquestrador representado pela sessão principal; formato, modos C1/C2 e diferenças funcionais em `.codex/README.md`.
- `opencode.jsonc` e `.opencode/` — adaptador OpenCode compartilhado, perfis e comandos; `.opencode/opencode.jsonc` é uma sobreposição local de modelos/área de worktrees ignorada pelo Git, com exemplo versionável em `.opencode/opencode.models.example.jsonc`.
- `.opencode/skills/` — seis skills especializadas associadas às personas (requirements-engineering e domain-analysis para o systems_analyst; architecture-review, adr-management e threat-modeling para o tech_lead; playwright-qa para o qa, com os modos LIGHT/DEFAULT/HIGH acionados por `qa_mode`).

Consulte `docs/README.md` para encontrar apenas a documentação necessária a cada tarefa.

## Pré-requisitos

- Git é o sistema de versionamento previsto. O responsável pelo projeto deve inicializar ou criar o repositório durante a configuração; este template não o inicializa automaticamente. Sem repositório, apenas levantamento de requisitos, planejamento e preparação de especificações podem prosseguir; lotes que dependam de branches e worktrees não são iniciados, o obstáculo é registrado e o responsável é orientado a inicializar o repositório.
- Instale separadamente o cliente de desenvolvimento escolhido. Há configurações do Codex e do OpenCode. O OpenCode foi configurado para uso local; o template não fixa provedores, modelos ou credenciais.
- Nenhuma linguagem, runtime, framework, gerenciador de pacotes ou executor de testes é imposto.
- MegaMemory é opcional. Sua configuração MCP existente para Codex está desativada por padrão; habilitá-la requer Node.js/npm e acesso ao pacote configurado. O fluxo-base não depende dela.

## Configuração pós-clone

O template não fixa provedores, modelos, credenciais nem caminhos locais. Após clonar (ou criar um repositório a partir deste template):

1. Copie o exemplo de modelos para o overlay local (ignorado pelo Git):

   ```powershell
   Copy-Item .opencode\opencode.models.example.jsonc .opencode\opencode.jsonc
   ```

2. Em `.opencode/opencode.jsonc`, substitua `"PROVIDER/MODEL"` pelos identificadores reais da sua conta: `"model"` na raiz define o padrão para sessões/comandos sem agente específico; em `"agents"`, mapeie apenas as personas que deseja sobrescrever (onze disponíveis: orchestrator, systems_analyst, tech_lead, explorer, developer, backend_developer, frontend_developer, dba, devops, qa, integrator).
3. Ajuste `"worktree.directory"` para a área deste checkout, pela convenção `$HOME/opencode-worktrees/<slug-da-pasta>-<6 hex do SHA-256 do caminho absoluto do checkout>` (unicidade por checkout — ver `docs/workflow/GIT_WORKTREES.md`), com a mesma fórmula do kit:

   ```powershell
   $p = (Resolve-Path .).Path.ToLowerInvariant()
   $sha = [System.Security.Cryptography.SHA256]::Create()
   $hex = -join ($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($p)) | ForEach-Object { $_.ToString('x2') })
   '{0}-{1}' -f ((Split-Path -Leaf $p) -replace '[^A-Za-z0-9]+', '-').Trim('-').ToLowerInvariant(), $hex.Substring(0, 6)
   ```

4. Opcional — contingência via API do Google: o bloco `"provider.google"` usa apenas a referência de variável de ambiente (`{env:GEMINI_API_KEY}`; nunca chaves reais em arquivos). Sem a variável definida no ambiente ele permanece inerte; quando definida, serve exclusivamente de fallback para indisponibilidade, rate limit ou bloqueio regional dos modelos principais — sem consumo automático (`docs/workflow/MODEL_FALLBACK.md`).
5. Abra o cliente pela inicialização segura (seção a seguir).

## Iniciar o OpenCode neste projeto

O comando definitivo para abrir o cliente na raiz correta, a partir de qualquer diretório do terminal:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File tools\Start-OpenCode.ps1
```

O script resolve a raiz pela própria posição (não pelo diretório atual do terminal), valida que a configuração, os perfis e as personas do template estão presentes, informa o caminho explicitamente ao OpenCode e abre uma **sessão nova**. Para retomar uma sessão deliberadamente:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File tools\Start-OpenCode.ps1 -SessionId ses_xxx
```

O script valida que a sessão pertence a este projeto antes de reabri-la (recusa sessões de outros diretórios). Nunca abra o OpenCode na pasta pai do checkout: sem a configuração do projeto, o runtime usa agentes genéricos permissivos, fora da matriz e das barreiras (causa raiz comprovada no drill 2 — ver `docs/workflow/GIT_WORKTREES.md`, pré-voo de personas).

Em sessão, o modelo é trocado manualmente com `/models`; o fallback coordenado pelo orquestrador (alternativas autorizadas, franquias ao vivo, bloqueio recuperável) está em `docs/workflow/MODEL_FALLBACK.md`.

## Fluxo pretendido

1. Preencha o contexto do produto e esclareça objetivos, atores, regras, restrições e perguntas abertas.
2. Prepare as especificações de funcionalidades e obtenha aprovação humana antes da implementação.
3. Para trabalho aprovado, o orquestrador identifica dependências e convoca apenas os papéis necessários. Edições paralelas seguem `docs/workflow/GIT_WORKTREES.md`: worktree e branch por tarefa, propriedade de arquivos sem sobreposição e commits/integração por scripts validados; mensagens de commit seguem a convenção em `AGENTS.md` (`<prefix>: <message>` — `feat`/`fix`/`chore`).
4. Implemente e valide os critérios de aceite; o checkpoint (escritor único) acompanha o lote no worktree de integração.
5. Registre decisões e obstáculos, integre o trabalho local e valide o resultado combinado (QA) antes da revisão humana.
6. Solicite autorização explícita antes de publicação externa, merge na main ou limpeza com trabalho não preservado.

Os comandos OpenCode acionam os fluxos documentados, mas a coordenação é executada pelo agente. Somente o orquestrador convoca subagentes; a delegação recursiva é proibida nesta versão e sua alteração exige revisão explícita da configuração e da arquitetura. A política de até três subagentes simultâneos não é tecnicamente imposta no OpenCode (o Codex impõe três threads por sessão); não há detecção automática de checkpoints nem fallback de provedor. Consulte `.opencode/README.md` para configuração local de modelos e limites do adaptador, `.codex/README.md` para os modos do Codex e `docs/workflow/GIT_WORKTREES.md` para as operações de lote e suas limitações.

As skills especializadas (`.opencode/skills/`) são carregadas sob demanda quando a tarefa corresponde à sua descrição: `requirements-engineering` e `domain-analysis` apoiam o systems_analyst na preparação de especificações e na análise de domínio; `architecture-review`, `adr-management` e `threat-modeling` apoiam o tech_lead em decisões arquiteturais e riscos; `playwright-qa` apoia o qa com três modos — **LIGHT** (sem navegador), **DEFAULT** (happy path; padrão quando `qa_mode` não é especificado) e **HIGH** (cobertura aprofundada proporcional ao risco) — definidos pelo orquestrador na delegação, sem rebaixamento silencioso.


