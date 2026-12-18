# Instagram no módulo de Comunicação

O canal usa a API oficial com Instagram Login para contas profissionais (Empresa ou Criador). Cada CT autoriza a própria conta. WhatsApp e Instagram compartilham a caixa de atendimento e preservam canais, credenciais e histórico separados. A IA real permanece desativada.

## Configuração necessária

1. Crie um aplicativo no Meta for Developers com Instagram Login. Configure os casos de uso e os perfis de teste exigidos pela Meta.
2. Solicite `instagram_business_basic` e `instagram_business_manage_messages`. Para usuários fora dos papéis de teste, conclua a revisão e os requisitos de acesso apresentados no painel Meta.
3. Retorno OAuth: `https://api.fgaos.com.br/auth/instagram/callback`.
4. Webhook: `https://api.fgaos.com.br/webhook/instagram`. Assine `messages`, `messaging_postbacks` e `messaging_seen`.
5. Informe sua política de privacidade real. Instruções de exclusão dos dados locais: `https://api.fgaos.com.br/integrations/instagram/data-deletion`.
6. Configure somente no servidor: `INSTAGRAM_CLIENT_ID`, `INSTAGRAM_CLIENT_SECRET` (credenciais Instagram), `META_APP_SECRET` (assinatura dos webhooks), `INSTAGRAM_WEBHOOK_VERIFY_TOKEN`, `INSTAGRAM_TOKEN_ENCRYPTION_KEY` (32 bytes aleatórios em base64), `INSTAGRAM_API_VERSION` (versão suportada pelo aplicativo Meta) e `INSTAGRAM_REDIRECT_URI`.
7. Aplique a migração `scripts/migrations/instagram.sql` após `communications.sql`, antes de reiniciar API e worker. Preserve a chave de criptografia nos backups protegidos; trocá-la exige reconectar as contas.
8. No FitFlow, abra Configuração da operação → Instagram, conecte, autorize no Instagram e depois ative o atendimento automático.

## Comportamento

As DMs iniciadas pelo usuário abrem a janela de atendimento de 24 horas adotada pelo conector. Eventos antigos não abrem essa janela. O piloto responde horários, planos e acesso ao aplicativo usando o catálogo do CT. Informações financeiras individuais vão para o portal autenticado. Não há cobrança em massa por DM. A resposta manual pelo Instagram pausa a automação daquela conversa. Áudio e anexos ficam para atendimento manual nesta versão.

O histórico começa com eventos recebidos após a conexão, sem importação retroativa. Tokens ficam cifrados no banco. Webhooks assinados são persistidos antes da confirmação, deduplicados e vinculados pela conta cadastrada no servidor. Resultado incerto de envio não é repetido automaticamente. Limites internos não representam cotas oficiais da Meta.

Desconectar preserva histórico e remove a credencial local. Excluir dados exige confirmação e apaga somente os dados Instagram daquele CT. Para revogar a autorização do aplicativo na Meta, use as configurações da conta Instagram. Mensagens existentes na Meta não são apagadas pelo FitFlow.

## Validação e ativação

Primeiro teste com perfis autorizados no aplicativo Meta: conexão, DM de horários, plano, resposta manual, desligamento e reconexão. Confira os eventos no painel e as restrições apresentadas pela Meta. Sem aplicativo e credenciais, o estado é não configurado e nenhum envio Instagram é feito. Publicar o frontend é necessário para exibir a nova aba.

Os testes automatizados usam bancos isolados e um provedor fictício, incluindo assinatura inválida, repetição de webhook, isolamento entre CTs, expiração da janela, OAuth único, falha de envio e exclusão dos dados. Eles não substituem a homologação real na Meta.

Referência oficial: [Instagram API com Instagram Login, coleção da Meta](https://www.postman.com/meta/instagram/folder/6raa77c/instagram-api-with-instagram-login).
