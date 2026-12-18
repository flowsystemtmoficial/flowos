# Ditado nos mapas mentais

O ícone de microfone permite ditar em português brasileiro no texto dos nós, tópicos/bullets, rótulos das conexões, quadros/temas e título ao renomear. A criação de mapa pelo TRI também tem microfone nas perguntas de texto. Toque para iniciar, permita o microfone e toque no botão de parada para encerrar. Revise o texto e use o salvamento normal do mapa.

O texto existente é preservado: a fala entra na posição do cursor ou após o trecho selecionado, sem apagar a seleção. Resultados parciais substituem somente a transcrição da sessão, sem acumular repetições. Uma edição manual encerra a escuta para impedir que novos resultados sobrescrevam a correção. Há apenas uma sessão de escuta por vez. Fechar/remover o campo, cancelar o diálogo ou colocar o aplicativo em segundo plano encerra a captura; resultados atrasados são ignorados, inclusive se a permissão ainda estava sendo concedida.

O componente usa `speech_to_text` 7.5.0 e o serviço do navegador/aparelho. Não chama Gemini, não envia áudio à VPS e não armazena gravações. O serviço de voz do dispositivo/navegador pode processar áudio online. A disponibilidade depende das configurações do aparelho, conexão e suporte do navegador. Falha de permissão, indisponibilidade e ausência de fala mantêm o texto e mostram uma orientação para continuar digitando.

## Celular

- Web: acessar por HTTPS (ou localhost no computador de desenvolvimento) em navegador com reconhecimento de voz; testar Chrome no Android ou Safari no iPhone. O componente verifica a disponibilidade no aparelho, sem prometer suporte universal de versões/PWAs/navegadores.
- Android nativo: declaração de `RECORD_AUDIO` e consulta a `android.speech.RecognitionService` no manifesto; a permissão só é solicitada ao tocar no botão. Bluetooth desativado na configuração do componente para não solicitar permissões adicionais.
- iOS nativo: descrições `NSMicrophoneUsageDescription` e `NSSpeechRecognitionUsageDescription` no Info.plist. Build e teste em iPhone físico requerem ambiente Apple e foram deixados para validação no dispositivo.
- Outros clientes nativos: esta primeira entrega retorna indisponibilidade e preserva a digitação, sem iniciar o plugin.

O ditado trabalha em trechos: pausa solicitada de cinco segundos e duração solicitada de até dois minutos. O sistema operacional pode encerrar antes; toque novamente para continuar. Não há reinício automático nem escuta permanente. Ao tocar em parar, aguarda-se por até dois segundos o resultado final do serviço; o texto já recebido permanece disponível.

Arquitetura reutilizável em `core/speech` e `core/widgets/dictation_button.dart`, com driver separado para testes sem microfone. Nove testes cobrem parciais, preservação/seleção, edição manual, permissão assíncrona, erros, exclusividade, ciclo de vida da interface no celular e encerramento quando o navegador não envia o evento final. O evento de parada aguarda até dois segundos para receber as últimas palavras; timers são cancelados para não encerrar uma sessão posterior. Compilação não substitui testar o áudio real nos aparelhos usados pelo usuário.

Após a atualização, reinicie a execução do Triforce pelo Dashboard. Na web publicada, publique a pasta web pelo fluxo existente. Para app nativo instalado, gere e instale uma nova versão: apenas atualizar os arquivos web não adiciona o plugin nativo ao APK.

Referência: [speech_to_text](https://pub.dev/packages/speech_to_text).
