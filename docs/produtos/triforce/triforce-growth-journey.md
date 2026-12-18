# Triforce Business: jornada de crescimento

O ponto de entrada é **Clientes e jornadas**. Um cliente reúne suas infraestruturas; cada infraestrutura tem diagnóstico, estratégia e oferta modelo vinculadas, versões de proposta, processos de entrega, resultados e financeiro.

## Fluxo de trabalho

1. Cadastre o cliente e crie ou vincule uma infraestrutura.
2. Em **Editar jornada**, registre gargalo, meta, responsável, plano de implantação e vincule mapa estratégico e oferta modelo.
3. Revise os preços e escopo da infraestrutura e crie uma proposta negociada. Cada nova revisão gera uma versão preservada, independente de alterações posteriores no modelo.
4. Registre o aceite recebido com referência de contrato ou outro documento. O sistema registra a evidência; não assina pelo cliente, não emite contrato e não cobra automaticamente.
5. Vincule os sistemas que descrevem os processos a entregar. O desenho do mapa não inicia um agente ou automação.
6. Registre evidência de implantação e modo efetivamente verificado (regras, IA ou híbrido) antes de marcar operação. Esse registro não habilita provedores nem altera configurações do FitFlow.
7. A cada período, registre métrica, unidade, referência inicial, observado, meta e fontes. Resultado ou expansão exigem ao menos uma medição validada pelo responsável.
8. Registre recebimentos e custos previstos ou realizados e acompanhe o saldo do período. Expansão se apoia no resultado documentado, sem promessas automáticas de crescimento.

## Resultado e fee

Variação = observado − referência inicial. Melhora considera se o objetivo é aumentar ou reduzir a métrica. Referência zero não gera um percentual de crescimento artificial.

O fee não é inferido dessa variação. É necessário selecionar uma proposta aceita, usar a métrica contratada, validar o resultado, registrar responsável e justificar atribuição/exclusões. O valor elegível é monetário e informado explicitamente. A prévia é percentual contratado × resultado elegível / 100. Existe uma apuração elegível por proposta e mês; ela não cria um recebimento.

## Financeiro

- Entradas: setup, recorrência, fee e outras entradas.
- Custos: implantação, trabalho humano, APIs, rateio de despesas compartilhadas, ferramentas e outros.
- Situação: previsto, realizado ou cancelado. Cancelamento preserva o histórico.
- Referência única por infraestrutura evita duplicar o mesmo documento/transação.
- Saldo de caixa registrado = recebimentos realizados − custos realizados no período. Depende da completude dos lançamentos; não é lucro contábil.
- Preços propostos, receita mensal manual anterior e custos estimados das conexões ficam separados do caixa. Custos de conexões pagos devem ser lançados uma vez; despesas compartilhadas entram pelo valor rateado do cliente.

## Compatibilidade e proteção

Os clientes identificados pelo texto antigo são centralizados por conta e nome normalizado, sem fundir contas distintas. Infraestruturas anteriores começam em diagnóstico, preservando nomes, custos e configurações. Novos vínculos são feitos na jornada; nomes do cadastro central são a referência.

Propostas não podem trocar de cliente após sua criação. Clonar uma infraestrutura não copia propostas, medições, lançamentos, evidências de validação ou vínculos de cliente/sistemas. Infraestruturas com histórico comercial, financeiro ou de resultado devem ser arquivadas, não excluídas.

Alterações em clientes, jornadas, propostas, medições e lançamentos são auditadas, incluindo valores anteriores e posteriores no banco. A interface mostra os últimos 50 eventos da conta. Todas as relações e operações são isoladas por `owner_email`; validações do servidor são aplicadas mesmo quando a interface é contornada.

Migração: `business_growth.sql`, após `triforce_business.sql`, aplicada pelo mesmo contrato autenticado de Business. O catálogo e o atendimento WhatsApp continuam independentes; IA real permanece conforme sua configuração operacional, sem ativação por esta área.
