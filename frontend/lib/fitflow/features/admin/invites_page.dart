import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/auth/auth_provider.dart';
import '../../core/auth/fitflow_localization.dart';
import 'package:go_router/go_router.dart';

class InvitesPage extends ConsumerStatefulWidget {
  const InvitesPage({super.key});

  @override
  ConsumerState<InvitesPage> createState() => _InvitesPageState();
}

class _InvitesPageState extends ConsumerState<InvitesPage> with SingleTickerProviderStateMixin {
  late TabController _tabController;

  bool _isLoading = true;
  List<dynamic> _invites = [];
  Map<String, dynamic>? _ctInfo;
  String? _error;

  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  bool _isGenerating = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _nameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;

      if (token == null) throw Exception('Token não encontrado.');

      // Get CT info
      final ctData = await client.query('cts:getMyCT', {
        'token': token,
      });

      // Get individual invites
      final invitesData = await client.query('studentInvites:listByCT', {
        'token': token,
      });

      setState(() {
        _ctInfo = ctData;
        _invites = invitesData ?? [];
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _error = e.toString().replaceAll('Exception: ', '');
        _isLoading = false;
      });
    }
  }

  Future<void> _generateInvite() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isGenerating = true);

    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;

      if (token == null) throw Exception('Token não encontrado.');

      final result = await client.mutation('studentInvites:createInvite', {
        'token': token,
        'studentName': _nameController.text.trim(),
        'studentPhone': _phoneController.text.trim().isEmpty ? null : _phoneController.text.trim(),
      });

      final inviteToken = result['inviteToken'];
      final subdomain = _ctInfo?['subdomain'] ?? 'ct';
      final inviteUrl = 'https://$subdomain.fightflowtm.com.br/cadastro?invite=$inviteToken';

      _nameController.clear();
      _phoneController.clear();

      await _loadData();

      if (mounted) {
        _showInviteGeneratedDialog(inviteUrl);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao gerar convite: $e')),
        );
      }
    } finally {
      setState(() => _isGenerating = false);
    }
  }

  Future<void> _deleteInvite(String inviteId) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF16162A),
        title: const Text('Excluir Convite', style: TextStyle(color: Colors.white)),
        content: const Text('Deseja realmente excluir este convite?', style: TextStyle(color: Colors.white70)),
        actions: [
          TextButton(
            onPressed: () => context.pop(false),
            child: const Text('Cancelar', style: TextStyle(color: Colors.white54)),
          ),
          ElevatedButton(
            onPressed: () => context.pop(true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Excluir', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    setState(() => _isLoading = true);

    try {
      if (!mounted) return;
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;

      if (token == null) throw Exception('Token não encontrado.');

      await client.mutation('studentInvites:deleteInvite', {
        'token': token,
        'id': inviteId,
      });

      await _loadData();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao excluir convite: $e')),
        );
      }
      setState(() => _isLoading = false);
    }
  }

  Future<void> _regeneratePublicInvite() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF16162A),
        title: const Text('Redefinir Token Público', style: TextStyle(color: Colors.white)),
        content: const Text('Atenção: Ao redefinir, todos os links de matrículas públicos compartilhados anteriormente deixarão de funcionar. Deseja continuar?', style: TextStyle(color: Colors.white70)),
        actions: [
          TextButton(
            onPressed: () => context.pop(false),
            child: const Text('Cancelar', style: TextStyle(color: Colors.white54)),
          ),
          ElevatedButton(
            onPressed: () => context.pop(true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Redefinir', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    setState(() => _isLoading = true);

    try {
      if (!mounted) return;
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;

      if (token == null) throw Exception('Token não encontrado.');

      await client.mutation('cts:generatePublicInviteToken', {
        'token': token,
      });

      await _loadData();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao redefinir token: $e')),
        );
      }
      setState(() => _isLoading = false);
    }
  }

  void _showInviteGeneratedDialog(String url) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF16162A),
        title: const Text('Convite Criado!', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Copie o link ou a mensagem abaixo para enviar ao aluno no WhatsApp:', style: TextStyle(color: Colors.white70, fontSize: 13)),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF0F0F1E),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                url,
                style: const TextStyle(color: Colors.greenAccent, fontSize: 12, fontFamily: 'monospace'),
              ),
            ),
          ],
        ),
        actions: [
          TextButton.icon(
            icon: const Icon(Icons.copy, color: Colors.greenAccent, size: 18),
            label: const Text('Copiar Link', style: TextStyle(color: Colors.greenAccent)),
            onPressed: () {
              Clipboard.setData(ClipboardData(text: url));
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Link de matrícula copiado!')),
              );
            },
          ),
          TextButton.icon(
            icon: const Icon(Icons.chat_bubble_outline, color: Color(0xFFFF6D00), size: 18),
            label: const Text('Mensagem Pronta', style: TextStyle(color: Color(0xFFFF6D00))),
            onPressed: () {
              Clipboard.setData(ClipboardData(text: 'Olá! Finalize sua matrícula no CT clicando no link: $url'));
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Texto de convite completo copiado!')),
              );
            },
          ),
          TextButton(
            onPressed: () => context.pop(),
            child: const Text('OK', style: TextStyle(color: Colors.white54)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F0F1E),
      appBar: AppBar(
        backgroundColor: const Color(0xFF16162A),
        title: const Text('Matrículas & Convites', style: TextStyle(fontWeight: FontWeight.bold)),
        elevation: 0,
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: const Color(0xFFFF6D00),
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white54,
          tabs: const [
            Tab(text: 'Convites Individuais'),
            Tab(text: 'Link Público'),
          ],
        ),
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(
                valueColor: AlwaysStoppedAnimation<Color>(Color(0xFFFF6D00)),
              ),
            )
          : _error != null
              ? Center(child: Text(_error!, style: const TextStyle(color: Colors.redAccent)))
              : TabBarView(
                  controller: _tabController,
                  children: [
                    _buildIndividualInvitesTab(),
                    _buildPublicLinkTab(),
                  ],
                ),
    );
  }

  Widget _buildIndividualInvitesTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Generate form
          Card(
            color: const Color(0xFF16162A),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text('GERAR NOVO CONVITE', style: TextStyle(color: Colors.white70, fontWeight: FontWeight.bold, fontSize: 13)),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _nameController,
                      style: const TextStyle(color: Colors.white, fontSize: 13),
                      decoration: _inputDecoration('Nome do Aluno', Icons.person_outline),
                      validator: (v) => v == null || v.trim().isEmpty ? 'Informe o nome do aluno' : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _phoneController,
                      style: const TextStyle(color: Colors.white, fontSize: 13),
                      keyboardType: TextInputType.phone,
                      decoration: _inputDecoration('WhatsApp (Opcional)', Icons.phone_android),
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: _isGenerating ? null : _generateInvite,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFFF6D00),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      child: _isGenerating
                          ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          : const Text('Gerar Convite de Matrícula', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 24),

          // Invites List
          const Text('CONVITES PENDENTES', style: TextStyle(color: Colors.white54, fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 1.2)),
          const SizedBox(height: 12),
          if (_invites.isEmpty)
            const Center(child: Padding(
              padding: EdgeInsets.all(32.0),
              child: Text('Nenhum convite pendente.', style: TextStyle(color: Colors.white30)),
            ))
          else
            ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _invites.length,
              itemBuilder: (context, index) {
                final invite = _invites[index];
                final name = invite['studentName'] ?? 'Aluno';
                final phone = invite['studentPhone'] ?? 'Sem telefone';
                final inviteToken = invite['token'] ?? '';
                final status = invite['status'] ?? 'pending';
                final subdomain = _ctInfo?['subdomain'] ?? 'ct';
                final inviteUrl = 'https://$subdomain.fightflowtm.com.br/cadastro?invite=$inviteToken';

                return Card(
                  color: const Color(0xFF16162A),
                  margin: const EdgeInsets.only(bottom: 12),
                  child: Material(color: Colors.transparent, child: ListTile(
                    title: Text(name, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                    subtitle: Text('WhatsApp: $phone\nStatus: ${status.toString().toUpperCase()}', style: const TextStyle(color: Colors.white54, fontSize: 11)),
                    isThreeLine: true,
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.copy, color: Colors.greenAccent, size: 20),
                          tooltip: 'Copiar mensagem',
                          onPressed: () {
                            Clipboard.setData(ClipboardData(text: 'Olá! Finalize sua matrícula no CT clicando no link: $inviteUrl'));
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Texto de convite copiado!')),
                            );
                          },
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete_outline, color: Colors.redAccent, size: 20),
                          tooltip: 'Excluir convite',
                          onPressed: () => _deleteInvite(invite['_id']),
                        ),
                      ],
                    ),
                  )),
                );
              },
            ),
        ],
      ),
    );
  }

  Widget _buildPublicLinkTab() {
    final loc = ref.watch(fitflowLocalizationProvider);
    final subdomain = _ctInfo?['subdomain'] ?? '';
    final publicToken = _ctInfo?['publicInviteToken'] ?? '';
    final publicUrl = 'https://$subdomain.fightflowtm.com.br/cadastro?invite=$publicToken';

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Card(
            color: const Color(0xFF16162A),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: Padding(
              padding: const EdgeInsets.all(20.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Icon(Icons.public, size: 48, color: Colors.blueAccent),
                  const SizedBox(height: 16),
                  Text(
                    'Link de Auto-Matrícula do ${loc.academyOrCtAbbr}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Este é o link público de matrículas da sua ${loc.academyOrCt.toLowerCase()}. Qualquer aluno que acessar este link poderá selecionar o plano, categoria e preencher os dados de cadastro sozinho.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white54, fontSize: 13),
                  ),
                  const SizedBox(height: 24),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0F0F1E),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      publicUrl,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.greenAccent, fontSize: 12, fontFamily: 'monospace'),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      ElevatedButton.icon(
                        onPressed: () {
                          Clipboard.setData(ClipboardData(text: publicUrl));
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Link público copiado!')),
                          );
                        },
                        icon: const Icon(Icons.copy, size: 18),
                        label: const Text('Copiar Link'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white10,
                          foregroundColor: Colors.white,
                        ),
                      ),
                      ElevatedButton.icon(
                        onPressed: () {
                          Clipboard.setData(ClipboardData(text: 'Matricule-se na nossa ${loc.academyOrCt.toLowerCase()} acessando o link: $publicUrl'));
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Texto de auto-matrícula copiado!')),
                          );
                        },
                        icon: const Icon(Icons.chat_bubble_outline, size: 18),
                        label: const Text('Copiar Texto'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFFF6D00),
                          foregroundColor: Colors.white,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 32),
                  const Divider(color: Colors.white10),
                  const SizedBox(height: 16),
                  TextButton.icon(
                    onPressed: _regeneratePublicInvite,
                    icon: const Icon(Icons.refresh, color: Colors.redAccent, size: 18),
                    label: const Text('Redefinir Link Público', style: TextStyle(color: Colors.redAccent, fontSize: 13)),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  InputDecoration _inputDecoration(String label, IconData icon) {
    return InputDecoration(
      prefixIcon: Icon(icon, size: 18),
      labelText: label,
    );
  }
}
