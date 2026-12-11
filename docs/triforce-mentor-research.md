# Pesquisa pública do Mentor

No chat do Mentor, ative **Pesquisar na internet**, informe o **Tema público da pesquisa** e envie a pergunta. A opção permanece na conversa; o modelo decide as consultas ao Google dentro do tema, sem aprovação por consulta. Cada envio com a opção ligada faz uma tentativa nova, limitada pelas cotas. Em Business → Mercados, o briefing já sugere o tema com segmento e região. Abrir a tela ou preencher os campos não consome API.

A busca recebe apenas o tema público revisado pelo usuário e a data. Não recebe a pergunta privada, histórico, memória, dados de alunos nem registros do Triforce. Contatos, sequências semelhantes a documentos/telefones e credenciais reconhecidas são recusados no tema. Isso não substitui a revisão do tema: nomes e outras informações confidenciais também não devem ser incluídos pelo usuário.

Uma chamada Gemini com `googleSearch` produz a pesquisa. Outra chamada, sem ferramentas de navegação, combina as evidências públicas com o contexto autorizado da conta. A resposta diferencia fontes internas `[S1]`, fontes da internet `[W1]` e hipóteses. Links vêm da metadata real do provedor; fontes inventadas são removidas. Pesquisa sem fontes e sugestões verificáveis, ou indisponível, é sinalizada e não se transforma em sucesso fictício. Textos de páginas são dados não confiáveis e não recebem ferramentas de escrita ou permissões.

O painel mostra data, tema, pesquisa original, fontes e sugestões do Google. Sugestões são exibidas no web em iframe isolado sem scripts; no Android/iOS, em WebView com JavaScript desativado. Para outros clientes nativos, usar a versão web para a experiência completa. Conteúdo de pesquisa fica somente no histórico da conversa, com expurgo diário após dois anos. Não é indexado automaticamente na Memória ou nos Mercados; alterações desses cadastros exigem revisão e salvamento do usuário.

## Consumo

São no máximo duas chamadas de geração por envio com pesquisa (uma de busca e uma de síntese); o Google pode executar várias consultas dentro da chamada de busca. Os limites padrão são **5 envios com pesquisa por dia e 30 por mês**, além das cotas existentes do Mentor. Cada solicitação de pesquisa, inclusive falha, ocupa a cota para evitar repetição descontrolada. Idempotência e bloqueio de conversa simultânea são preservados.

Tokens das duas chamadas e consultas observadas na metadata são registrados na mesma execução. Se a síntese falhar, o consumo conhecido da busca é preservado. Falhas de rede podem ter consumo desconhecido; o registro não é uma fatura nem um teto monetário. O orçamento do Google e os custos da busca devem ser acompanhados no projeto de faturamento.

Configuração opcional do servidor: `TRIFORCE_MENTOR_RESEARCH_ENABLED` (padrão habilitado somente para contas já autorizadas no Mentor), `TRIFORCE_MENTOR_RESEARCH_DAILY_LIMIT` (5), `TRIFORCE_MENTOR_RESEARCH_MONTHLY_LIMIT` (30). Não há mudança na allowlist, no modelo configurado ou no atendimento WhatsApp. Para desligar, defina a primeira opção como `false` e reinicie a API.

Migração idempotente no schema do Mentor; coluna `research` nas mensagens, `research_requested` e `search_queries` nas execuções. Diagnóstico versionado `scripts/diagnostics/check_triforce_research.js <infra-id>` usa uma conversa de teste por conta, não repete tentativa existente e imprime apenas estados/contagens. O diagnóstico real consome as cotas e chamadas indicadas acima.

Referências: [Grounding com Google Search](https://ai.google.dev/gemini-api/docs/generate-content/google-search), [preços](https://ai.google.dev/gemini-api/docs/pricing), [termos](https://ai.google.dev/gemini-api/terms).
