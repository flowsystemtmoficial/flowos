import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/widgets/flow_header.dart';
import '../../../core/config/app_config.dart';
import '../../../core/network/convex_client.dart';

class AboutAppScreen extends ConsumerStatefulWidget {
  const AboutAppScreen({Key? key}) : super(key: key);

  @override
  ConsumerState<AboutAppScreen> createState() => _AboutAppScreenState();
}

class _AboutAppScreenState extends ConsumerState<AboutAppScreen> {
  void _showAdminPinDialog() {
    final pinController = TextEditingController();
    bool error = false;

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              backgroundColor: const Color(0xFF1F2833),
              title: const Text(
                'Acesso Restrito',
                style: TextStyle(color: Colors.white),
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Digite a senha de 4 dígitos para acessar as informações do banco de dados.',
                    style: TextStyle(color: Colors.white70),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: pinController,
                    keyboardType: TextInputType.number,
                    obscureText: true,
                    maxLength: 4,
                    style: const TextStyle(color: Colors.white, fontSize: 24, letterSpacing: 8),
                    textAlign: TextAlign.center,
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: Colors.black26,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide.none,
                      ),
                      counterText: '',
                      errorText: error ? 'Senha incorreta' : null,
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancelar', style: TextStyle(color: Colors.white54)),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF007788), // accentColor do FlowTheme
                  ),
                  onPressed: () {
                    if (pinController.text == '1234') {
                      Navigator.pop(context); // Fechar dialog de PIN
                      _showDatabaseInfoDialog(); // Mostrar info real
                    } else {
                      setDialogState(() {
                        error = true;
                      });
                      pinController.clear();
                    }
                  },
                  child: const Text('Acessar', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _showDatabaseInfoDialog() {
    final config = ref.read(appConfigProvider);
    final convexUrl = ref.read(convexUrlProvider);

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: const Color(0xFF1F2833),
          title: Row(
            children: [
              const Icon(Icons.security, color: Color(0xFF007788)),
              const SizedBox(width: 8),
              const Text('Info. do Sistema', style: TextStyle(color: Colors.white)),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildInfoRow('Ecosistema (Flavor):', config.flavor.toString()),
              const SizedBox(height: 8),
              _buildInfoRow('URL do Banco de Dados (Convex):', convexUrl),
              const SizedBox(height: 16),
              const Text(
                'Atenção: Estas informações são apenas para diagnóstico de ambiente.',
                style: TextStyle(color: Colors.amber, fontSize: 12),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Fechar', style: TextStyle(color: Color(0xFF007788))),
            ),
          ],
        );
      },
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.bold)),
        const SizedBox(height: 4),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.black26,
            borderRadius: BorderRadius.circular(4),
          ),
          child: Text(value, style: const TextStyle(color: Colors.white, fontSize: 14)),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final primaryColor = ref.watch(appConfigProvider).primaryColor;

    return Scaffold(
      backgroundColor: const Color(0xFF0B0C10), // scaffoldBgColor
      extendBodyBehindAppBar: true,
      appBar: const FlowHeader(
        title: 'Sobre o App',
        icon: Icons.info_outline,
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 40),
              Center(
                child: Icon(Icons.shield, size: 80, color: primaryColor),
              ),
              const SizedBox(height: 24),
              const Text(
                'Guardian Tracker',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.5,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Versão 1.0.0 (Build 42)',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white54,
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 32),
              const Text(
                'O Guardian Tracker faz parte do ecossistema FlowOS. Ele permite o rastreamento em tempo real de frotas e veículos particulares com alta precisão e comandos remotos.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: 16,
                  height: 1.5,
                ),
              ),
              const Spacer(),
              const Divider(color: Colors.white24),
              TextButton.icon(
                onPressed: _showAdminPinDialog,
                icon: const Icon(Icons.admin_panel_settings, color: Colors.white54),
                label: const Text(
                  'Área Restrita',
                  style: TextStyle(color: Colors.white54),
                ),
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }
}
