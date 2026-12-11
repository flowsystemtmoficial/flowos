# Matriz de oportunidade em IA

Em **Business → infraestrutura → Mapa da empresa → Matriz de IA**, transforme as oportunidades do diagnóstico em avaliações e planos de ação. A matriz segue o documento “Matriz de Oportunidade em IA” fornecido pelo usuário.

## Fluxo de uso

1. Em uma atividade do mapa, preencha **Onde a IA ou automação poderia ajudar?** e salve.
2. Na matriz, use **Trazer oportunidades do mapa**. Cada processo com esse campo preenchido gera uma oportunidade, exceto os marcados como não aplicáveis. Importar novamente não duplica nem sobrescreve avaliações.
3. Abra cada oportunidade e atribua notas de 1 a 5 a impacto financeiro, proximidade da receita, frequência, alavancagem com IA e facilidade de mensuração. As notas começam vazias e são preenchidas pelo usuário.
4. Registre justificativa, fontes e hipótese financeira. Escolha a etapa e defina plano de ação, responsável, indicador, referência inicial, meta, prazo e esforço estimado.

Use **Nova oportunidade** para ideias independentes ou várias ideias diferentes no mesmo processo. O texto de um processo não é dividido automaticamente em várias ideias.

## Quadrantes e prioridade

O documento define os eixos e notas de 1 a 5, mas não especifica um corte numérico. A regra inicial adotada e exibida é **4–5 = alto; 1–3 = baixo**:

| Quadrante | Impacto financeiro | Proximidade da receita | Direção |
| --- | --- | --- | --- |
| Q1 | Alto | Alta | Atacar primeiro |
| Q2 | Alto | Baixa | Otimizar |
| Q3 | Baixo | Baixa | Ignorar por agora |
| Q4 | Baixo | Alta | Experimentar |

No PC, impacto aumenta de baixo para cima e proximidade aumenta da esquerda para a direita. No celular, os quadrantes aparecem em sequência Q1, Q4, Q2, Q3. Ideias sem as duas notas dos eixos ficam em **A posicionar**.

A soma simples das cinco notas (5 a 25) ordena as oportunidades dentro de cada quadrante, sem pesos inventados. Enquanto faltarem notas, a soma fica indisponível e a avaliação é indicada como incompleta. Essa pontuação não é ROI, previsão financeira nem comprovação de resultado. Q1 não implica menor custo ou implantação mais rápida: registre esforço e dependências antes de decidir.

## Origem, plano e proteção

O vínculo com o processo e uma fotografia da oportunidade na importação ficam registrados. Se o processo for alterado, a matriz sinaliza revisão, preservando as notas e a proposta anterior. Não muda o quadrante silenciosamente. Uma atividade depois marcada como não aplicável também exige revisão da oportunidade existente.

Para marcar como avaliada, preencha as cinco notas e a justificativa. Planejamento, teste e execução exigem plano, responsável e indicador. Conclusão exige evidência. Adiar preserva a ideia e o histórico. Nenhuma etapa ativa agentes, envia mensagens, altera faturamento ou cria cobrança de fee.

As oportunidades ficam isoladas por conta e infraestrutura, com revisão de edição e auditoria. A importação é transacional e idempotente. O Mentor IA pode consultar os registros salvos dentro do contexto e permissões existentes. Preencher e classificar a matriz não chama Gemini.

Arquivos: migração `business_opportunities.sql`, após mapa e growth; tabela `aln_business_opportunities`; serviços `opportunity-model.js` e `opportunity-service.js`; contratos `alinhamento:getOpportunityMatrix`, `importCompanyOpportunities`, `saveOpportunity`. Conteúdo omitido de logs e breadcrumbs.

O frontend precisa reiniciar na execução local ou ser publicado pelo Dashboard nativo para mostrar a nova aba.
