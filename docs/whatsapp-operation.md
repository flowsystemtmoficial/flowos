# Atendimento WhatsApp: dados e controles do piloto

Horários são consultados nas turmas ativas (`categories`) do CT. Planos e preços
vêm de `fit_plans`, somente ativos, com valores em centavos. Informações não
cadastradas são indicadas como pendentes, sem inventar preços ou horários.
Textos manuais antigos de horários e planos não substituem os cadastros.

Ao pedir APP/APK, a recepção envia o link HTTPS do APK publicado no manifest do
backend, vinculado pelo slug exato da organização. Confere arquivo existente e
domínio autorizado. Não envia APK de outro CT ou URL fornecida na mensagem.
O download é para Android; APK não instala em iPhone. O arquivo não é anexado à
mensagem: o link evita carregar um APK de aproximadamente 90 MB no worker.

## Controles implementados

- Respostas e envios manuais pelo painel exigem uma mensagem recebida do contato
  nas últimas 24 horas. Histórico importado não abre essa janela.
- Fora dessa janela, um envio pendente é cancelado e a conversa vai para a equipe.
  Lembretes financeiros e avisos de comprovantes aos administradores podem iniciar uma conversa.
- Limites internos: 100 envios por CT/dia local, 12 por contato/hora e intervalo
  mínimo de 10 segundos entre envios do sistema pelo CT. A fila aguarda capacidade.
  Esses números não são limites oficiais nem uma garantia contra bloqueios.
- Três envios incertos em 15 minutos suspendem os envios do canal. Conferir os
  resultados e a causa antes de reativar. Envios incertos não são repetidos.
- Lembretes usam os telefones dos alunos cadastrados no CT, sem autorização individual; pagamento conferido antes do envio,
  parada respeitada inclusive em resposta manual, deduplicação e atendimento humano.
- Não há disparo de campanhas, compra de listas, rotação de números, simulação de
  comportamento humano ou mecanismos para escapar da fiscalização.

## Regras oficiais e limites

Pesquisa em 2026-10-10:

- [Política WhatsApp Business](https://business.whatsapp.com/policy?lang=pt_BR):
  autorização de contato, parada, perfil correto e encaminhamento humano. Na
  plataforma oficial, mensagens fora de 24 horas precisam de templates aprovados.
- [Diretrizes de mensagens](https://www.whatsapp.com/legal/messaging-guidelines):
  restrições a spam, clientes não oficiais e automação abusiva.
- [Uso responsável](https://faq.whatsapp.com/361005896189245/): restrições a envio
  automático ou em massa não autorizado.

Baileys é uma conexão não oficial. Os controles acima não tornam essa conexão
oficial e não garantem ausência de banimento. Para operar plenamente pelas regras
da plataforma, migrar o provedor para WhatsApp Business Platform/Cloud API e
usar templates aprovados para comunicações proativas. Não migrar ou desconectar
o número automaticamente; requer configuração da conta empresarial.
## Conversa guiada e caixa de atendimento

A saudação apresenta quatro opções: horários, planos, aplicativo e equipe. Respostas numéricas são interpretadas sem IA; horários e preços são consultados somente quando solicitados. Perguntas por Jiu-Jitsu, Muay Thai e Boxe filtram as turmas. Horários incompletos exigem confirmação humana. Cada solicitação mantém uma única resposta, preservando deduplicação e limites de envio.

A recepção abre na caixa de conversas, com busca por telefone, filtro de atendimentos humanos e prévia da última mensagem. Em telas largas, a conversa abre ao lado da lista; no celular, abre uma tela própria. Configurações, resumo e laboratório continuam disponíveis pelo botão de configurações. Balões exibem horário e estados de entrega, e a rolagem acompanha mensagens novas quando o administrador já está no fim da conversa.
### Consulta de mensalidades pelo atendimento

A opção 5 e perguntas financeiras encaminham ao portal autenticado do CT (`/aluno/perfil/planos`). Após entrar, o aluno consulta Faturas e Pagamentos; se o login abrir o painel, a orientação é Perfil → Meus Planos. O atendimento não usa o telefone como prova de identidade e não divulga valores ou o saldo individual em respostas de consulta. Comprovantes, contestação, desconto e confirmação de pagamento continuam com a equipe. A consulta usa regras e não consome Gemini.
### Confirmação de transferência e retorno ao menu

O pedido de atendimento humano recebe uma confirmação na fila, deduplicada e sujeita aos limites de envio. O contato pode enviar MENU para retomar as opções enquanto a pendência é apenas Solicitação de atendimento. Assumir no painel, responder pelo WhatsApp, áudios para conferência, parada ou envio incerto mantêm a pausa; MENU não remove esses bloqueios. Confirmações ainda na fila são canceladas ao retomar o menu ou quando a equipe assume antes do envio.
## Lia: interesse em aulas e organização dos retornos

Lia é o nome da assistente virtual do FitFlow. A apresentação identifica a automação; nenhuma resposta afirma ser uma pessoa ou confirma reserva, pagamento ou disponibilidade sem serviço autorizado.

- MENU oferece a opção 6, Quero começar a treinar. O fluxo pergunta modalidade, adulto ou criança/juvenil e período, uma pergunta por vez. O catálogo é consultado no CT e filtrado; o SIM registra interesse para a equipe, sem agendar automaticamente ou prometer gratuidade da aula.
- Planos e horários incluem confirmação de resolução. O aplicativo pergunta se o contato conseguiu abrir. Respostas negativas viram pendências; confirmação positiva e agradecimentos encerram a conversa.
- Cada conversa guarda estado do fluxo, resumo, situação, responsável e prazo de retorno. Novos pedidos à equipe recebem prazo interno inicial de quatro horas. O painel permite atribuir a si mesmo, ajustar o prazo em até sete dias, marcar como resolvido e filtrar interessados ou retornos atrasados.
- Prazo é controle interno: não representa horário comercial, SLA prometido ao aluno ou disparo de mensagem. Novos contatos automáticos de acompanhamento não são enviados; acompanhamento ocorre durante a conversa iniciada pelo contato.
- O resumo diário inclui interessados e retornos atrasados. Pagamentos continuam vindo do financeiro e não são atribuídos automaticamente à assistente.
- Respostas são limitadas a seis por minuto por conversa na geração, com os limites de envio e deduplicação anteriores mantidos. O envio permanece serializado e espaçado; não se trata de cota oficial do WhatsApp.

### IA real preparada, desativada no piloto gratuito

A interpretação de dúvidas abertas está atrás de dois controles: AI_REAL_DATA_APPROVED=true no servidor (somente após configurar modalidade adequada) e aiEnabled=true por CT. O piloto gratuito mantém ambos desativados. A API administrativa rejeita ativação sem aprovação no servidor.

A interpretação retorna apenas intenções permitidas; respostas e ações seguem os serviços autorizados do app. Não há SQL, ferramentas financeiras, transcrição real nem envio de histórico ao modelo. Reservas de consumo são persistidas, com limite padrão de 100 chamadas/dia por CT e teto interno compartilhado de 300/dia, contabilizado no dia do Pacífico. Falha, saída inválida ou cota esgotada encaminha ao humano. As cotas de laboratório e atendimento são separadas.

Publicar o servidor inclui a migração idempotente communications.sql e reinício do worker e API. Publicar o FitFlow web/APK atualiza a interface de retornos. Dados existentes permanecem no banco de comunicação.

## Consultas do administrador pelo WhatsApp

O reconhecimento usa users.phone e o papel administrativo vigente do CT. O acesso é automático, sem código e sem expiração, enquanto o telefone e o papel estiverem cadastrados. Números compartilhados entre usuários, números sem cadastro, grupos e outros CTs não recebem acesso. Números brasileiros com DDD recebem prefixo 55; não se usa o cadastro de um aluno como alternativa.

ADMIN ou MENU abre o menu: resumo (1), alunos com mensalidades vencidas (2), maiores atrasos (3). A consulta considera mensalidades pending/late com valor positivo e vencimento anterior ao dia atual no fuso do CT. Não inclui vencimentos de hoje nem pagamentos confirmados. As listas mostram até dez alunos com total aberto, quantidade de cobranças e vencimento mais antigo; a lista completa fica no financeiro do FitFlow.

MENU ALUNO muda para as opções públicas; ADMIN retorna às administrativas. SAIR ADMIN permanece como alias de MENU ALUNO, sem revogar a autorização por cadastro. Permissão é conferida a cada mensagem e novamente antes de enviar a resposta: mudar o telefone ou remover o papel administrativo bloqueia consultas e respostas pendentes. O reconhecimento segue a autorização expressa do administrador do produto para confiar no número do remetente.

O acesso é somente de leitura, não consome Gemini e respeita parada, intervenção humana, deduplicação e limites de frequência. Cada consulta gera auditoria. A tabela legada comm_admin_access permanece no banco por compatibilidade, mas não é consultada. communications:createAdminWhatsappCode autentica a chamada antiga e responde erro 409 explicando que o acesso agora é automático; não gera códigos.

Publicar esta alteração exige reiniciar API e worker e publicar a interface FitFlow atualizada. A liberação automática funciona no servidor mesmo com uma versão anterior da interface.

## Trocar o número conectado

Com a sessão aberta, Conectar apenas retorna que o número atual já está conectado. A interface oferece Trocar WhatsApp, que chama communications:connect com replaceConnection=true. A sessão anterior é encerrada por logout, mantendo a instância e o histórico de comunicação; mensagens antigas ainda na fila são canceladas e entradas anteriores pendentes são marcadas como processadas para evitar respostas pelo número novo. O atendimento conserva a configuração de ativação após solicitar o novo QR; sem conexão aberta não há envio.

A consulta do QR atualiza o estado real no banco, e a tela mostra a resposta do servidor imediatamente, mesmo se a configuração em memória ainda estiver como conectada. Falhas no logout não são interpretadas como sucesso: HTTP 500 só é aceito quando a consulta seguinte confirma close/closed/disconnected.

## Cobrança e comprovante pelo WhatsApp

Por escolha do administrador do produto, a consulta pede o nome completo e exige um único cadastro ativo com esse nome no CT, aceitando diferenças de acentos, caixa e espaços. O telefone da mensagem serve para transporte, sem selecionar o aluno. Nomes duplicados ou ausentes recebem orientação para usar o aplicativo ou corrigir o nome, sem selecionar por aproximação. Mensalidades pendentes recebem um primeiro lembrete às 9h; atrasadas recebem lembretes por etapa de três dias. Cobranças pagas, pedidos de parada, conversas assumidas manualmente pelo administrador e limites de frequência continuam bloqueando o envio.

Ao responder 5 ou pedir mensalidade, o aluno escolhe a cobrança quando houver várias. O Pix é gerado no Mercado Pago do CT com o valor do financeiro; o atendente envia imagem do QR e código copia e cola. Comprovantes JPG, PNG ou PDF de até 5 MB ficam privados no CT e são enviados aos administradores cadastrados, com nome do aluno, valor e vencimento. A notificação diz que o comprovante foi recebido, aguardando conferência; não confirma nem quita a mensalidade. A IA real continua desativada.

## Atualização: autonomia e identificação por nome

Os encaminhamentos automáticos à equipe descritos no histórico deste documento foram substituídos por atendimento autônomo por regras. IA real está desativada. Desconhecimento pede reformulação; áudio pede texto; o interesse em aula pode ser registrado e continua com planos e aplicativo, sem reserva fictícia. Comprovante é encaminhado ao admin e a conversa não é pausada. Nenhum comprovante quita mensalidade automaticamente. Assumir manualmente, PARAR e envio incerto continuam protegendo o atendimento.

A leitura automática de mensagens foi ativada na Evolution. O painel pode mostrar e buscar o nome informado depois da consulta. Nome completo localiza cadastro, mas não constitui autenticação. Não há consulta financeira por número nesta versão.

## Temporização de leitura e resposta

A leitura imediata da Evolution fica desativada (readMessages=false). O worker considera entradas após pelo menos cinco segundos do recebimento persistido, marca a mensagem como lida pelo endpoint markMessageAsRead e processa a resposta. Texto e mídia usam delay=5000; na integração Baileys instalada, esse atraso envia presença composing por cinco segundos antes do envio. O intervalo da fila é de um segundo; tempo total pode aumentar por consulta ao financeiro, rede e limites de envio. Não há consumo de IA.


### Botões no atendimento

As escolhas de menu, modalidade, dia, público, período, confirmação, mensalidade e administração usam respostas interativas. Mais de três escolhas são paginadas em duas opções e um botão Mais opções. Cada clique é vinculado à mensagem e à conversa de origem; referências antigas ou de outro CT voltam ao menu. O Pix copia e cola inclui Copiar Pix. Nome completo, dúvidas abertas e comprovantes continuam com texto ou anexos. EVOLUTION_INTERACTIVE_MENU_ENABLED=false restaura respostas em texto. A imagem Evolution inclui a correção de relay native_flow documentada pelos mantenedores.


### Lembrete de mensalidade e encerramento dos treinos

O lembrete identifica Lia e o CT, consulta o valor atual e oferece Mensalidade e Não vou treinar mais. A frase sobre PARAR foi removida do lembrete, mas pedidos espontâneos continuam respeitados. A segunda opção pausa lembretes do contato e cancela os ainda na fila; não altera o plano nem o financeiro. A Lia solicita nome completo quando necessário e registra uma notificação no painel do administrador após encontrar um cadastro único. O atendimento por texto continua disponível.


### Pagamento por Pix copia e cola

O atendente envia instruções em texto e o código Pix com Copiar Pix. A imagem do QR Code não é mais armazenada nem enviada pelo atendente. A confirmação continua pelo Mercado Pago, com nova consulta do status antes de cada envio financeiro.
# Incidente de cobranças em 12/10/2026

Nas etapas de motivo e feedback, `Pular` é um botão de resposta e registra a escolha como não informado. Ao finalizar, o administrador recebe uma notificação no painel e uma mensagem WhatsApp com nome, telefone, data, motivo, feedback, status Saiu, pendências atuais e cancelamentos cadastrados. Ajustes administrativos informados no roteiro também entram no resumo. O envio `admin_notice` exige administrador exclusivo do próprio CT, revalidado no envio, e usa deduplicação por evento e destinatário, com os limites usuais de frequência. Pedido PARAR do aluno continua bloqueando qualquer mensagem a ele, inclusive despedida; não apaga a informação de saída nem impede resumo ao administrador autorizado.

O download do aplicativo oferece o botão `Preciso de acesso`. O aluno informa nome completo; se houver conta exclusiva no CT, o atendimento informa apenas o usuário e orienta `Esqueci minha senha`. Não consulta hash nem envia/redefine senha por nome ou telefone. Cadastro sem conta exclusiva gera pendência administrativa, sem criar cadastro duplicado.

A recepção digital possui etiqueta persistente `Saiu` (`comm_conversations.departed`) e filtro próprio. Pedidos de saída aplicam a etiqueta; uma nova conversa não a apaga. O administrador pode alterar a etiqueta nos detalhes do atendimento. Ela organiza conversas e não altera o status financeiro ou a matrícula do aluno.

A sincronização com WhatsApp Business procura uma etiqueta nativa com nome exato `Saiu`, criada em Ferramentas comerciais → Etiquetas (listas de conversas não são etiquetas). O worker usa `GET /label/findLabels` e `POST /label/handleLabel` para adicionar/remover apenas essa etiqueta, sem alterar as demais. A fila `comm_label_jobs` é persistente, isolada por CT e serializada por conversa. Etiqueta ausente/duplicada aguarda correção; falhas têm até cinco tentativas com espera progressiva, sem suspender mensagens. O retorno HTTP da Evolution registra `submitted`, não confirmação de exibição no celular; há limitações conhecidas de sincronização PN/LID no provedor. A confirmação visual no WhatsApp Business é necessária no piloto.

Pedidos de encerramento dos treinos agora consultam as mensalidades do aluno após a identificação pelo nome completo, informam quantidade e referência das pendências e preservam as faturas até decisão administrativa. A conversa coleta motivo da saída e feedback sobre o CT em duas etapas, registra para o administrador e termina com agradecimento e status resolvido. Responder é opcional (`pular`); `MENU` abandona o roteiro. Nenhuma resposta do aluno autoriza exclusão ou cancelamento financeiro.

O administrador reconhecido pelo telefone cadastrado pode consultar mensalidades individuais enviando diretamente nome ou telefone com DDD, ou `consultar Nome do aluno`. A consulta considera somente alunos e pagamentos do CT, diferencia pendências de atrasos e mostra referência, vencimento e total em aberto. Nomes parciais e telefones com/sem o nono dígito são aceitos somente quando identificam um cadastro único. Homônimos e telefones compartilhados exigem refinar a busca. A permissão é verificada no recebimento e novamente antes do envio; `MENU ALUNO` mantém o modo público até `ADMIN`.

Três destinatários inexistentes no WhatsApp foram classificados como envios incertos, suspendendo o canal. A validação de destinatário agora ocorre antes de cada cobrança; rejeições HTTP 400/404/422 ficam como falha sem suspender todos os contatos. Timeout após tentativa de envio continua incerto e nunca provoca reenvio automático. A fila permanece pendente enquanto o canal está desativado.

O script `servidor/scripts/admin/recover-john-billing-20261012.mjs` recuperou 36 cobranças canceladas pela suspensão, preservando pagamentos, recusas de contato e deduplicação. Ele exige estado e mensagens específicos do incidente, consulta novamente os três destinatários e salva backup privado antes da alteração. Não é um procedimento genérico para reenviar mensagens.

Quando o aluno informa que pagou (inclusive “Mas paguei dia 05/10”), o atendimento pede nome completo caso ainda não esteja identificado e abre uma conferência persistente em `comm_payment_reviews`. O texto e a data alegados são informação do aluno, sem baixa financeira. O aluno recebe o aviso de conferência com o mestre; cobranças das faturas vinculadas aguardam até a resolução, inclusive se o telefone tiver variações do nono dígito. Uma conferência pendente por conversa/aluno é reutilizada, sem repetir a notificação.

O administrador recebe a alegação no painel e no WhatsApp com os botões `Confirmar` e `Não pagou`. Confirmar registra o valor integral da fatura vinculada como recebido por confirmação manual (método other e data do registro), recalcula a situação do aluno e preserva a geração da próxima mensalidade conforme o financeiro existente. A data alegada pelo aluno permanece apenas como informação para conferência. Quando há várias faturas, o administrador escolhe uma antes da baixa; somente essa fatura é alterada. Não pagou encerra a conferência sem baixa, libera os lembretes e pede comprovante ao aluno. Pagamentos já aprovados não são desfeitos. Decisões são serializadas por conferência, ficam auditadas e cliques repetidos não repetem baixas nem mensagens ao aluno. O botão antigo Conferir no sistema permanece apenas como consulta de compatibilidade. Botões dessas notificações continuam válidos após outras mensagens, com vínculo ao destinatário, CT e administrador revalidado. O retorno de conferência pode ocorrer após 24 horas da mensagem original, condicionado ao pagamento confirmado, à identidade preservada, à ausência de PARAR/intervenção humana e aos limites gerais de envio. A IA real continua desativada.

Promessas como "vou pagar hoje" são identificadas por regras. O aluno informa nome completo se ainda não estiver identificado. O módulo persiste o acompanhamento em comm_payment_promises para o dia seguinte às 9h no horário do CT; pedidos no mesmo dia/aluno se agrupam e a cobrança regular das faturas acompanhadas aguarda o retorno. O envio usa os botões nativos Já paguei e Ainda não paguei, exige identidade e CT vinculados, respeita pausas, PARAR, intervenção humana, limites de frequência e reconsulta o financeiro imediatamente antes de enviar. Já paguei abre a conferência com o administrador existente; Ainda não paguei mantém a fatura e avisa o administrador. Se todas as faturas acompanhadas já estiverem pagas, dispensa a pergunta e notifica o administrador uma vez com a confirmação do sistema. Falhas ou resultados incertos não geram repetição automática. Desconexão ou módulo desativado preservam o agendamento para o próximo horário permitido. Informações fornecidas pelo administrador podem criar um acompanhamento auditado, sem inventar mensagem recebida ou dar baixa na fatura.
# Relatório diário ao administrador

## Encerramento dos treinos

## Cadastro e inativação pelo administrador

### Números adicionais da conta

Em Minha conta → Administradores no WhatsApp, cada administrador pode adicionar até dez números adicionais, com descrição opcional, ou revogá-los. O telefone principal continua sendo alterado em Editar perfil. Os adicionais recebem as mesmas permissões administrativas e os avisos de comprovantes, saídas, conferências, promessas e relatório diário.

Os vínculos ficam em `comm_admin_whatsapp_numbers`, no banco do módulo, associados ao canal e ao usuário administrador. Um número não pode pertencer a outra conta ou ser compartilhado como acesso administrativo entre CTs. As formas brasileiras com e sem nono dígito são equivalentes para exclusividade e não duplicam notificações. O cargo e o CT do usuário são revalidados em cada mensagem e antes dos envios; remoção do adicional ou revogação do cargo bloqueia os próximos envios administrativos. Todas as alterações são auditadas. O painel permite gerenciar somente os adicionais da conta autenticada.

O número exclusivo cadastrado como administrador pode usar `CADASTRAR ALUNO` (opção 4 do menu) e `INATIVAR ALUNO` (opção 5). A autorização é conferida em cada mensagem e novamente antes da alteração; não depende de código nem de sessão de uma hora. `CANCELAR` interrompe o rascunho.

Cadastro coleta nome completo, telefone, plano mensal ativo ou Sem plano, vencimento de 1 a 28 e observação opcional. Mostra os dados e pede confirmação por botão. O worker chama a operação existente `members:createStudent` na API local com autenticação curta do administrador; preserva limites do CT, vínculo do plano e geração inicial de mensalidade. Não cria acesso ao app nem envia senhas ou mensagens ao aluno. Cadastros com mesmo nome ou telefone exigem conferência no app.

Também reconhece frases como "quero cadastrar um aluno". Uma ficha em linhas `Nome completo:`, `Data de nascimento:`, `Email:`, `Telefone:`, `Instagram:`, `Plano:` e `Data de pagamento dia (13)` preenche os dados de uma vez. Nascimento é validado em DD/MM/AAAA e o dia informado é vencimento, não confirmação de pagamento. Se o plano estiver ausente ou ambíguo, pergunta qual plano usar. Quando a ficha estiver completa, conclui automaticamente sem a confirmação extra do fluxo manual; conserva quota, exclusividade, auditoria e proteção contra resultados incertos. "Tô sem" em Instagram significa campo vazio.

Foto JPG/PNG de até 5 MB pode ser enviada durante o rascunho ou em até dez minutos após o cadastro, antes de outra operação. O vínculo usa o rascunho ou a operação concluída da mesma conversa, administrador e CT, nunca o nome público ou telefone do aluno. A imagem passa pela validação de mídia e pelo serviço de upload existente. O envio posterior altera apenas a foto do aluno criado. Não interpreta texto contido em imagens.

Administradores cadastrados não têm as pausas artificiais de cinco segundos para leitura/digitação. Respostas administrativas têm prioridade na fila e dispensam o intervalo artificial de conversação; limites gerais de consumo, controles de envio e revalidação de acesso permanecem. Alunos mantêm o ritmo anterior. A recepção atualiza automaticamente, sem botão de atualização manual no cabeçalho.

Inativação busca por nome ou telefone apenas no CT, exige escolha do aluno, motivo e confirmação. Preserva todas as faturas, registra a situação Cancelou, pausa cobranças e mantém histórico. Administradores e professores são gerenciados pelo app. Operações são persistidas com identificador único e auditoria. Resultado incerto não é repetido automaticamente: o administrador confere no aplicativo antes de tentar novamente.

Após o pedido de saída e a identificação pelo nome completo, a recepção inativa o cadastro (`members.status=inactive`) e registra a situação do plano como cancelada (`payment_status=cancelled_month`). Preserva as faturas existentes, inclusive pendências, valores e pagamentos; não utiliza a operação administrativa de desativação que cancela todas as mensalidades. Alunos inativos ficam fora das cobranças e da renovação automática. A pausa de lembretes considera as formas brasileiras do número com e sem nono dígito. Motivo, feedback e resumo ao administrador continuam no fluxo de encerramento.

O ajuste dos cadastros antigos é registrado em auditoria, sem enviar mensagens aos alunos. O texto visual "Cancelou" depende da versão publicada do cliente Flutter.

Às 18h no fuso do CT, o worker registra um resumo e coloca o relatório no WhatsApp dos administradores cadastrados e autorizados daquele CT. Mantém também a notificação no painel. Se o worker voltar depois das 18h, recupera o relatório daquele dia, com corte às 18h.

O período vai das 18h do dia anterior às 18h do dia atual, incluindo pagamentos feitos à noite. O relatório lista pagamentos efetivamente confirmados no financeiro, contatos que não responderam depois do último lembrete enviado no período, saídas comunicadas e saídas registradas pelo administrador, ajustes autorizados e observações (incluindo pagamentos em conferência e promessas de pagamento). Promessa e comprovante não equivalem a pagamento confirmado. A situação sem resposta é apurada até o horário do relatório.

O conteúdo é persistido por canal e dia; a entrega usa chaves únicas por administrador e parte, preservando o mesmo resumo nas tentativas. Relatórios longos são divididos em mensagens, mantendo os limites e o espaçamento existentes. O envio depende de conexão e telefone válido do administrador. A função `dailyReport` permite visualizar o conteúdo sem enviar mensagens.

## Continuidade das conversas

### Janela dos lembretes de mensalidade

Uma mensalidade futura com status `pending` não significa atraso. O agendamento só seleciona vencidas, vencendo hoje ou na véspera, no fuso do CT; o envio reconsulta pagamento, aluno e vencimento. As etapas da véspera e do vencimento têm chaves próprias, sem reutilizar a antiga chave genérica `pending`, que poderia ter sido consumida por uma cobrança antecipada incorreta. Mensagens já enfileiradas com uma etapa futura incompatível são canceladas antes de chamar o provedor. O intervalo e os limites gerais de envio continuam aplicados.

### Caixa de conversas e fotos

A recepção usa o mesmo AnimatedBackground das outras telas do FitFlow. As configurações mostram conexão e ativação do atendimento e dos lembretes; catálogo público, acesso administrativo, resumo operacional e laboratório de IA não aparecem mais nessa tela. O catálogo continua vindo dos serviços do CT, e alternar os módulos não sobrescreve publicInfo.

Fotos e nomes públicos dos contatos são consultados na Evolution e armazenados por canal; nomes públicos não identificam financeiramente o aluno. Sem foto disponível, o cliente usa um ícone. O worker atualiza o cache a cada cinco minutos. A ação autenticada `communications:syncConversation` consulta até as cem mensagens recentes por forma do número, somente para a conversa do CT. Mensagens não disponíveis na sessão conectada não podem ser recuperadas por essa consulta.

O corpo exibido, os rótulos dos botões e o horário do provedor ficam separados do texto e das escolhas usados pelas regras. Mensagens importadas recebem source=whatsapp_history e processed_at preenchido, sem gerar respostas, cobranças, confirmação financeira ou intervenção humana. A sincronização deduplica pelo ID do provedor e preserva estado, identidade e histórico operacional. A lista mantém até cem mensagens, na ordem do horário disponível da mensagem; conversas mostram o horário da última mensagem. A interface sincroniza a conversa aberta a cada minuto e mantém o histórico local quando a consulta ao provedor falha.

As formas brasileiras do mesmo número com e sem nono dígito passam a usar uma conversa por CT. A identidade do aluno continua sendo obtida pelo nome completo. O endereço original recebido é preservado para marcar a mensagem como lida. Conversas antigas são unificadas por script versionado, preservando mensagens, conferências, promessas, intervenção humana e pedidos de parada. IDs antigos redirecionam para o histórico unificado. Cadastros conflitantes permanecem separados e são auditados para conferência.

Respostas curtas como "Ontem à noite" são relacionadas à pergunta de pagamento pendente e encaminhadas para conferência; nunca quitam a fatura. Agradecimentos após a conclusão não geram mensagens extras. Dúvidas novas continuam disponíveis. Mensagens que precisam de esclarecimento recebem uma pergunta focada no assunto e entram no relatório.

Botões de cobrança anteriores continuam válidos por até sete dias. Botões de acompanhamento, conferência e cadastro dependem do estado da operação, do CT e do destinatário autorizado. Referências inválidas não mudam o contexto para o menu. O relatório das 18h também mostra pagamentos em conferência, falhas de entrega, respostas para esclarecer e acompanhamentos vencidos com faturas ainda abertas. Os totais de envio usam o horário efetivo de envio, e conversas unificadas não são contadas duas vezes. A IA real permanece desativada.

### Revisão da caixa de atendimento — 14/10/2026

A nova tela Atendimento WhatsApp e Instagram consulta o banco a cada cinco segundos e reconcilia a conversa WhatsApp aberta com a Evolution no máximo uma vez por minuto. A reconciliação é passiva e não gera respostas para mensagens importadas. Ao acompanhar o final da conversa, novas mensagens mantêm a rolagem no final; consultar mensagens antigas não força a rolagem. Requisições concorrentes da mesma conversa são evitadas.

Conversas e histórico excluem envios cancelados e placeholders de cobrança ainda não enviados ou com falha. A ordenação usa primeiro o horário do provedor, depois o envio efetivo, e por último a criação. Conversas unificadas incluem as mensagens dos aliases na prévia e no horário. O corpo apresentado remove asteriscos sem alterar o contexto interno das regras.

A imagem Evolution `fga-evolution:2.3.7-pairing2-interactive1-heading1` preserva os botões e corrige o título vazio que o provedor renderizava como **. Títulos e descrições interativos passam a texto simples. A alteração é versionada em infra/evolution/patch-button-heading.mjs, com teste de compatibilidade; os builds normais também aplicam o patch. Mensagens antigas no celular não são reescritas.

Instagram: configuração e homologação descritas em [instagram-setup.md](instagram-setup.md). O aplicativo Meta e suas credenciais ainda precisam ser fornecidos; nenhuma conta Instagram foi ativada automaticamente.
