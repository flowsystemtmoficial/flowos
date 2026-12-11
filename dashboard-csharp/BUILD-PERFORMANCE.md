# Compilações incrementais

O dashboard preserva os caches Flutter e Gradle ao gerar APK, AAB e Windows. A limpeza continua disponível em **Ferramentas Flutter → Limpar cache**, para recuperação de builds com problemas. A primeira compilação ainda precisa preparar ferramentas e dependências.

## Ações Android

- **Gerar APK local**: release para múltiplas arquiteturas; copia a versão ARM64 para a Área de Trabalho, sem enviar arquivos ao servidor.
- **APK rápido (celular USB)**: detecta a arquitetura do Android físico conectado e compila somente para ela. Copia `<app>-rapido.apk` para a Área de Trabalho. Requer um único aparelho autorizado; não instala nem publica o APK.
- **Gerar APK e publicar → /baixar + OTA**: compila o conjunto completo e executa a publicação existente. Disponível nos módulos que já tinham publicação configurada.

Para testar alterações de interface no aparelho, prefira **Iniciar frontend → Celular USB** e use Reload/Restart enquanto a sessão estiver aberta.

## Preparação e caches

As sessões de execução mantêm seus ambientes por produto. Quando os arquivos de configuração não mudaram, a cópia é dispensada. Alterações em `lib/` e `assets/` aparecem pelos vínculos existentes e não exigem nova cópia.

A resolução de dependências é reutilizada somente quando pubspec, lockfile, overrides, SDK identificado nas propriedades locais e cache de pacotes continuam válidos. Configuração ausente, inválida ou pacotes removidos provocam novo `pub get`. A execução usa `--no-pub` após essa preparação.

O Gradle usa cache de tarefas e paralelismo. O cache de configuração não é ativado automaticamente: depende da compatibilidade dos plugins Android/Flutter. O diretório padrão do Gradle é mantido para reaproveitar ferramentas e dependências já baixadas.

O console exibe `[tempo]` com a duração de cada processo. Compare o mesmo app, plataforma e modo em duas compilações consecutivas; a segunda deve aproveitar o trabalho anterior. Não há percentual de ganho garantido sem medir os builds reais.

## Verificação

Execute `dotnet run --project dashboard-csharp/tests/BuildPerformanceRegression` para validar invalidação do cache, recuperação de dependências e catálogo Android. Compile o dashboard com `dotnet build dashboard-csharp/src/FgaDashboard.App`.
