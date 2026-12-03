# Preparar uma especificação de funcionalidade

Use este prompt como apoio para transformar uma ideia em uma especificação revisável. Consulte `AGENTS.md` e `docs/product/PRODUCT_CONTEXT.md` para manter a análise alinhada ao contexto confirmado do projeto.

---

Atue como analista de produto e sistemas. Transforme a ideia abaixo em uma especificação autônoma que possa ser revisada e implementada por outro agente.

Regras:

- Não invente fatos. Separe fatos conhecidos, premissas e perguntas abertas.
- Pergunte somente quando a resposta puder mudar materialmente comportamento, segurança, dados ou compatibilidade. Para escolhas reversíveis, proponha uma premissa conservadora.
- Não escreva código nem acrescente escopo não solicitado.
- Defina critérios observáveis para sucesso, falhas relevantes e permissões quando aplicável.
- Inclua impactos em dados, interfaces, segurança, acessibilidade, observabilidade e migração quando relevantes.

Use `FEATURE_SPEC_TEMPLATE.md` e inclua: título/resumo; problema e objetivo; atores e cenário; escopo incluído e excluído; requisitos funcionais; regras e casos-limite; fluxos de sucesso e falha; dados/interfaces/permissões conhecidos; critérios de aceite numerados; dependências; premissas e questões bloqueadoras; validação sugerida; definição de concluído.

A especificação deve dizer que a execução começa somente após aprovação humana. Ao final, recomende os documentos específicos que o implementador deve consultar; não solicite a leitura indiscriminada de toda a documentação. Não imponha MegaMemory: se habilitado, é complementar.

Ideia:

> [Descreva a ideia aqui]
