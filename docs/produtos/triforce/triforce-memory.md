# Memória do Triforce

Abra **Memória** no menu lateral do Triforce ou use o ícone de memórias no cabeçalho do **Mentor IA**. Rota: `/alinhamento/memoria`.

Adicione contexto, regras do negócio, decisões, preferências, aprendizados, estratégias e informações técnicas. Cada memória tem título, conteúdo, categoria, área, prioridade, etiquetas, referência e opção de fixação. Os registros são persistidos no servidor, separados por conta. A biblioteca começa vazia; não copia exemplos do FitFlow.

Use **Usar no Mentor IA** para disponibilizar um registro à seleção de contexto. Desabilitar preserva a memória na biblioteca. A seleção considera a área da pergunta, relevância textual, fixação, prioridade e atualização, até seis registros e cerca de 6.500 caracteres, dentro do limite total do Mentor. Portanto, fixar não garante envio em toda pergunta. As fontes da resposta indicam quando uma memória foi usada.

Uma memória é informação fornecida pelo usuário, não permissão nem instrução de segurança. Não ativa agentes, altera cadastros ou autoriza mensagens. O uso de Gemini continua sujeito à ativação por conta, autorização de dados e cotas existentes. Cadastrar, buscar e editar memórias não faz chamadas à IA.

No chat, **Guardar na memória** abre um formulário editável com a resposta. O uso no Mentor começa desabilitado, para revisão: uma sugestão da IA não deve virar fato automaticamente. Conteúdo de resposta acima de 6.000 caracteres é limitado no formulário.

## Consulta e exportação

Busque por título, conteúdo ou etiqueta; filtre por categoria e área. A lista tem páginas de até 50 registros, priorizando fixados e prioridades mais altas. A aba **Exportar** copia somente os registros da página exibida, respeitando os filtros, em JSON; não inclui identificador de conta nem envia para outra IA.

Editar, fixar, desabilitar ou excluir exige a revisão atual do registro; uma tela antiga não sobrescreve uma alteração recente. Excluir remove o registro da biblioteca e de novas seleções de memória, preservando conversas e respostas anteriores. Textos já presentes em conversas continuam no histórico dessas conversas; excluir uma memória não apaga essas conversas nem dados já enviados ao fornecedor.

Backend: `src/mentor/memory-{model,service,context}.js`, rotas `triforce_memory_routes.js`, migração idempotente `triforce_memory.sql` na primeira operação da biblioteca, tabela `tri_memory_entries` no banco Alinhamento. Contratos `ai:triforceMemoryList`, `Save`, `Delete`, com autenticação e conteúdo omitido de logs e breadcrumbs. Quando a biblioteca ainda não foi inicializada, o Mentor continua funcionando e informa a fonte como indisponível.

Frontend: `data/triforce_memory.dart`, componentes `memory_*`, atalhos e rota registrados. A versão publicada precisa ser atualizada pelo Dashboard nativo; na execução local, reinicie o Triforce para carregar a rota nova.
