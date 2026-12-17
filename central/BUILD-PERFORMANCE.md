# Compilações incrementais

O dashboard preserva os caches Flutter e Gradle ao gerar APK, AAB e Windows. A limpeza continua disponível em **Ferramentas Flutter → Limpar cache**, para recuperação de builds com problemas. A primeira compilação ainda precisa preparar ferramentas e dependências.

## Ações Android

- **Gerar APK local**: release para múltiplas arquiteturas; copia a versão ARM64 para a Área de Trabalho, sem enviar arquivos ao servidor.
- **APK rápido (celular USB)**: detecta a arquitetura do Android físico conectado e compila somente para ela. Copia `<app>-rapido.apk` para a Área de Trabalho. Requer um único aparelho autorizado; não instala nem publica o APK.
- **Gerar APK e publicar → /baixar + OTA**: compila o conjunto completo e executa a publicação existente. Disponível nos módulos que já tinham publicação configurada.

Para testar alterações de interface no aparelho, prefira **Iniciar frontend → Celular USB** e use Reload/Restart enquanto a sessão estiver aberta.

## Menos trabalho por build

- **APK local** compila só ARM64 (o único arquivo copiado para a Área de Trabalho). **APK e publicar** mantém ARM32 + ARM64 para o OTA.
- **Filtro de assets**: builds de Triforce, AutoFlow, ImobGrowth e BioFlow agora também podam os assets de outros produtos, com os filtros de `frontend/scripts/filter_assets.js` (os de Triforce, AutoFlow e ImobGrowth são os mesmos do CI). BioFlow, Cérebro e Financeiro usam o mesmo conjunto do Triforce, porque rodam sobre as telas e widgets dele; sobram ~2 MB de assets em vez de ~97 MB. Cérebro e Financeiro ainda não têm módulo no dashboard.
- **Deploy tudo** pula produtos cujo `lib/`, `assets/` e pubspec não mudaram desde o último deploy bem-sucedido (marcas em `%APPDATA%\FgaDashboard\deploy-stamps`). Como `lib/` é compartilhado, qualquer mudança nele refaz todos. O deploy de um produto isolado sempre roda; **Limpar cache** esquece as marcas.
- **Dashboard**: TieredPGO e, no `publish` (`-r win-x64`), ReadyToRun, para abrir mais rápido.

## Preparação e caches

As sessões de execução mantêm seus ambientes por produto. Quando os arquivos de configuração não mudaram, a cópia é dispensada. Alterações em `lib/` e `assets/` aparecem pelos vínculos existentes e não exigem nova cópia.

A resolução de dependências é reutilizada somente quando pubspec, lockfile, overrides, SDK identificado nas propriedades locais e cache de pacotes continuam válidos. Configuração ausente, inválida ou pacotes removidos provocam novo `pub get`. A execução usa `--no-pub` após essa preparação.

O Gradle usa cache de tarefas e paralelismo. O cache de configuração não é ativado automaticamente: depende da compatibilidade dos plugins Android/Flutter. O diretório padrão do Gradle é mantido para reaproveitar ferramentas e dependências já baixadas.

O console exibe `[tempo]` com a duração de cada processo. Compare o mesmo app, plataforma e modo em duas compilações consecutivas; a segunda deve aproveitar o trabalho anterior. Não há percentual de ganho garantido sem medir os builds reais.

## Verificação

Execute `dotnet test dashboard-csharp/tests/FgaDashboard.Tests` (xUnit; roda também no CI, `.github/workflows/dashboard-ci.yml`). Os testes cobrem invalidação do cache, recuperação de dependências, catálogo Android, histórico de execuções e o executor de jobs. Compile o dashboard com `dotnet build dashboard-csharp/src/FgaDashboard.App`.
