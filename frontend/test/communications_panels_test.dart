import 'package:flow_os/fitflow/features/admin/communications/admin_whatsapp_access.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:flow_os/fitflow/features/admin/communications/connection_panel.dart';
import 'package:flow_os/fitflow/features/admin/communications/conversation_panel.dart';
import 'package:flow_os/fitflow/features/admin/communications/demo_panel.dart';
import 'package:flow_os/fitflow/features/admin/communications/communications_inbox.dart';
import 'package:flow_os/fitflow/features/admin/communications/conversation_message.dart';
import 'package:flow_os/fitflow/features/admin/communications/conversation_service.dart';

void main() {
  testWidgets('Etiqueta Saiu permanece visível sem indicar retorno atrasado', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ConversationService(
            conversation: {
              'id': 'departed-test',
              'departed': true,
              'serviceStatus': 'open',
              'followupDueAt': DateTime(2020).toIso8601String(),
            },
            busy: false,
            mutate: (_, __) async {},
          ),
        ),
      ),
    );
    expect(find.text('Saiu'), findsWidgets);
    expect(find.textContaining('Retorno atrasado'), findsNothing);
  });
  testWidgets('Mensagem enviada exibe horário efetivo com segundos', (
    tester,
  ) async {
    final queued = DateTime(2026, 10, 12, 9);
    final sent = DateTime(2026, 10, 12, 9, 2, 15);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ConversationMessage(
            message: {
              'id': 'sent-time',
              'direction': 'out',
              'status': 'delivered',
              'kind': 'text',
              'body': 'Lembrete',
              'createdAt': queued.toIso8601String(),
              'sentAt': sent.toIso8601String(),
            },
          ),
        ),
      ),
    );
    expect(find.text('09:02:15'), findsOneWidget);
    expect(find.text('09:00'), findsNothing);
  });
  testWidgets(
    'Trocar WhatsApp solicita nova sessão e exibe QR mesmo com configuração antiga conectada',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: ConnectionPanel(
                config: const {'state': 'open'},
                call: (method, path, args) async {
                  expect(args['replaceConnection'], true);
                  return {'state': 'close', 'code': 'replacement'};
                },
                onChanged: () async {},
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Trocar WhatsApp'));
      await tester.pump();
      expect(find.byType(QrImageView), findsOneWidget);
      expect(find.text('Aguardando conexão'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('Admin tem acesso por telefone sem formulário de código', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: AdminWhatsappAccess())),
    );
    expect(
      find.textContaining('sem código e sem prazo de expiração'),
      findsOneWidget,
    );
    expect(find.byType(FilledButton), findsNothing);
    expect(find.textContaining('Envie ADMIN'), findsOneWidget);
  });
  testWidgets(
    'Pedido de parada recebido atualiza a conversa aberta e bloqueia o campo',
    (tester) async {
      var stopped = false;
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(),
          home: ConversationPanel(
            conversation: const {
              'id': 'chat',
              'mode': 'automatic',
              'remoteJid': '5588999991234@s.whatsapp.net',
            },
            call: (_, path, _) async {
              if (path == 'communications:listMessages') return <dynamic>[];
              return {
                'mode': 'automatic',
                'optedOut': stopped,
                'serviceStatus': 'waiting_team',
                'serviceSummary': 'Interesse em Boxe à noite',
                'followupDueAt': '2030-01-01T12:00:00Z',
              };
            },
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Interesse em Boxe à noite'), findsOneWidget);
      expect(find.byType(TextField), findsOneWidget);
      stopped = true;
      await tester.pump(const Duration(seconds: 5));
      await tester.pump();
      expect(find.byType(TextField), findsNothing);
      expect(find.textContaining('Envios bloqueados'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
  );
  testWidgets(
    'Caixa de conversas filtra contatos e abre atendimento no desktop',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(),
          home: Scaffold(
            body: CommunicationsInbox(
              conversations: const [
                {
                  'id': 'a',
                  'mode': 'automatic',
                  'remoteJid': '5588999991234@s.whatsapp.net',
                  'lastBody': 'Olá',
                },
                {
                  'id': 'b',
                  'mode': 'human',
                  'remoteJid': '5588999995678@s.whatsapp.net',
                  'lastBody': 'Preciso de ajuda',
                },
              ],
              call: (_, _, _) async => <dynamic>[],
            ),
          ),
        ),
      );
      expect(find.text('Selecione uma conversa para atender.'), findsOneWidget);
      await tester.tap(find.text('Manuais'));
      await tester.pump();
      expect(find.text('5588999991234'), findsNothing);
      await tester.tap(find.text('5588999995678'));
      await tester.pump();
      expect(find.text('Digite uma mensagem'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
  testWidgets('Caixa de conversas abre conversa no celular sem transbordar', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        home: Scaffold(
          body: CommunicationsInbox(
            conversations: const [
              {
                'id': 'a',
                'mode': 'automatic',
                'remoteJid': '5588999991234@s.whatsapp.net',
              },
            ],
            call: (_, _, _) async => <dynamic>[],
          ),
        ),
      ),
    );
    await tester.tap(find.text('5588999991234'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Assumir conversa'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets('QR renovado substitui o código inicial e para ao conectar', (
    tester,
  ) async {
    var refreshes = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: ConnectionPanel(
              config: const {'state': 'disconnected'},
              call: (_, path, _) async {
                if (path == 'communications:connect') {
                  return {'code': 'initial'};
                }
                refreshes++;
                return refreshes == 1
                    ? {'code': 'renewed', 'state': 'connecting'}
                    : {'state': 'open'};
              },
              onChanged: () async {},
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Conectar / atualizar QR Code'));
    await tester.pump();
    final initialQr = tester.widget<QrImageView>(find.byType(QrImageView));
    await tester.pump(const Duration(seconds: 5));
    await tester.pump();
    expect(
      tester.widget<QrImageView>(find.byType(QrImageView)),
      isNot(same(initialQr)),
    );
    expect(refreshes, 1);
    await tester.pump(const Duration(seconds: 5));
    await tester.pump();
    expect(find.byType(QrImageView), findsNothing);
    await tester.pump(const Duration(seconds: 10));
    expect(refreshes, 2);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets(
    'Falha no envio preserva resposta para o administrador corrigir',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(),
          home: ConversationPanel(
            conversation: {
              'id': 'chat',
              'mode': 'human',
              'remoteJid': '5588999991234@s.whatsapp.net',
            },
            call: (method, path, args) async {
              if (path == 'communications:listMessages') return <dynamic>[];
              throw StateError('Contato pediu para parar.');
            },
          ),
        ),
      );
      await tester.pump();
      await tester.enterText(
        find.byType(TextField),
        'Vou conferir seu pedido.',
      );
      await tester.tap(find.byIcon(Icons.send));
      await tester.pump();
      expect(find.textContaining('Contato pediu para parar.'), findsOneWidget);
      expect(find.text('Vou conferir seu pedido.'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('Contato que saiu não apresenta campo de envio', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: ConversationPanel(
          conversation: {
            'id': 'chat',
            'mode': 'human',
            'remoteJid': '5588999991234@s.whatsapp.net',
            'optedOut': true,
          },
          call: (_, _, _) async => <dynamic>[],
        ),
      ),
    );
    await tester.pump();
    expect(find.byIcon(Icons.send), findsNothing);
    expect(find.textContaining('Envios bloqueados'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'Laboratório não oferece entrada de conversa real e mostra falha de cota',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DemoPanel(
              call: (_, _, _) async {
                throw StateError('Cota esgotada.');
              },
            ),
          ),
        ),
      );
      expect(find.byType(TextField), findsNothing);
      await tester.tap(find.text('Testar Gemini'));
      await tester.pump();
      expect(find.textContaining('Cota esgotada.'), findsOneWidget);
    },
  );

  testWidgets(
    'Configuração cabe em tela pequena sem habilitar atendimento ao salvar',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      Map<String, dynamic>? saved;
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(),
          home: Scaffold(
            body: SingleChildScrollView(
              child: ConnectionPanel(
                config: {
                  'state': 'disconnected',
                  'enabled': false,
                  'billingEnabled': false,
                  'publicInfo': {},
                },
                call: (_, _, args) async {
                  saved = args;
                  return {};
                },
                onChanged: () async {},
              ),
            ),
          ),
        ),
      );
      await tester.ensureVisible(
        find.widgetWithText(SwitchListTile, 'Lembretes de mensalidade'),
      );
      await tester.tap(
        find.widgetWithText(SwitchListTile, 'Lembretes de mensalidade'),
      );
      await tester.pump();
      expect(saved!.containsKey('enabled'), false);
      expect(saved!['billingEnabled'], true);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Atualização sem mudanças preserva balões; confirmação de entrega atualiza',
    (tester) async {
      var status = 'sent';
      await tester.pumpWidget(
        MaterialApp(
          home: ConversationPanel(
            conversation: const {
              'id': 'stable',
              'mode': 'automatic',
              'remoteJid': '5588999991234@s.whatsapp.net',
            },
            call: (_, path, _) async => path == 'communications:listMessages'
                ? [
                    {
                      'id': 'message',
                      'direction': 'out',
                      'kind': 'text',
                      'body': 'Mensagem estável',
                      'status': status,
                      'createdAt': '2030-01-01T12:00:00Z',
                    },
                  ]
                : {'mode': 'automatic', 'serviceStatus': 'open'},
          ),
        ),
      );
      await tester.pump();
      final before = tester.widget<SelectableText>(find.byType(SelectableText));
      await tester.pump(const Duration(seconds: 5));
      await tester.pump();
      expect(
        identical(
          before,
          tester.widget<SelectableText>(find.byType(SelectableText)),
        ),
        true,
      );
      status = 'read';
      await tester.pump(const Duration(seconds: 5));
      await tester.pump();
      expect(find.byIcon(Icons.done_all), findsOneWidget);
      expect(find.byType(ExpansionTile), findsOneWidget);
      expect(find.text('Ficar responsável'), findsNothing);
      await tester.tap(find.byType(ExpansionTile));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Ficar responsável'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
  );
  testWidgets('Conversa oculta por outra tela suspende consultas periódicas', (
    tester,
  ) async {
    final navigator = GlobalKey<NavigatorState>();
    var queries = 0;
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: navigator,
        home: ConversationPanel(
          conversation: const {
            'id': 'hidden',
            'mode': 'automatic',
            'remoteJid': '5588999991234@s.whatsapp.net',
          },
          call: (_, path, _) async {
            queries++;
            return path == 'communications:listMessages'
                ? <dynamic>[]
                : {'mode': 'automatic'};
          },
        ),
      ),
    );
    await tester.pump();
    navigator.currentState!.push(
      MaterialPageRoute<void>(
        builder: (_) => const Scaffold(body: Text('Outra tela')),
      ),
    );
    await tester.pumpAndSettle();
    final initial = queries;
    await tester.pump(const Duration(seconds: 10));
    expect(queries, initial);
    navigator.currentState!.pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(seconds: 5));
    await tester.pump();
    expect(queries, greaterThan(initial));
    await tester.pumpWidget(const SizedBox());
  });
}
