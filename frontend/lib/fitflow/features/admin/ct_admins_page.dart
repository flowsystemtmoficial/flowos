import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/auth/auth_provider.dart';
import '../../core/widgets/animated_background.dart';
import 'package:go_router/go_router.dart';

class CtAdminsPage extends ConsumerStatefulWidget {
  const CtAdminsPage({super.key});

  @override
  ConsumerState<CtAdminsPage> createState() => _CtAdminsPageState();
}

class _CtAdminsPageState extends ConsumerState<CtAdminsPage>
    with SingleTickerProviderStateMixin {
  bool _isLoading = true;
  String? _error;
  List<dynamic> _admins = [];
  List<dynamic> _pendingInvitations = [];
  String? _currentUserId;

  late final AnimationController _animationController;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );
    _loadData();
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;
      _currentUserId = authProvider.currentUser?['_id'] ?? authProvider.currentUser?['id'];

      if (token == null) throw Exception('Sessão expirada. Faça login novamente.');

      final result = await client.query('ctAdmins:list', {'token': token});

      if (mounted && result != null && result is Map) {
        setState(() {
          _admins = List<dynamic>.from(result['admins'] ?? []);
          _pendingInvitations = List<dynamic>.from(result['pendingInvitations'] ?? []);
          _isLoading = false;
        });
        _animationController.forward(from: 0.0);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString().replaceAll('Exception: ', '');
          _isLoading = false;
        });
      }
    }
  }

  void _showInviteAdminDialog() {
    final emailController = TextEditingController();
    final phoneController = TextEditingController();
    final formKey = GlobalKey<FormState>();
    bool isSubmitting = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.7),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                child: Container(
                  decoration: BoxDecoration(
                    color: const Color(0xFF141414).withValues(alpha: 0.95),
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.08),
                      width: 1.0,
                    ),
                  ),
                  padding: EdgeInsets.fromLTRB(
                    24,
                    16,
                    24,
                    MediaQuery.of(context).viewInsets.bottom + 32,
                  ),
                  child: Form(
                    key: formKey,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Center(
                          child: Container(
                            width: 40,
                            height: 4,
                            margin: const EdgeInsets.only(bottom: 24),
                            decoration: BoxDecoration(
                              color: Colors.white24,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ),
                        const Row(
                          children: [
                            Icon(Icons.mail_outline, color: Color(0xFFFF6D00), size: 24),
                            SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                'Convidar Novo Administrador',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Envie um convite de acesso administrativo por e-mail.',
                          style: TextStyle(color: Colors.white54, fontSize: 13),
                        ),
                        const SizedBox(height: 24),
                        TextFormField(
                          controller: emailController,
                          keyboardType: TextInputType.emailAddress,
                          style: const TextStyle(color: Colors.white, fontSize: 14),
                          decoration: _inputDecoration('E-mail do Administrador', Icons.email_outlined),
                          validator: (v) {
                            if (v == null || v.trim().isEmpty) return 'Informe o e-mail';
                            if (!v.contains('@') || !v.contains('.')) return 'E-mail inválido';
                            return null;
                          },
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: phoneController,
                          keyboardType: TextInputType.phone,
                          style: const TextStyle(color: Colors.white, fontSize: 14),
                          decoration: _inputDecoration('WhatsApp / Telefone (opcional)', Icons.phone_outlined),
                        ),
                        const SizedBox(height: 28),
                        ElevatedButton(
                          onPressed: isSubmitting
                              ? null
                              : () async {
                                  if (!formKey.currentState!.validate()) return;
                                  setModalState(() => isSubmitting = true);
                                  try {
                                    final authProvider = ref.read(authNotifierProvider.notifier);
                                    final token = await authProvider.authService.getToken();
                                    final client = authProvider.authService.client;
                                    if (token == null) throw Exception('Sessão expirada.');

                                    await client.mutation('ctAdmins:invite', {
                                      'token': token,
                                      'email': emailController.text.trim(),
                                      if (phoneController.text.trim().isNotEmpty)
                                        'phone': phoneController.text.trim(),
                                    });

                                    if (context.mounted) context.pop();
                                    _showSnackBar('Convite enviado com sucesso!', Colors.green);
                                    await _loadData();
                                  } catch (e) {
                                    setModalState(() => isSubmitting = false);
                                    _showSnackBar('Erro: ${e.toString().replaceAll('Exception: ', '')}', Colors.redAccent);
                                  }
                                },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFFFF6D00),
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                          ),
                          child: isSubmitting
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(strokeWidth: 2, valueColor: AlwaysStoppedAnimation(Colors.white)),
                                )
                              : const Text('Enviar Convite', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15)),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _showPromoteMemberDialog() async {
    List<dynamic> promotable = [];
    bool loadingPromotable = true;
    String? fetchError;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.7),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            if (loadingPromotable) {
              // Fetch promotable list once
              () async {
                try {
                  final authProvider = ref.read(authNotifierProvider.notifier);
                  final token = await authProvider.authService.getToken();
                  final client = authProvider.authService.client;
                  if (token == null) throw Exception('Sessão expirada.');

                  final result = await client.query('ctAdmins:listPromotableUsers', {'token': token});
                  setModalState(() {
                    promotable = List<dynamic>.from(result ?? []);
                    loadingPromotable = false;
                  });
                } catch (e) {
                  setModalState(() {
                    fetchError = e.toString().replaceAll('Exception: ', '');
                    loadingPromotable = false;
                  });
                }
              }();
            }

            return DraggableScrollableSheet(
              initialChildSize: 0.7,
              minChildSize: 0.4,
              maxChildSize: 0.9,
              expand: false,
              builder: (context, scrollController) {
                return ClipRRect(
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                    child: Container(
                      decoration: BoxDecoration(
                        color: const Color(0xFF141414).withValues(alpha: 0.95),
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.08),
                          width: 1.0,
                        ),
                      ),
                      padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Center(
                            child: Container(
                              width: 40,
                              height: 4,
                              margin: const EdgeInsets.only(bottom: 20),
                              decoration: BoxDecoration(
                                color: Colors.white24,
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                          ),
                          const Row(
                            children: [
                              Icon(Icons.person_add_alt_1_outlined, color: Colors.blueAccent, size: 24),
                              SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  'Promover Membro a Admin',
                                  style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'Selecione um instrutor ou usuário cadastrado na academia para conceder acesso de administrador.',
                            style: TextStyle(color: Colors.white54, fontSize: 12),
                          ),
                          const SizedBox(height: 16),
                          Expanded(
                            child: loadingPromotable
                                ? const Center(child: CircularProgressIndicator(valueColor: AlwaysStoppedAnimation(Color(0xFFFF6D00))))
                                : fetchError != null
                                    ? Center(child: Text(fetchError!, style: const TextStyle(color: Colors.redAccent)))
                                    : promotable.isEmpty
                                        ? const Center(
                                            child: Text(
                                              'Nenhum usuário disponível para promoção no momento.',
                                              style: TextStyle(color: Colors.white38),
                                              textAlign: TextAlign.center,
                                            ),
                                          )
                                        : ListView.separated(
                                            controller: scrollController,
                                            itemCount: promotable.length,
                                            separatorBuilder: (_, _) => Divider(color: Colors.white.withValues(alpha: 0.05)),
                                            itemBuilder: (context, index) {
                                              final user = promotable[index];
                                              final name = user['name'] ?? 'Sem nome';
                                              final email = user['email'] ?? '—';
                                              final isInstructor = user['hasInstructorRecord'] == true || user['role'] == 'instructor';

                                              return Material(color: Colors.transparent, child: ListTile(
                                                contentPadding: EdgeInsets.zero,
                                                leading: CircleAvatar(
                                                  backgroundColor: Colors.white.withValues(alpha: 0.08),
                                                  child: Text(
                                                    name.isNotEmpty ? name[0].toUpperCase() : '?',
                                                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                                                  ),
                                                ),
                                                title: Text(name, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14)),
                                                subtitle: Text(
                                                  '$email • ${isInstructor ? "Instrutor" : "Usuário"}',
                                                  style: const TextStyle(color: Colors.white54, fontSize: 12),
                                                ),
                                                trailing: ElevatedButton(
                                                  onPressed: () async {
                                                    await _promoteUser(user['_id']);
                                                    if (context.mounted) context.pop();
                                                  },
                                                  style: ElevatedButton.styleFrom(
                                                    backgroundColor: Colors.blueAccent.withValues(alpha: 0.2),
                                                    foregroundColor: Colors.blueAccent,
                                                    side: BorderSide(color: Colors.blueAccent.withValues(alpha: 0.4)),
                                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                                  ),
                                                  child: const Text('Promover', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                                                ),
                                              ));
                                            },
                                          ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            );
          },
        );
      },
    );
  }

  Future<void> _promoteUser(String userId) async {
    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;
      if (token == null) throw Exception('Sessão expirada.');

      await client.mutation('ctAdmins:promote', {
        'token': token,
        'userId': userId,
      });

      _showSnackBar('Usuário promovido a administrador!', Colors.green);
      await _loadData();
    } catch (e) {
      _showSnackBar('Erro ao promover: ${e.toString().replaceAll('Exception: ', '')}', Colors.redAccent);
    }
  }

  Future<void> _resendInvitation(String invitationId) async {
    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;
      if (token == null) throw Exception('Sessão expirada.');

      await client.mutation('ctAdmins:resendInvitation', {
        'token': token,
        'invitationId': invitationId,
      });

      _showSnackBar('Convite reenviado com sucesso!', Colors.green);
      await _loadData();
    } catch (e) {
      _showSnackBar('Erro ao reenviar: ${e.toString().replaceAll('Exception: ', '')}', Colors.redAccent);
    }
  }

  Future<void> _revokeInvitation(String invitationId) async {
    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;
      if (token == null) throw Exception('Sessão expirada.');

      await client.mutation('ctAdmins:revokeInvitation', {
        'token': token,
        'invitationId': invitationId,
      });

      _showSnackBar('Convite revogado com sucesso.', Colors.orangeAccent);
      await _loadData();
    } catch (e) {
      _showSnackBar('Erro ao revogar: ${e.toString().replaceAll('Exception: ', '')}', Colors.redAccent);
    }
  }

  void _confirmRemoveAdmin(dynamic adminUser) {
    final name = adminUser['name'] ?? adminUser['email'] ?? 'Administrador';
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF121212),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
        ),
        title: const Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: Colors.redAccent),
            SizedBox(width: 8),
            Text('Remover Admin', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          ],
        ),
        content: Text(
          'Tem certeza que deseja remover as permissões de administrador de "$name"?',
          style: const TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => context.pop(),
            child: const Text('Cancelar', style: TextStyle(color: Colors.white54)),
          ),
          ElevatedButton(
            onPressed: () async {
              context.pop();
              await _removeAdmin(adminUser['_id']);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            child: const Text('Remover', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  Future<void> _removeAdmin(String userId) async {
    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;
      if (token == null) throw Exception('Sessão expirada.');

      await client.mutation('ctAdmins:remove', {
        'token': token,
        'userId': userId,
      });

      _showSnackBar('Acesso de administrador removido.', Colors.green);
      await _loadData();
    } catch (e) {
      _showSnackBar('Erro ao remover admin: ${e.toString().replaceAll('Exception: ', '')}', Colors.redAccent);
    }
  }

  void _showSnackBar(String message, Color color) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: color,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  InputDecoration _inputDecoration(String label, IconData icon) {
    return InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(color: Colors.white54, fontSize: 13),
      prefixIcon: Icon(icon, color: const Color(0xFFFF6D00), size: 20),
      filled: true,
      fillColor: Colors.white.withValues(alpha: 0.04),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: Color(0xFFFF6D00)),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: Colors.redAccent),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: Colors.redAccent),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF000000),
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white, size: 20),
          onPressed: () => context.pop(),
        ),
        title: const Text(
          'Administradores do CT',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, letterSpacing: 0.2),
        ),
        flexibleSpace: ClipRect(
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
            child: Container(
              decoration: BoxDecoration(
                color: Colors.transparent,
                border: Border(
                  bottom: BorderSide(
                    color: Colors.white.withValues(alpha: 0.08),
                    width: 1.0,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
      body: AnimatedBackground(
        child: _isLoading
            ? const Center(
                child: CircularProgressIndicator(
                  valueColor: AlwaysStoppedAnimation<Color>(Color(0xFFFF6D00)),
                ),
              )
            : RefreshIndicator(
                onRefresh: _loadData,
                color: const Color(0xFFFF6D00),
                backgroundColor: const Color(0xFF161616),
                child: SafeArea(
                  child: SingleChildScrollView(
                    physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
                    padding: const EdgeInsets.fromLTRB(20.0, 16.0, 20.0, 40.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (_error != null) ...[
                          Container(
                            padding: const EdgeInsets.all(16),
                            margin: const EdgeInsets.only(bottom: 20),
                            decoration: BoxDecoration(
                              color: Colors.redAccent.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: Colors.redAccent.withValues(alpha: 0.3)),
                            ),
                            child: Text(_error!, style: const TextStyle(color: Colors.redAccent, fontSize: 13)),
                          ),
                        ],

                        // Action Buttons Card
                        Row(
                          children: [
                            Expanded(
                              child: _buildActionButton(
                                label: 'Convidar E-mail',
                                icon: Icons.mail_outline,
                                color: const Color(0xFFFF6D00),
                                onTap: _showInviteAdminDialog,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _buildActionButton(
                                label: 'Promover Membro',
                                icon: Icons.person_add_alt_1_outlined,
                                color: Colors.blueAccent,
                                onTap: _showPromoteMemberDialog,
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 28),

                        // Section 1: Administradores Atuais
                        const Text(
                          'ADMINISTRADORES ATIVOS',
                          style: TextStyle(
                            color: Colors.white54,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 1.2,
                          ),
                        ),
                        const SizedBox(height: 12),
                        _buildGlassContainer(
                          child: _admins.isEmpty
                              ? const Padding(
                                  padding: EdgeInsets.all(24),
                                  child: Center(
                                    child: Text('Nenhum administrador encontrado.', style: TextStyle(color: Colors.white38)),
                                  ),
                                )
                              : ListView.separated(
                                  shrinkWrap: true,
                                  physics: const NeverScrollableScrollPhysics(),
                                  itemCount: _admins.length,
                                  separatorBuilder: (_, _) => Divider(color: Colors.white.withValues(alpha: 0.05), height: 1),
                                  itemBuilder: (context, index) {
                                    final admin = _admins[index];
                                    final isMe = admin['_id'] == _currentUserId;
                                    final name = admin['name'] ?? admin['email'] ?? 'Administrador';
                                    final email = admin['email'] ?? '—';

                                    return Material(color: Colors.transparent, child: ListTile(
                                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                                      leading: Container(
                                        width: 44,
                                        height: 44,
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFFF6D00).withValues(alpha: 0.15),
                                          shape: BoxShape.circle,
                                        ),
                                        child: Center(
                                          child: Text(
                                            name.isNotEmpty ? name[0].toUpperCase() : 'A',
                                            style: const TextStyle(color: Color(0xFFFF6D00), fontWeight: FontWeight.bold, fontSize: 16),
                                          ),
                                        ),
                                      ),
                                      title: Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              name,
                                              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                          if (isMe) ...[
                                            const SizedBox(width: 8),
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                              decoration: BoxDecoration(
                                                color: const Color(0xFFFF6D00).withValues(alpha: 0.2),
                                                borderRadius: BorderRadius.circular(8),
                                              ),
                                              child: const Text('Você', style: TextStyle(color: Color(0xFFFF6D00), fontSize: 10, fontWeight: FontWeight.bold)),
                                            ),
                                          ],
                                        ],
                                      ),
                                      subtitle: Text(email, style: const TextStyle(color: Colors.white54, fontSize: 12)),
                                      trailing: !isMe
                                          ? IconButton(
                                              icon: const Icon(Icons.remove_circle_outline, color: Colors.redAccent, size: 20),
                                              tooltip: 'Remover permissão de admin',
                                              onPressed: () => _confirmRemoveAdmin(admin),
                                            )
                                          : null,
                                    ));
                                  },
                                ),
                        ),

                        if (_pendingInvitations.isNotEmpty) ...[
                          const SizedBox(height: 28),
                          const Text(
                            'CONVITES PENDENTES',
                            style: TextStyle(
                              color: Colors.white54,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 1.2,
                            ),
                          ),
                          const SizedBox(height: 12),
                          _buildGlassContainer(
                            child: ListView.separated(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              itemCount: _pendingInvitations.length,
                              separatorBuilder: (_, _) => Divider(color: Colors.white.withValues(alpha: 0.05), height: 1),
                              itemBuilder: (context, index) {
                                final inv = _pendingInvitations[index];
                                final email = inv['email'] ?? '—';
                                final invId = inv['_id'];

                                return Material(color: Colors.transparent, child: ListTile(
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                                  leading: Container(
                                    width: 44,
                                    height: 44,
                                    decoration: BoxDecoration(
                                      color: Colors.amberAccent.withValues(alpha: 0.15),
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Center(
                                      child: Icon(Icons.mark_email_unread_outlined, color: Colors.amberAccent, size: 20),
                                    ),
                                  ),
                                  title: Text(email, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14)),
                                  subtitle: const Text('Aguardando aceitação', style: TextStyle(color: Colors.amberAccent, fontSize: 11)),
                                  trailing: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      IconButton(
                                        icon: const Icon(Icons.refresh, color: Colors.blueAccent, size: 20),
                                        tooltip: 'Reenviar convite',
                                        onPressed: () => _resendInvitation(invId),
                                      ),
                                      IconButton(
                                        icon: const Icon(Icons.close, color: Colors.redAccent, size: 20),
                                        tooltip: 'Revogar convite',
                                        onPressed: () => _revokeInvitation(invId),
                                      ),
                                    ],
                                  ),
                                ));
                              },
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
      ),
    );
  }

  Widget _buildActionButton({
    required String label,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
            child: Column(
              children: [
                Icon(icon, color: color, size: 24),
                const SizedBox(height: 8),
                Text(
                  label,
                  style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 13),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildGlassContainer({required Widget child}) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16.0, sigmaY: 16.0),
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.03),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.08),
              width: 1.0,
            ),
          ),
          child: child,
        ),
      ),
    );
  }
}
