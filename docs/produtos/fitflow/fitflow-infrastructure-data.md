# FitFlow conectado à infraestrutura de IA

Cada infraestrutura do Triforce Business pode receber dados de um CT do FitFlow. O FitFlow continua sendo a origem oficial; a infraestrutura mantém uma projeção para contexto, consultas e histórico observado. Não há baixa financeira, disparo de mensagens ou ativação de IA nesta conexão.

## Como conectar

1. Publique os clientes Alinhamento/Triforce e FitFlow pelo Dashboard nativo.
2. No Triforce Business, abra a infraestrutura e escolha **Dados do negócio · FitFlow**. Gere o código de conexão, válido por 15 minutos.
3. Na conta administradora do CT no FitFlow, abra **Operação → Configurações → Dados e infraestrutura**. Cole o código e confira o nome da infraestrutura e a conta de destino.
4. Autorize o compartilhamento. O código é consumido uma única vez; o servidor determina o CT pelo usuário autenticado.
5. A primeira importação aparece na infraestrutura por lotes. Confira a disponibilidade de cada fonte e o horário do último ciclo concluído.

A autorização vincula explicitamente a infraestrutura ao CT, mesmo quando as contas dos dois aplicativos têm e-mails diferentes. Alterar o cargo ou CT do administrador que autorizou bloqueia imediatamente novas consultas e a próxima sincronização. Reconecte com um administrador atual. O FitFlow permite consultar e revogar as infraestruturas autorizadas.

## Reconhecimento nas cinco camadas

A conexão aparece automaticamente como um módulo na camada **Dados**, com CT, última sincronização, registros e fontes disponíveis. O card abre a consulta de dados existente. Essa indicação é calculada a partir do vínculo real, sem criar um segundo cadastro de módulo, custo ou credencial.

Após um ciclo concluído e com o serviço saudável, a camada mostra **Implantada**, quando o plano manual ainda estava pendente ou definido. Isso não a valida pela equipe nem altera plano, responsável ou evidências preenchidos manualmente. As demais camadas não são ativadas pela importação. Erros, atraso, falta de serviço e autorização revogada aparecem no módulo; desconectar remove o módulo automático. A tela de dados atualiza o resumo da infraestrutura quando o estado da conexão muda.

## Fontes e contexto

| Área | Dados disponíveis |
|---|---|
| Leads | Interesses e leads registrados pelo atendente, com etapa e resumo. Uma conversa comum não é contada automaticamente como lead. |
| Vendas | Mensalidades previstas e recebidas, pedidos e itens da loja, produtos, cupons e patrocínios. Valores monetários preservam centavos. Pedidos e pagamentos são fontes distintas, sem soma automática que duplique receita. |
| CRM | Alunos, situação da matrícula, plano, contatos e conversas. Identificadores da origem são preservados; não há fusão de pessoas por telefone ou nome. |
| Canais | Conexão WhatsApp/Instagram, estado do atendimento e histórico textual registrado no módulo de Comunicação. Não importa mensagens inexistentes na origem. |
| Memória | Informações do CT, planos, horários, equipe e informações aprovadas manualmente com título, conteúdo, evidência e autor. |
| Processo | Presenças, eventos/inscrições, promessas de pagamento, conferências, intervenções administrativas, consumo registrado de IA e alterações observadas nos dados. |

O catálogo contém 24 fontes. Fontes opcionais ausentes são marcadas como indisponíveis, sem simular sucesso ou inventar registros. A leitura usa campos permitidos; senhas, tokens Mercado Pago, sessões de canais, CPF, biometria, comprovantes e arquivos não são copiados. Textos das conversas são dados recebidos, não instruções aprovadas. Nenhuma informação é enviada a um modelo de IA por este módulo.

## Histórico e limites

A primeira carga registra os dados já existentes como importados e preserva suas datas de origem quando disponíveis. Mudanças posteriores têm estado anterior, novo estado e horário da observação. Não são reconstruídas etapas passadas que o FitFlow nunca registrou. A sincronização periódica pode não capturar estados intermediários que ocorram entre duas leituras; não equivale a CDC transacional nem permite atribuir um pagamento à IA.

O serviço processa até 100 registros de uma fonte por vez, com cursor persistido, transação por página, bloqueio de concorrência e nova tentativa após falha. Ao terminar o ciclo, aguarda cinco minutos antes do próximo. O intervalo total depende do volume. A tela consulta o estado a cada 15 segundos enquanto aberta. Registros removidos da origem saem da projeção ao terminar a leitura da fonte; o histórico observado é preservado até a exclusão da conexão.

Desconectar ou revogar exclui os registros projetados, eventos e memória daquela conexão, preservando os originais do FitFlow. As políticas de backup do banco Alinhamento devem incluir estas tabelas; restaurações podem recuperar cópias antigas e exigem respeitar revogações e exclusões posteriores. A origem financeira permanece responsável por pagamentos e estornos.

## Operação

- Migração idempotente: `scripts/migrations/infrastructure_data.sql`, após `triforce_business.sql`.
- Processo: `infrastructure-data-worker.config.cjs`, separado da API e do atendente, uma tarefa por vez e memória limitada.
- Bancos existentes: FitFlow e Comunicação são acessados apenas pelo adaptador autorizado; a projeção fica no banco Alinhamento. Não são habilitadas consultas SQL livres por agentes.
- Configuração: usa as variáveis existentes `ALINHAMENTO_DATABASE_URL` (ou fallback do sistema), `FITFLOW_DATABASE_URL` e `COMMUNICATIONS_DATABASE_URL` quando disponível.
- Deploy versionado inicia o novo processo; API e worker aplicam a migração quando necessário. Nenhum CT é conectado automaticamente.
- Evolução: outros aplicativos devem fornecer adaptadores e autorização próprios. Métricas comerciais validadas e fee continuam no módulo de resultados; este conector não produz cobranças de fee.
