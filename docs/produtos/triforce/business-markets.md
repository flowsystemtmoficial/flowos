# Mercados no Business

Abra **Business → Mercados → Novo mercado**. Registre nome, descrição, nichos, público-alvo, região, dores, canais, concorrentes, tendências, fontes e observações. O cadastro contém a análise informada pelo usuário; não faz pesquisa externa nem inventa dados de mercado.

Para associar, abra **Mercados vinculados** no card de uma infraestrutura ou **Mercados da infraestrutura** na jornada do cliente. Marque os mercados desejados. Também é possível escolher uma infraestrutura pelo card de mercado e gerenciar seus vínculos.

Um mercado pode atender várias infraestruturas, e uma infraestrutura pode ter vários mercados. Desmarcar remove apenas o vínculo. Arquivar o mercado preserva os vínculos existentes e impede novos até a reativação. Excluir exige desvincular antes. Edições antigas não sobrescrevem revisões recentes; nomes repetidos são recusados por conta.

Os antigos campos livres `market` e `niche` das infraestruturas ficam preservados. Eles não são convertidos nem substituídos automaticamente. Clonar uma infraestrutura não copia os vínculos de mercado: selecione os adequados à nova empresa.

O Mentor IA pode consultar os cadastros e vínculos da própria conta, dentro da seleção e limites de contexto existentes. Criar ou vincular mercados não chama Gemini, não altera preços, pagamentos, agentes ou canais.

Migração idempotente `business_markets.sql` após as migrações do Business. Tabelas `aln_business_markets` e `aln_business_market_links`, chaves estrangeiras compostas por conta e auditoria. Contratos autenticados `alinhamento:listBusinessMarkets`, `saveBusinessMarket`, `linkBusinessMarket`, `removeBusinessMarket`. Conteúdo omitido de logs e breadcrumbs.

Reinicie a execução local ou publique o frontend pelo Dashboard para carregar a aba nova.
# Análise guiada com Mentor IA

Em Business → Mercados, “Explorar mercado com Mentor” inicia uma análise nova. O botão “Analisar com Mentor” no cartão usa um mercado existente. O briefing pede segmento, região e perfil da empresa compradora; apenas o segmento é obrigatório. A pergunta fica no campo de texto para revisão e só consome Gemini ao ser enviada.

O especialista Mercado também fica disponível no seletor do Mentor. Ele conduz a análise por etapas, distingue o comprador da infraestrutura do cliente final da empresa e conecta dores a oportunidades, indicadores e às cinco camadas. Pode preparar uma ficha nos campos do cadastro e um roteiro de entrevistas. Respostas podem ser copiadas ou guardadas na Memória mediante revisão; o cadastro de Mercado continua sendo editado e salvo pelo usuário.

O cadastro escolhido é consultado pelo servidor com o proprietário autenticado e incluído prioritariamente no contexto, dentro do limite de tamanho. O identificador acompanha as mensagens dessa conversa e é recuperado ao reabri-la; ao selecionar outra conversa ou iniciar uma nova, o vínculo anterior é limpo. Nenhuma nova permissão, ativação de conta ou cota é criada.

O Mentor também pode pesquisar na internet: revise o tema público no chat e mantenha a opção de pesquisa ligada. Fontes e sugestões do Google aparecem na resposta, separadas dos registros internos e das hipóteses. O contexto de um CT não é tratado como representativo do mercado inteiro. Veja [Pesquisa pública do Mentor](triforce-mentor-research.md) para funcionamento e limites.
