import 'dart:async';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'connection_panel.dart' show CommunicationsCall;

class InstagramConnectionPanel extends StatefulWidget {
  final CommunicationsCall call;
  const InstagramConnectionPanel({super.key, required this.call});
  @override
  State<InstagramConnectionPanel> createState() =>
      _InstagramConnectionPanelState();
}

class _InstagramConnectionPanelState extends State<InstagramConnectionPanel> {
  Map<String, dynamic> config = {};
  Timer? timer;
  bool loading = true, busy = false, refreshing = false;
  String? error, authorizationUrl;
  @override
  void initState() {
    super.initState();
    load();
    timer = Timer.periodic(const Duration(seconds: 10), (_) {
      if (mounted &&
          TickerMode.valuesOf(context).enabled &&
          ModalRoute.of(context)?.isCurrent != false) {
        load();
      }
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  Future<void> load() async {
    if (refreshing) return;
    refreshing = true;
    try {
      final result = await widget.call(
        'query',
        'communications:getInstagramConfig',
        {},
      );
      if (result is! Map) {
        throw Exception('Entre novamente para consultar o Instagram.');
      }
      if (mounted) {
        setState(() {
          config = Map<String, dynamic>.from(result);
          loading = false;
          error = null;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          loading = false;
          error = e.toString();
        });
      }
    } finally {
      refreshing = false;
    }
  }

  Future<void> run(Future<void> Function() operation) async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await operation();
      await load();
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> connect() async {
    final result = await widget.call(
      'action',
      'communications:connectInstagram',
      {},
    );
    final uri = Uri.tryParse('${result['url']}');
    if (uri == null ||
        uri.scheme != 'https' ||
        uri.host != 'www.instagram.com' ||
        uri.path != '/oauth/authorize') {
      throw Exception('Link de conexão indisponível.');
    }
    if (mounted) setState(() => authorizationUrl = uri.toString());
  }

  Future<void> openAuthorization() async {
    if (!await launchUrl(
      Uri.parse(authorizationUrl!),
      mode: LaunchMode.externalApplication,
      webOnlyWindowName: '_blank',
    )) {
      throw Exception('Não foi possível abrir a autorização do Instagram.');
    }
  }

  Future<void> disconnect() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Desconectar Instagram?'),
        content: const Text(
          'O histórico será preservado. As respostas automáticas serão interrompidas.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Voltar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Desconectar'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await run(
        () => widget.call('mutation', 'communications:disconnectInstagram', {}),
      );
    }
  }

  Future<void> purge() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Excluir dados do Instagram?'),
        content: const Text(
          'Isso apaga o histórico e desconecta somente o Instagram deste CT. As mensagens na Meta continuam na sua conta.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Voltar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Excluir dados'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await run(
        () => widget.call('mutation', 'communications:purgeInstagramData', {
          'confirmed': true,
        }),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final connected = config['connected'] == true,
        ready = config['configured'] == true;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: .035),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFFE879F9).withValues(alpha: .25),
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Row(
              children: [
                Icon(Icons.camera_alt_outlined, color: Color(0xFFE879F9)),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Instagram · atendimento por DM',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (loading)
              const LinearProgressIndicator()
            else
              Text(
                connected
                    ? 'Conectado: @${config['username']}'
                    : ready
                    ? 'Conecte sua conta profissional do Instagram.'
                    : 'O aplicativo da Meta ainda precisa ser configurado no servidor.',
              ),
            if (error != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  error!,
                  style: const TextStyle(color: Colors.orangeAccent),
                ),
              ),
            if (config['lastError'] != null)
              Text(
                '${config['lastError']}',
                style: const TextStyle(color: Colors.orangeAccent),
              ),
            const SizedBox(height: 10),
            Text(
              'Respostas por regras com horários, planos e aplicativo do CT. A IA real permanece desativada. As respostas dependem da janela de atendimento do Instagram.',
              style: TextStyle(
                fontSize: 12,
                color: Colors.white.withValues(alpha: .65),
              ),
            ),
            if (connected)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Atendimento automático nas DMs'),
                value: config['enabled'] == true,
                onChanged: busy
                    ? null
                    : (value) => run(
                        () => widget.call(
                          'mutation',
                          'communications:updateInstagramConfig',
                          {'enabled': value},
                        ),
                      ),
              ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  onPressed: busy || !ready ? null : () => run(connect),
                  icon: const Icon(Icons.link),
                  label: Text(
                    connected ? 'Reconectar Instagram' : 'Conectar Instagram',
                  ),
                ),
                if (authorizationUrl != null)
                  OutlinedButton(
                    onPressed: busy ? null : () => run(openAuthorization),
                    child: const Text('Abrir autorização do Instagram'),
                  ),
                if (config['hasHistory'] == true)
                  TextButton(
                    onPressed: busy ? null : purge,
                    child: const Text('Excluir dados do Instagram'),
                  ),
                if (connected)
                  TextButton(
                    onPressed: busy ? null : disconnect,
                    child: const Text('Desconectar'),
                  ),
              ],
            ),
            const ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: Text('Como preparar o aplicativo da Meta'),
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    '1. Tenha uma conta Instagram profissional: Empresa ou Criador.\n2. Crie um aplicativo no Meta for Developers e configure a API com Instagram Login.\n3. Cadastre o endereço de retorno e o webhook mostrados abaixo.\n4. Configure as credenciais no servidor, sem enviá-las pelo chat.\n5. Solicite as permissões de mensagens e conclua a revisão exigida pela Meta para o seu uso.\n6. Autorize sua conta e ative o atendimento. Faça o primeiro teste com perfis autorizados no aplicativo.\n\nO histórico começa com os eventos recebidos após a conexão; este conector não importa conversas antigas nem envia cobranças automáticas por DM.',
                    style: TextStyle(fontSize: 13),
                  ),
                ),
              ],
            ),
            if (config['callbackUrl'] != null)
              SelectableText(
                'Retorno do login: ${config['callbackUrl']}',
                style: const TextStyle(fontSize: 12),
              ),
            if (config['webhookUrl'] != null)
              SelectableText(
                'Webhook: ${config['webhookUrl']}',
                style: const TextStyle(fontSize: 12),
              ),
          ],
        ),
      ),
    );
  }
}
