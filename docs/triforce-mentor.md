# Mentor IA do Triforce

Acesse **Mentor IA** na navegação do Triforce, ou `/alinhamento/mentor`. Escolha uma área e escreva uma pergunta. Não é necessário cadastrar novamente seus dados.

Exemplos para a primeira conversa:

- Quais são minhas três prioridades hoje, considerando meus projetos e metas?
- Como está meu financeiro neste mês? Diferencie realizado e previsto.
- O que falta para minha infraestrutura Fitflow gerar resultado?
- Relacione minhas notas do Segundo Cérebro com os projetos que estou executando.

O servidor consulta registros da conta autenticada em Alinhamento, metas, execução, revisões, bem-estar, financeiro, Business e Segundo Cérebro. Seleciona até 50 registros relevantes, até quatro por fonte e aproximadamente 24 mil caracteres de contexto. Inclui totais financeiros calculados pelos serviços existentes, quando a pergunta envolve finanças. Não soma uma amostra como se representasse toda a conta.

Conexões autorizadas das infraestruturas fornecem estado, contagens e memória aprovada do negócio. Não envia automaticamente conversas ou cadastros individuais de alunos do FitFlow ao Gemini. Revogação da conexão é revalidada no servidor. Arquivos binários, fotos, credenciais e campos privados ficam fora do contexto.

As respostas indicam fontes e cobertura parcial ou indisponível. Confirme conclusões relevantes nos registros originais. O mentor consulta e sugere: não altera tarefas, cadastros ou pagamentos, nem envia mensagens. A IA do WhatsApp tem configuração independente.

## Histórico e consumo

As conversas ficam salvas por conta e podem ser excluídas. O consumo permanece registrado sem o conteúdo excluído. Um identificador por pergunta impede nova chamada automática em caso de repetição. Resultados incertos exigem conferência no histórico.

Padrão inicial: 20 perguntas/dia e 150/mês por conta; 300/mês no projeto. Tentativas com erro também reservam cota. Tokens registrados vêm da resposta do Gemini; uma falha pode não informar tokens mesmo que exista custo no fornecedor. Não há estimativa fictícia de reais nem garantia de que a cota de perguntas corresponda a R$ 50. O orçamento configurado no Google é separado destas cotas.

## Configuração no servidor

```env
GEMINI_API_KEY=<somente no servidor>
TRIFORCE_MENTOR_ENABLED=true
TRIFORCE_MENTOR_DATA_APPROVED=true
TRIFORCE_MENTOR_ALLOWED_OWNERS=<email da conta autorizada>
TRIFORCE_MENTOR_MODEL=gemini-3.5-flash-lite
TRIFORCE_MENTOR_DAILY_LIMIT=20
TRIFORCE_MENTOR_MONTHLY_LIMIT=150
```

As duas flags precisam estar ativas e a conta deve constar na lista explícita de contas autorizadas para enviar contexto real. Lista vazia não libera ninguém. O piloto é restrito à conta proprietária da infraestrutura indicada; não ativa IA para outros clientes. Desative `TRIFORCE_MENTOR_ENABLED` para interromper novas perguntas preservando o histórico. O modelo pode ser trocado sem alterar os adaptadores. Reinicie somente a API após configurar.

Use `node scripts/setup/configure_triforce_mentor.js --enable-for-infrastructure <id>` na VPS para aplicar a migração e habilitar somente o proprietário daquela infraestrutura, com backup da configuração. Para interromper: `node scripts/setup/configure_triforce_mentor.js --disable` e reinicie a API.

Migração idempotente: `servidor/scripts/migrations/triforce_mentor.sql`, aplicada na primeira operação do mentor. Tabelas `tri_mentor_sessions`, `tri_mentor_messages` e `tri_mentor_requests` no banco Alinhamento; sem migração dos bancos dos outros produtos. Prompt versionado `triforce-mentor-v1`. Contratos `ai:triforceMentor*` registrados no roteador e omitidos dos logs de conteúdo.

A publicação do frontend usa o Dashboard nativo, módulo Triforce/Alinhamento. Atualize o aplicativo após publicar. O backend sozinho não adiciona o novo item ao frontend já publicado.
