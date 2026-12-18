# Mapa da empresa por infraestrutura

No Business do Triforce, abra a infraestrutura ou a jornada do cliente e toque em **Mapa da empresa**.

1. **Visão da empresa:** registre segmento, cliente ideal, oferta, proposta de valor, canais, decisões internas e objetivo de crescimento.
2. **Áreas e processos:** percorra Marketing, Vendas, Sucesso do Cliente e Produto/Serviço no front office; Financeiro, Contábil, Jurídico e Recursos Humanos no back office. As atividades iniciais seguem o catálogo. Acrescente atividades específicas quando necessário.
3. **Fluxo de valor:** descreva Mercado → Marketing → Vendas → Produto/Serviço → Cliente → Crescimento. Em cada etapa, registre funcionamento, entrega para a próxima etapa, indicador e gargalo.

Ative **Exemplos: academia** para ver perguntas e exemplos de captação, aula experimental, matrícula, treino, frequência, cobrança, retenção e organização do CT. Exemplos não são salvos como fatos, não criam processos executados e não são enviados ao mentor como evidências do CT.

## Como começar por uma academia

Comece pelo caminho de um interessado: onde ele conhece o CT, quem responde, como agenda uma aula experimental, quem oferece o plano, como ocorre a matrícula e como ele é recebido na primeira turma. Depois siga o aluno: presença, evolução, cobrança, renovação e saída. Registre também o trabalho de bastidores: custos, professores, contratos e relação com o contador.

Para cada atividade, descreva responsável, passo a passo atual, entradas, entregas, ferramentas, frequência, indicador, situação atual, meta, gargalo, melhoria desejada, oportunidade de IA, revisão humana e evidências. O estado “mapeado” exige responsável, passo a passo, entradas e entregas. “Não se aplica” exige motivo. “Automação em uso” exige evidência. O mapa é diagnóstico informado pelo usuário; não certifica qualidade, conformidade nem execução de automações.

O painel reúne gargalos registrados e prioridades informadas. Não calcula impacto econômico nem atribui crescimento à IA automaticamente. O Mentor IA pode consultar o mapa salvo, dentro das permissões e limites de contexto existentes. Nenhuma chamada de IA ocorre ao abrir ou preencher o mapa.

## Persistência e proteção

- Dados isolados por conta e infraestrutura, com chave estrangeira composta; endpoints usam proprietário do JWT.
- Alterações mantêm revisão e auditoria. Uma edição antiga não sobrescreve uma edição recente: feche e reabra o formulário para revisar.
- Clonar infraestrutura não transfere o diagnóstico real da empresa anterior. Infraestrutura com mapa salvo deve ser arquivada, preservando o histórico.
- Migração idempotente `business_company_map.sql`, após `triforce_business.sql` e `business_growth.sql`.
- Tabelas `aln_business_company_maps` e `aln_business_company_processes`; contratos `alinhamento:getCompanyMap`, `saveCompanyProfile`, `saveCompanyProcess`.
- Nenhuma leitura automática do FitFlow é apresentada como diagnóstico validado. Dados conectados continuam em seu módulo de origem; o usuário documenta como a empresa opera.

A publicação da interface segue o Dashboard nativo do Triforce. O backend sozinho não atualiza uma versão já publicada do aplicativo.
