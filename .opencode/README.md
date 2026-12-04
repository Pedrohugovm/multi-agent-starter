# Adaptador OpenCode

Este diretório contém perfis e comandos do OpenCode. As definições completas das responsabilidades permanecem em `docs/agents/`; cada perfil aponta para sua persona canônica para evitar fontes concorrentes.

## Configuração compartilhada e local

- `../opencode.jsonc` contém configuração compartilhada, permissões base e o agente principal.
- `agents/` define os perfis e seus limites específicos.
- `commands/` define atalhos de fluxo que reutilizam esses perfis e documentos versionados.
- `opencode.jsonc` neste diretório é um overlay local ignorado pelo Git para preferências de modelo deste workspace. Não inclua credenciais nele.
- `opencode.models.example.jsonc` é um exemplo versionável desse overlay: demonstra o formato e a substituição de provedor/modelo, mas não é carregado automaticamente. Copie-o para `opencode.jsonc` neste diretório para aplicar localmente e liste apenas os agentes que deseja sobrescrever.

OpenCode combina o arquivo raiz com a configuração em `.opencode/`, que tem precedência para sobreposições. Credenciais devem ser geridas pelo mecanismo de autenticação do cliente ou pelo ambiente, nunca commitadas no template. Para escolher um modelo manualmente no OpenCode, use `/models`; `openrouter/openrouter/free` é uma opção de roteador gratuito quando disponível na conta. O template não configura fallback automático. Modelos podem estar sujeitos a restrições de hospedagem/região da conta (por exemplo, política de privacidade da organização); valide a disponibilidade de cada modelo no próprio OpenCode antes de depender dele.

## Limites de automação

As permissões reduzem ações sensíveis e impedem ferramentas de execução genérica. Git somente-leitura (`status/diff/log/show/branch --list/worktree list/merge-base`) e o kit validado `tools/batch/*.ps1` (prefixos exatos de invocação) são liberados; escrita Git (`add/commit/merge/worktree add/remove`) passa somente por esses scripts, que validam lote, worktree, branch, escopo e arquivos — ver `docs/workflow/GIT_WORKTREES.md`. Push é negado por regra e por policy. A concorrência máxima de três subagentes e os limites dinâmicos de propriedade de arquivos são políticas descritas nos prompts/documentos, não garantias técnicas do OpenCode. O limite de profundidade de subagentes é configurado em um nível, e cada perfil de subagente nega nova delegação; a delegação recursiva é proibida por política nesta versão do template e sua alteração exige revisão explícita da configuração e da arquitetura. Comandos de shell continuam sujeitos a confirmação quando não cobertos por regra específica. Os utilitários nativos de worktree/sessão do OpenCode não têm ação de permissão documentada; instruções e revisão de diffs são o controle. Este diretório também pode receber `worktree.directory` no overlay local para alinhar a ferramenta nativa de worktree à área do runbook.

As diferenças funcionais entre os adaptadores OpenCode e Codex estão documentadas em `.codex/README.md`.
