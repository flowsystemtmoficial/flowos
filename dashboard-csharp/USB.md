# Abrir um app no Android por USB

1. Ative as opções do desenvolvedor e a **Depuração USB** no Android.
2. Conecte o aparelho com um cabo de dados e autorize o computador na tela do celular.
3. Abra o produto no dashboard e escolha **Iniciar frontend → Celular USB (Android ADB) → Rodar**.

Disponível para Agenda OS, SentinelaGPS, GrillFlow, FGA Admin, FitFlow, AutoFlow e Triforce. Site Next.js e backend local não são aplicativos Android.

O dashboard procura um Android físico conectado por cabo. Se nenhum estiver disponível, mostra uma orientação no console. Se houver vários, deixe apenas o aparelho desejado conectado. Reload e Restart continuam disponíveis durante a execução.

AutoFlow e Triforce têm flavors Android próprios (`autoflow` e `alinhamento`), com nomes e pacotes separados. Seus clientes em `google-services.json` são configurações locais provisórias conforme a convenção do projeto; não representam cadastro real desses apps no Firebase. Integrações Firebase exigem substituir esses clientes pelas configurações oficiais.
