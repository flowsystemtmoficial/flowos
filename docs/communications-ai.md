# Recepção digital — Comunicação e IA do FGA OS

## Estado da entrega

O núcleo de Comunicação e o laboratório de IA são módulos do backend, com o
FitFlow como primeiro adaptador. A tela existente `/admin/automacao-whatsapp`
abre a recepção digital; as rotas anteriores continuam apontando à mesma tela.
Nada é habilitado automaticamente para um CT. Não há inferência local.

O atendimento real usa regras. Gemini recebe apenas cenários fictícios fixos;
a API rejeita texto livre, histórico, parâmetros extras e identificadores de alunos
na demonstração. Não existe um botão para habilitar IA em produção nesta versão.
Áudios recebem orientação para enviar texto. Comprovantes são vinculados à mensalidade e enviados ao administrador; a conversa permanece automática.

## Configuração do piloto

Requisitos: Node >=20, Docker Compose com `--wait`, PM2 e PostgreSQL do FitFlow.
As dependências npm são fixadas no lockfile. As imagens da infraestrutura têm
tags fixas; valide as imagens e a conexão Baileys em homologação antes de usar um
número real. O banco novo contém exclusivamente comunicação/IA e Evolution,
em databases separados; não exige mudanças nas tabelas de alunos/pagamentos.

1. Preparar as variáveis comentadas em `servidor/.env.example` no servidor.
   Usar senhas aleatórias compatíveis com URL e segredos diferentes para banco,
   API Evolution e webhook. Nunca colocar segredos no Flutter ou no Git.
2. `COMMUNICATIONS_DATABASE_URL` aponta a `127.0.0.1:5434/db_communications`.
   `EVOLUTION_DATABASE_URL` usa `communications-postgres:5432/evolution` na rede
   Docker; incluir `connection_limit=5` na query string para limitar o pool.
3. Executar `docker compose -f docker-compose.communications.yml up -d --wait`,
   `npm run communications:migrate` e
   `pm2 startOrRestart communications-worker.config.cjs`. O pipeline faz esses
   passos quando `COMMUNICATIONS_DATABASE_URL` está definida. Sem ela, ignora
   o módulo; os aplicativos atuais continuam usando o servidor existente.
4. Configurar `EVOLUTION_WEBHOOK_URL=https://api.fgaos.com.br/webhook/evolution`.
   Esse caminho precisa passar pelo proxy para Express, sem autenticação de
   usuário; o webhook exige o cabeçalho secreto configurado na Evolution.
5. Entrar como administrador do CT, conectar um número de teste por QR Code,
   cadastrar horários, planos públicos e link HTTPS do aplicativo.
6. Habilitar atendimento e ativar lembretes. As cobranças usam os telefones
   cadastrados dos alunos, sem autorização individual, por decisão do produto.
   Telefones registrados na comunicação incluem DDI. No adaptador FitFlow,
   cadastros brasileiros legados com DDD e 10/11 dígitos recebem o prefixo 55.
   Números ambíguos ou compartilhados não
   recebem dados financeiros automaticamente. Pedido de parada nunca é apagado
   ao sincronizar novamente o cadastro.
7. Validar os cenários abaixo antes de conectar um número de produção.

## Rotas e extensão para outros apps

Todas as operações resolvem o administrador e o CT a partir de JWT verificado
e vínculo no banco, sem aceitar organização via argumentos ou cabeçalhos.
Usuários sem vínculo administrativo são recusados. Os handlers estão nos mapas
query/mutation/action do emulador existente.

| Operação | Tipo | Comportamento |
|---|---|---|
| `communications:getConfig` | query | Estado e informações públicas |
| `communications:listConversations` | query | Últimas 100 conversas do CT |
| `communications:listMessages` | query | Últimas 100 mensagens de uma conversa |
| `communications:getDashboard` | query | Fila, envios incertos, heartbeat e resumos |
| `communications:listBillingContacts` | query | Busca de até 50 alunos e consentimento |
| `communications:updateConfig` | mutation | Ativação, cobrança, timezone e informações públicas |
| `communications:setConversationMode` | mutation | Humano/automático e resolução de pendência |
| `communications:sendReply` | mutation | Resposta manual persistida antes do envio |
| `communications:recordConsent` | mutation | Registro auditável, exige `attested=true` |
| `communications:connect` | action | Configura webhook e retorna QR Code |
| `ai:getConfig`, `ai:getUsage` | query | Disponibilidade e consumo do laboratório |
| `ai:runDemo` | action | Aceita apenas `scenario` e token; não envia WhatsApp |

`cts:getVzapsConfig` e `cts:updateVzapsConfig` são aliases de compatibilidade.
Retornam estado real; não anunciam credenciais VZaps configuradas. Templates
VZaps não são usados e tentativas de salvá-los retornam erro explícito.

Para adicionar outro app, registrar seu adaptador em `communications/adapters.js`
e implementar autorização própria, consultas públicas e financeiras, verificação
de aluno/cliente, candidatos a cobrança e notificações. Nunca importar regras do
FitFlow para o núcleo. O núcleo de IA não possui acesso ao banco do produto.

## Fluxo e limites

O webhook persiste mensagens antes de responder, deduplica por instância e ID
do provedor e usa locks por conversa. Eventos de grupos, status e importação
histórica não disparam o bot. Ecos de envios do sistema não assumem como humanos;
respostas enviadas diretamente pelo número conectado pausam o atendimento.
O estado da conexão e a configuração do webhook são reconciliados a cada minuto.
O worker repara configurações perdidas e registra a ação sem expor segredos.
Mensagens recebidas com o módulo desativado não geram respostas retroativas;
pedidos de parada são processados mesmo nessa condição.

O worker tem uma tarefa simultânea e despacha a cada cinco segundos. A fila
pg-boss usa tentativas limitadas com espera progressiva. Falhas de envio após
tentativa ao provedor ficam `uncertain`; não são repetidas. Reiniciar o worker
transforma envios interrompidos em pendências para conferência.

Cobranças são preparadas às 9h locais para mensalidades pendentes e atrasadas.
Há um primeiro lembrete para pendentes e novas etapas de três dias para atrasadas.
Antes de enviar, reconsultar estado, valor, aluno, telefone, dia/etapa, opt-out e
intervenção humana. Uma cobrança por contato a cada 24 horas, com chave única por
pagamento/etapa. Lembretes financeiros podem iniciar conversa sem mensagem prévia.
O atendente pede o nome completo e procura correspondência única entre alunos ativos do CT. Não usa o telefone recebido para selecionar aluno. Nome informado é uma seleção de cadastro, não autenticação. Nomes duplicados ou não encontrados recebem orientação para conferir o cadastro ou acessar o aplicativo. Cada lote diário é preparado uma vez, sem disparo retroativo no dia.
Comprovantes não confirmam pagamentos. Descontos, negociações e alterações financeiras não são aprovados pelo atendente; seguem disponíveis ao administrador no financeiro.

Às 18h, gerar resumo diário no banco de comunicação e notificação no FitFlow.
Pagamentos são os confirmados pelo sistema naquele dia, sem atribuição causal
à mensagem. Logs e auditoria não registram segredos nem conteúdo das mensagens
de API. Histórico de atendimento fica no banco e exige acesso administrativo.
Logs brutos do container Evolution ficam desativados, pois a versão do provedor
pode imprimir conteúdo de mensagens. Diagnóstico usa estado, auditoria e fila
do FGA OS; Redis e PostgreSQL mantêm apenas logs operacionais limitados.

## Laboratório Gemini e áudio

Configurar `GEMINI_API_KEY`, `GEMINI_MODEL` e `AI_DEMO_DAILY_LIMIT` (20 por CT/dia
por padrão, máximo 100). Cotas falhas também contam. Nenhum fallback pago é
acionado. Modelo indisponível/cota esgotada retorna erro controlado.

O cenário `audio` inclui um WAV com voz sintética em português e conteúdo
inteiramente fictício. Para substituir, o operador configura `AI_DEMO_AUDIO_PATH`
e seu SHA-256 em `AI_DEMO_AUDIO_SHA256`.
O código verifica hash, estrutura, tamanho máximo de 4 MB e duração de até dois
minutos. Não há upload de gravações reais para o laboratório. Preparar o fixture
com fala sintética de um CT fictício e nunca com gravação de aluno.

## Backup, restauração e observação

Instalar restic e preparar um repositório externo criptografado. Configurar
`RESTIC_REPOSITORY`, `RESTIC_PASSWORD` e credenciais do destino em
`/root/servidor_tcp/.communications-backup.env`, com permissão 600. Inicializar o
repositório restic antes de ativar o timer. A pipeline instala o timer quando esse
arquivo existe; a agenda é diária às 3h de São Paulo.

O backup pausa o worker e Evolution temporariamente, grava dumps dos dois bancos e tar das
sessões, reinicia os serviços e envia ao restic. Mantém sete diários, quatro semanais
e três mensais. O worker deve detectar a conexão interrompida e segurar a fila.
O Redis é cache reconstruível; não é a fonte de verdade do histórico/fila.

Executar `communications_restore_check.sh SNAPSHOT` para restaurar em databases
`test_restore_*`, validar tabelas e integridade do tar e apagar apenas esses
artefatos temporários. Uma recuperação operacional também exige conferir o
número conectado e reconectar se necessário antes de reativar atendimento.

`comm_worker_health` registra heartbeat, RAM livre/total, RSS, carga, espaço livre,
quantidade e idade do backlog.
`comm_metrics` preserva amostras por minuto por sete dias, incluindo a latência
do endpoint local `/health`. Essa sonda é um diagnóstico de disponibilidade;
o aceite de p95 deve incluir também consultas reais da API sob carga equivalente.
Correlacionar as amostras com métricas da API atual; testar
latência antes/depois sob a mesma carga. Não habilitar mais números antes de
72h estáveis, sem OOM, com pelo menos 20% de RAM livre, fila sem crescimento
contínuo e latência p95 da API sem piora superior a 20%. Se os limites forem
violados, pausar expansão e aumentar recursos. 2 GB não garantem três CTs.

## Testes e aceite

`npm run test:communications` executa políticas e, quando configurados os URLs
`TEST_COMMUNICATIONS_DATABASE_URL` e `TEST_FITFLOW_DATABASE_URL`, integração real
com PostgreSQL. Os databases de teste devem começar com `test_`; nunca apontar
para produção. Os testes criam fixtures fictícios e esperam databases descartáveis.

Validar: administrador/aluno e isolamento entre CTs; webhook sem segredo;
duplicação; histórico e grupos; resposta humana e eco; pagamento antes do envio;
telefone compartilhado; opt-out; timeout; quota e rejeição de entrada livre na IA;
agenda e resumo; persistência da fila após falha. No piloto, validar também QR,
reconexão real, entregas e leitura, push do administrador e restauração externa.

Não incluir novos apps ou IA real antes de validar o primeiro CT. O consumo por
CT é registrado desde a demonstração; preços e franquias dependerão do piloto.

## Verificação desta implementação

Foram aprovados 20 testes de backend (incluindo integração com PostgreSQL real
descartável e worker separado), quatro testes de interface, análise Dart sem
avisos e compilação Web do FitFlow. YAML da infraestrutura/pipeline e sintaxe dos
scripts de backup/restauração também foram verificados.

A conexão com Evolution/Baileys real, chamadas Gemini, restauração via restic e
72 horas de estabilidade ainda exigem o ambiente configurado do piloto. Nenhum
serviço novo foi ativado na VPS nesta entrega. A auditoria npm do backend reportou
24 avisos de vulnerabilidade (dois críticos); a atualização geral dessas
dependências deve ser tratada antes da liberação em produção.

## Compatibilidade de pareamento (2026-10-10)
A imagem local fga-evolution:2.3.7-pairing1 adapta o tratamento de companion_reg_refresh proposto em https://github.com/evolution-foundation/evolution-api/pull/2727 ao Baileys 7.0.0-rc.9 presente na imagem v2.3.7. O build verifica versão e trechos esperados e falha diante de mudanças. Testes isolados verificaram rotação do segredo, atualização de QR e proteção de sessão registrada/evento inválido. Aplicado na VPS; pareamento real ainda depende do teste no celular. Para reverter, restaurar image evoapicloud/evolution-api:v2.3.7 e remover build no compose, recriando somente Evolution sem apagar volumes. A importação integral de conversas anteriores ainda não está implementada.

### Revisão após falha no celular
A adaptação rc.9 não resolveu o pareamento no teste do usuário. Foi substituída por baileys@7.0.0-rc14 e patch completo da PR2727, vendorizado a partir de dffeac4, em imagem fga-evolution:2.3.7-pairing2. Dependências instaladas isoladamente para preservar as da Evolution. Build/import e testes dos handlers passaram, e endpoint connect gerou QR real. O pareamento ainda depende de validação no celular. Frontend agora consulta communications:getConnectionQr a cada 5 segundos durante conexão; publicar o frontend para disponibilizar a renovação automática. A correção upstream ainda não foi integrada oficialmente.

## Atendimento automático por regras (2026-10-11)

A IA real permanece desativada. O adaptador FitFlow usa autonomous=true para responder sem encaminhar a uma fila humana: dúvidas não reconhecidas pedem reformulação, áudios pedem texto e interesse em turma é registrado sem prometer reserva. O administrador ainda pode assumir manualmente pelo painel. Parada e envio incerto mantêm bloqueios operacionais.

A Evolution tem readMessages=true na conexão atual e nas novas conexões. A identificação por nome fica em app_identity, separada do telefone de transporte, e é revalidada por organização antes de enviar um Pix. Lembretes proativos continuam usando o telefone cadastrado para entrega; esse telefone não identifica o aluno na consulta iniciada na conversa.

## Temporização de leitura e resposta

A leitura imediata da Evolution fica desativada (readMessages=false). O worker considera entradas após pelo menos cinco segundos do recebimento persistido, marca a mensagem como lida pelo endpoint markMessageAsRead e processa a resposta. Texto e mídia usam delay=5000; na integração Baileys instalada, esse atraso envia presença composing por cinco segundos antes do envio. O intervalo da fila é de um segundo; tempo total pode aumentar por consulta ao financeiro, rede e limites de envio. Não há consumo de IA.
