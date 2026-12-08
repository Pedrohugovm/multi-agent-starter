# Personas de agentes

Este diretório é a definição canônica e independente de ferramenta para cada papel. Adaptadores devem apontar para estes arquivos e conter somente as configurações ou instruções concisas exigidas pela ferramenta.

| Persona | Quando usar |
|---|---|
| [orchestrator](orchestrator.md) | Para coordenar tarefas, lotes, dependências, delegação e entrega. |
| [systems_analyst](systems_analyst.md) | Para esclarecer atores, requisitos, fluxos, regras de negócio e critérios de aceite. |
| [tech_lead](tech_lead.md) | Para avaliar decisões de arquitetura, impacto transversal e riscos. |
| [explorer](explorer.md) | Para investigar sem modificar arquivos. |
| [developer](developer.md) | Para implementar trabalho sem necessidade de separar frontend e backend. |
| [backend_developer](backend_developer.md) | Para tarefas de backend quando esse limite existir no projeto. |
| [frontend_developer](frontend_developer.md) | Para tarefas de interface/cliente quando esse limite existir no projeto. |
| [dba](dba.md) | Para modelagem de dados, schemas, migrations versionadas, integridade, desempenho de queries e revisão de alterações de banco. |
| [devops](devops.md) | Para ambientes locais (Docker/Compose), CI/CD, automação de builds/testes, configuração de aplicações e observabilidade. |
| [qa](qa.md) | Para revisar comportamento e evidências de validação de forma independente. |
| [integrator](integrator.md) | Para integrar trabalho isolado e verificar o resultado combinado. |

O orquestrador escolhe o menor conjunto de papéis adequado. Desenvolvedores especializados são opcionais e devem ser usados somente quando a estrutura do projeto e a tarefa justificarem essa divisão.

Somente o orquestrador convoca subagentes; personas subordinadas não delegam. A delegação recursiva é proibida nesta versão do template e sua alteração exige revisão explícita da configuração e da arquitetura.
