import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:http/http.dart' as http;
import '../../core/auth/auth_provider.dart';
import '../../core/auth/admin_access.dart';
import 'member_form_page.dart';
import 'admin_invoice_detail_page.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/widgets/glass_container.dart';

class MemberDetailPage extends ConsumerStatefulWidget {
  final String memberId;

  const MemberDetailPage({super.key, required this.memberId});

  @override
  ConsumerState<MemberDetailPage> createState() => _MemberDetailPageState();
}

class _MemberDetailPageState extends ConsumerState<MemberDetailPage> {
  bool _isLoading = true;
  Map<String, dynamic>? _member;
  List<dynamic> _payments = [];
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadMemberData();
  }

  Future<void> _loadMemberData() async {
    if (!mounted) return;
    setState(() => _isLoading = true);
    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;

      if (token == null) throw Exception('Sessão expirada.');

      final results = await Future.wait([
        client.query('members:getStudentById', {
          'token': token,
          'id': widget.memberId,
        }),
        client.query('payments:listByStudentId', {
          'token': token,
          'studentId': widget.memberId,
        }),
      ]);

      if (mounted) {
        setState(() {
          _member = results[0];
          _payments = results[1] ?? [];
          _isLoading = false;
        });
      }
    } catch (e, stackTrace) {
      debugPrint(
        'Erro detalhado ao carregar prontuário do membro: $e\n$stackTrace',
      );
      if (mounted) {
        setState(() {
          _error = e.toString().replaceAll('Exception: ', '');
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _convertToPartnership() async {
    final confirm = await _showConfirmDialog(
      title: 'Converter para Parceria',
      content:
          'Deseja converter este aluno para o regime de parceria? Isso concederá isenção de mensalidade.',
    );

    if (confirm == true) {
      try {
        if (mounted) setState(() => _isLoading = true);
        final authProvider = ref.read(authNotifierProvider.notifier);
        final token = await authProvider.authService.getToken();
        final client = authProvider.authService.client;

        await client.mutation('members:convertToPartnership', {
          'token': token,
          'studentId': widget.memberId,
        });
        if (mounted) _loadMemberData();
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text('Erro: $e')));
          setState(() => _isLoading = false);
        }
      }
    }
  }

  Future<void> _approvePartnership() async {
    final confirm = await _showConfirmDialog(
      title: 'Aprovar Parceria',
      content:
          'Deseja aprovar a parceria para este aluno? Ele passará a ser isento de mensalidade.',
    );

    if (confirm == true) {
      try {
        if (mounted) setState(() => _isLoading = true);
        final authProvider = ref.read(authNotifierProvider.notifier);
        final token = await authProvider.authService.getToken();
        final client = authProvider.authService.client;

        if (token == null) throw Exception('Sessão expirada.');

        await client.mutation('members:approvePartnership', {
          'token': token,
          'studentId': widget.memberId,
        });
        if (mounted) _loadMemberData();
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text('Erro: $e')));
          setState(() => _isLoading = false);
        }
      }
    }
  }

  Future<void> _removePartnership() async {
    final partnershipStatus =
        _member?['partnershipApprovalStatus'] as String?;
    final isPending = partnershipStatus == 'pending';
    final confirm = await _showConfirmDialog(
      title: isPending ? 'Rejeitar Parceria' : 'Remover Parceria',
      content: isPending
          ? 'Deseja rejeitar a solicitação de parceria deste aluno?'
          : 'Deseja remover o status de parceria deste aluno e retornar para a mensalidade normal?',
    );

    if (confirm == true) {
      try {
        if (mounted) setState(() => _isLoading = true);
        final authProvider = ref.read(authNotifierProvider.notifier);
        final token = await authProvider.authService.getToken();
        final client = authProvider.authService.client;

        if (token == null) throw Exception('Sessão expirada.');

        await client.mutation('members:rejectPartnership', {
          'token': token,
          'studentId': widget.memberId,
        });
        if (mounted) _loadMemberData();
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text('Erro: $e')));
          setState(() => _isLoading = false);
        }
      }
    }
  }

  Future<void> _removeProfilePicture() async {
    final confirm = await _showConfirmDialog(
      title: 'Remover Foto',
      content: 'Tem certeza que deseja remover a foto do perfil?',
    );

    if (confirm == true) {
      try {
        if (mounted) setState(() => _isLoading = true);
        final authProvider = ref.read(authNotifierProvider.notifier);
        final token = await authProvider.authService.getToken();
        final client = authProvider.authService.client;

        if (token == null) throw Exception('Sessão expirada.');

        await client.mutation('members:removeStudentAvatarByStudentId', {
          'token': token,
          'studentId': widget.memberId,
        });
        if (mounted) _loadMemberData();
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text('Erro: $e')));
          setState(() => _isLoading = false);
        }
      }
    }
  }

  void _openProfilePhotoFullscreen(String imageUrl) {
    showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.95),
      builder: (dialogContext) {
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: EdgeInsets.zero,
          child: Stack(
            children: [
              Positioned.fill(
                child: GestureDetector(
                  onTap: () => Navigator.of(dialogContext).pop(),
                  child: Container(color: Colors.transparent),
                ),
              ),
              Center(
                child: InteractiveViewer(
                  minScale: 0.8,
                  maxScale: 4,
                  child: Image.network(
                    imageUrl,
                    fit: BoxFit.contain,
                    loadingBuilder: (context, child, loadingProgress) {
                      if (loadingProgress == null) return child;
                      return SizedBox(
                        width: 48,
                        height: 48,
                        child: CircularProgressIndicator(
                          value: loadingProgress.expectedTotalBytes != null
                              ? loadingProgress.cumulativeBytesLoaded /
                                  loadingProgress.expectedTotalBytes!
                              : null,
                          color: Colors.white54,
                        ),
                      );
                    },
                    errorBuilder: (context, error, stackTrace) {
                      return const Icon(Icons.broken_image_outlined, color: Colors.white54, size: 64);
                    },
                  ),
                ),
              ),
              Positioned(
                top: MediaQuery.of(dialogContext).padding.top + 8,
                right: 12,
                child: IconButton(
                  style: IconButton.styleFrom(
                    backgroundColor: Colors.black.withValues(alpha: 0.45),
                  ),
                  icon: const Icon(Icons.close_rounded, color: Colors.white),
                  onPressed: () => Navigator.of(dialogContext).pop(),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _addProfilePicture() async {
    final scaffoldMessenger = ScaffoldMessenger.of(context);
    final authProvider = ref.read(authNotifierProvider.notifier);
    final primaryColor = Theme.of(context).colorScheme.primary;
    final ImagePicker picker = ImagePicker();

    final ImageSource? source = await showModalBottomSheet<ImageSource>(
      context: context,
      useRootNavigator: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                margin: const EdgeInsets.only(top: 12, bottom: 8),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Material(color: Colors.transparent, child: const ListTile(
                title: Text(
                  'Alterar Foto de Aluno',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
              )),
              Material(color: Colors.transparent, child: ListTile(
                leading: Icon(
                  Icons.photo_library_outlined,
                  color: primaryColor,
                ),
                title: const Text(
                  'Escolher da Galeria',
                  style: TextStyle(color: Colors.white),
                ),
                onTap: () => context.pop(ImageSource.gallery),
              )),
              Material(color: Colors.transparent, child: ListTile(
                leading: Icon(
                  Icons.camera_alt_outlined,
                  color: primaryColor,
                ),
                title: const Text(
                  'Tirar Foto',
                  style: TextStyle(color: Colors.white),
                ),
                onTap: () => context.pop(ImageSource.camera),
              )),
              const SizedBox(height: 12),
            ],
          ),
        );
      },
    );

    if (source == null) return;

    final XFile? image = await picker.pickImage(
      source: source,
      maxWidth: 800,
      maxHeight: 800,
      imageQuality: 85,
    );
    if (image == null) return;

    if (mounted) {
      setState(() {
        _isLoading = true;
      });
    }

    try {
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;

      if (token == null) throw Exception('Sessão expirada.');

      // 1. Generate upload URL
      final postUrl = await client.mutation('auth:generateUploadUrl', {
        'token': token,
      });

      // 2. Upload photo bytes
      final bytes = await image.readAsBytes();
      final uploadResponse = await http.post(
        Uri.parse(postUrl),
        headers: {'Content-Type': 'image/jpeg'},
        body: bytes,
      );

      if (uploadResponse.statusCode != 200) {
        throw Exception('Erro ao enviar imagem ao servidor.');
      }

      final responseData = jsonDecode(uploadResponse.body);
      final storageId = responseData['storageId'];

      // 3. Atualiza foto do membro (mesma mutation usada no formulário de edição)
      await client.mutation('members:updateStudent', {
        'token': token,
        'id': widget.memberId,
        'imageStorageId': storageId,
      });

      if (mounted) {
        scaffoldMessenger.showSnackBar(
          SnackBar(
            content: const Text('Foto de perfil do aluno atualizada!'),
            backgroundColor: Colors.greenAccent.shade700,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        );
        _loadMemberData();
      }
    } catch (e) {
      if (mounted) {
        scaffoldMessenger.showSnackBar(
          SnackBar(
            content: Text('Erro ao atualizar foto: $e'),
            backgroundColor: Colors.redAccent,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        );
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  String _memberStatus() =>
      (_member?['status'] as String?)?.toLowerCase() ?? 'active';

  bool _memberIsInstructor() {
    final roles = _member?['roles'];
    if (roles is! List) return false;
    return roles.any((role) {
      final normalized = role.toString().toLowerCase();
      return normalized == 'instructor' ||
          normalized == 'instrutor' ||
          normalized == 'professor';
    });
  }

  String? _displayCategoryName() {
    final direct = _member?['categoryName']?.toString().trim();
    if (direct != null && direct.isNotEmpty) return direct;

    final names = _member?['categoryNames'];
    if (names is List && names.isNotEmpty) {
      return names.map((name) => name.toString()).join(', ');
    }
    return null;
  }

  bool get _isMembershipActive => _memberStatus() == 'active';

  Future<void> _setMembershipStatus({
    required String status,
    required String title,
    required String content,
    String confirmLabel = 'Confirmar',
    bool isDestructive = false,
    bool askReason = false,
  }) async {
    final reasonController = TextEditingController();

    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Theme.of(context).colorScheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: const BorderSide(color: Color(0xFF1F2937)),
        ),
        title: Text(
          title,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(content, style: const TextStyle(color: Colors.white70)),
            if (askReason) ...[
              const SizedBox(height: 16),
              const Text(
                'Motivo (opcional)',
                style: TextStyle(color: Colors.white70, fontSize: 13),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: reasonController,
                style: const TextStyle(color: Colors.white),
                maxLines: 2,
                decoration: InputDecoration(
                  hintText: 'Ex: Viagem, lesão, pedido do aluno...',
                  hintStyle: const TextStyle(color: Colors.white24),
                  filled: true,
                  fillColor: const Color(0xFF262626),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => context.pop(false),
            child: const Text(
              'Cancelar',
              style: TextStyle(color: Colors.white54),
            ),
          ),
          ElevatedButton(
            onPressed: () => context.pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: isDestructive
                  ? Colors.redAccent
                  : Theme.of(context).colorScheme.primary,
            ),
            child: Text(confirmLabel),
          ),
        ],
      ),
    );

    if (confirm != true) {
      reasonController.dispose();
      return;
    }

    try {
      if (mounted) setState(() => _isLoading = true);
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;
      if (token == null) throw Exception('Sessão expirada.');

      final args = <String, dynamic>{
        'token': token,
        'studentId': widget.memberId,
        'status': status,
      };
      final reason = reasonController.text.trim();
      if (reason.isNotEmpty) args['reason'] = reason;

      await client.mutation('members:setMembershipStatus', args);

      reasonController.dispose();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              status == 'active'
                  ? 'Assinatura reativada com sucesso.'
                  : status == 'suspended'
                      ? 'Assinatura pausada com sucesso.'
                      : 'Aluno desativado com sucesso.',
            ),
          ),
        );
        _loadMemberData();
      }
    } catch (e) {
      reasonController.dispose();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro: $e')),
        );
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _pauseMembership() => _setMembershipStatus(
        status: 'suspended',
        title: 'Pausar Assinatura',
        content:
            'O aluno ficará pausado e as cobranças em aberto serão canceladas. '
            'Você pode reativar quando ele voltar.',
        confirmLabel: 'Pausar',
        askReason: true,
      );

  Future<void> _deactivateMembership() => _setMembershipStatus(
        status: 'inactive',
        title: 'Desativar Aluno',
        content:
            'O aluno será marcado como inativo e não receberá novas cobranças. '
            'O histórico financeiro será mantido.',
        confirmLabel: 'Desativar',
        isDestructive: true,
        askReason: true,
      );

  Future<void> _reactivateMembership() => _setMembershipStatus(
        status: 'active',
        title: 'Reativar Assinatura',
        content:
            'O aluno voltará a ficar ativo. Se necessário, uma nova mensalidade '
            'do mês atual será gerada automaticamente.',
        confirmLabel: 'Reativar',
      );

  Future<void> _deleteStudent() async {
    final confirm = await _showConfirmDialog(
      title: 'Excluir Aluno',
      content: 'Esta ação é irreversível. Deseja realmente excluir este aluno?',
      isDestructive: true,
    );

    if (confirm == true) {
      try {
        if (mounted) setState(() => _isLoading = true);
        final authProvider = ref.read(authNotifierProvider.notifier);
        final token = await authProvider.authService.getToken();
        final client = authProvider.authService.client;

        await client.mutation('members:deleteStudent', {
          'token': token,
          'id': widget.memberId,
        });

        if (mounted) {
          context.pop(true);
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text('Erro: $e')));
          setState(() => _isLoading = false);
        }
      }
    }
  }

  Future<void> _showMembershipActionsModal() async {
    final primaryColor = Theme.of(context).colorScheme.primary;
    final membershipStatus = _memberStatus();
    final isActive = membershipStatus == 'active';
    final isSuspended = membershipStatus == 'suspended';
    final isInactive = membershipStatus == 'inactive';

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useRootNavigator: true,
      backgroundColor: const Color(0xFF09090B),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return SafeArea(
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.white24,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.redAccent.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.manage_accounts_outlined,
                        color: Colors.redAccent,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Text(
                        'Gerenciar membro',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 18,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, color: Colors.white54),
                      onPressed: () => context.pop(),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'Escolha o que deseja fazer com ${_member?['name'] ?? 'este membro'}.',
                  style: const TextStyle(color: Colors.white54, fontSize: 13, height: 1.4),
                ),
                const SizedBox(height: 20),
                _buildMembershipActionTile(
                  icon: Icons.pause_circle_outline_rounded,
                  title: 'Pausar',
                  subtitle: isSuspended
                      ? 'Membro já está pausado'
                      : 'Suspende cobranças temporariamente',
                  color: Colors.blueGrey,
                  enabled: isActive,
                  onTap: () {
                    context.pop();
                    _pauseMembership();
                  },
                ),
                const SizedBox(height: 10),
                _buildMembershipActionTile(
                  icon: Icons.person_off_outlined,
                  title: 'Desativar',
                  subtitle: isInactive
                      ? 'Membro já está desativado'
                      : 'Marca como inativo sem excluir o histórico',
                  color: Colors.orangeAccent,
                  enabled: !isInactive,
                  onTap: () {
                    context.pop();
                    _deactivateMembership();
                  },
                ),
                const SizedBox(height: 10),
                _buildMembershipActionTile(
                  icon: Icons.delete_outline_rounded,
                  title: 'Excluir',
                  subtitle: 'Remove o membro permanentemente',
                  color: Colors.redAccent,
                  onTap: () {
                    context.pop();
                    _deleteStudent();
                  },
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () => context.pop(),
                  child: Text(
                    'Cancelar',
                    style: TextStyle(color: primaryColor.withValues(alpha: 0.85)),
                  ),
                ),
              ],
            ),
          ),
        ),
        );
      },
    );
  }

  Future<void> _showFinancialActionsModal() async {
    final primaryColor = Theme.of(context).colorScheme.primary;

    await showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      backgroundColor: const Color(0xFF09090B),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.white24,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: primaryColor.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        Icons.receipt_long_outlined,
                        color: primaryColor,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Text(
                        'Nova cobrança',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 18,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, color: Colors.white54),
                      onPressed: () => context.pop(),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                const Text(
                  'Escolha o tipo de cobrança que deseja gerar.',
                  style: TextStyle(color: Colors.white54, fontSize: 13, height: 1.4),
                ),
                const SizedBox(height: 20),
                _buildMembershipActionTile(
                  icon: Icons.today_rounded,
                  title: 'Gerar Diária',
                  subtitle: 'Cobrança avulsa por dia de aula',
                  color: primaryColor,
                  onTap: () {
                    context.pop();
                    _showGenerateDailyDialog();
                  },
                ),
                const SizedBox(height: 10),
                _buildMembershipActionTile(
                  icon: Icons.receipt_long_rounded,
                  title: 'Gerar Fatura',
                  subtitle: 'Cobrança manual com valor e vencimento',
                  color: Colors.tealAccent,
                  onTap: () {
                    context.pop();
                    _showGenerateInvoiceDialog();
                  },
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () => context.pop(),
                  child: Text(
                    'Cancelar',
                    style: TextStyle(color: primaryColor.withValues(alpha: 0.85)),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildMembershipActionTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
    required VoidCallback onTap,
    bool enabled = true,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(16),
        child: Opacity(
          opacity: enabled ? 1 : 0.45,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: color.withValues(alpha: 0.22)),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: color, size: 22),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: const TextStyle(color: Colors.white54, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: color.withValues(alpha: 0.7)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _resetPassword() async {
    final passwordController = TextEditingController();
    final primaryColor = Theme.of(context).colorScheme.primary;
    final surfaceColor = Theme.of(context).colorScheme.surface;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: surfaceColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: const BorderSide(color: Color(0xFF1F2937)),
        ),
        title: const Text(
          'Redefinir Senha',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Digite a nova senha para o aluno:',
              style: TextStyle(color: Colors.white70, fontSize: 14),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: passwordController,
              obscureText: true,
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                hintText: 'Nova senha',
                hintStyle: TextStyle(
                  color: Colors.white.withValues(alpha: 0.3),
                ),
                enabledBorder: UnderlineInputBorder(
                  borderSide: BorderSide(
                    color: Colors.white.withValues(alpha: 0.1),
                  ),
                ),
                focusedBorder: UnderlineInputBorder(
                  borderSide: BorderSide(color: primaryColor),
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => context.pop(false),
            child: const Text(
              'Cancelar',
              style: TextStyle(color: Colors.white54),
            ),
          ),
          ElevatedButton(
            onPressed: () => context.pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: primaryColor,
              foregroundColor: Colors.black,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: const Text(
              'Redefinir',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );

    if (confirm == true && passwordController.text.trim().isNotEmpty) {
      try {
        if (mounted) setState(() => _isLoading = true);
        final authProvider = ref.read(authNotifierProvider.notifier);
        final token = await authProvider.authService.getToken();
        final client = authProvider.authService.client;

        await client.mutation('members:resetMemberPassword', {
          'token': token,
          'memberId': widget.memberId,
          'newPassword': passwordController.text.trim(),
        });

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Senha redefinida com sucesso!')),
          );
          _loadMemberData();
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text('Erro: $e')));
          setState(() => _isLoading = false);
        }
      }
    }
  }

  Future<bool?> _showConfirmDialog({
    required String title,
    required String content,
    bool isDestructive = false,
  }) {
    final primaryColor = Theme.of(context).colorScheme.primary;
    final surfaceColor = Theme.of(context).colorScheme.surface;
    return showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: surfaceColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: const BorderSide(color: Color(0xFF1F2937)),
        ),
        title: Text(
          title,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
        content: Text(content, style: const TextStyle(color: Colors.white70)),
        actions: [
          TextButton(
            onPressed: () => context.pop(false),
            child: const Text(
              'Cancelar',
              style: TextStyle(color: Colors.white54),
            ),
          ),
          ElevatedButton(
            onPressed: () => context.pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: isDestructive
                  ? Colors.redAccent
                  : primaryColor,
              foregroundColor: isDestructive ? Colors.white : Colors.black,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: const Text(
              'Confirmar',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }



  Future<void> _showGenerateInvoiceDialog() async {
    final defaultAmount = (_member?['monthlyAmount'] is num && (_member?['monthlyAmount'] as num) > 0)
        ? (_member!['monthlyAmount'] as num).toDouble().toStringAsFixed(2)
        : '100.00';
    final amountController = TextEditingController(text: defaultAmount);
    final notesController = TextEditingController();
    DateTime selectedDueDate = DateTime.now();
    DateTime selectedRefDate = DateTime.now();
    bool isSubmitting = false;
    final primaryColor = Theme.of(context).colorScheme.primary;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useRootNavigator: true,
      backgroundColor: const Color(0xFF09090B),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(context).viewInsets.bottom,
                top: 24,
                left: 24,
                right: 24,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: primaryColor.withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(
                                Icons.receipt_long_rounded,
                                color: primaryColor,
                                size: 22,
                              ),
                            ),
                            const SizedBox(width: 12),
                            const Text(
                              'Gerar Fatura',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 18,
                              ),
                            ),
                          ],
                        ),
                        IconButton(
                          icon: const Icon(Icons.close, color: Colors.white54),
                          onPressed: () => context.pop(),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),

                    // Input Valor
                    const Text(
                      'Valor (R\$)',
                      style: TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.w500),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: amountController,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      style: const TextStyle(color: Colors.white),
                      decoration: InputDecoration(
                        prefixIcon: Icon(Icons.attach_money, color: primaryColor),
                        hintText: '0.00',
                        hintStyle: const TextStyle(color: Colors.white38),
                        filled: true,
                        fillColor: Colors.white.withValues(alpha: 0.05),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: Color(0xFF1F2937)),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: Color(0xFF1F2937)),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: primaryColor),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Data de Vencimento
                    const Text(
                      'Data de Vencimento',
                      style: TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.w500),
                    ),
                    const SizedBox(height: 6),
                    InkWell(
                      onTap: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: selectedDueDate,
                          firstDate: DateTime(2020),
                          lastDate: DateTime(2030),
                          builder: (context, child) {
                            return Theme(
                              data: Theme.of(context).copyWith(
                                colorScheme: ColorScheme.dark(
                                  primary: primaryColor,
                                  onPrimary: Colors.black,
                                  surface: const Color(0xFF09090B),
                                  onSurface: Colors.white,
                                ),
                              ),
                              child: child!,
                            );
                          },
                        );
                        if (picked != null) {
                          setModalState(() {
                            selectedDueDate = picked;
                          });
                        }
                      },
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.05),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFF1F2937)),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              DateFormat('dd/MM/yyyy').format(selectedDueDate),
                              style: const TextStyle(color: Colors.white, fontSize: 15),
                            ),
                            Icon(Icons.calendar_month, color: primaryColor, size: 20),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Mês de Referência
                    const Text(
                      'Mês de Referência',
                      style: TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.w500),
                    ),
                    const SizedBox(height: 6),
                    InkWell(
                      onTap: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: selectedRefDate,
                          firstDate: DateTime(2020),
                          lastDate: DateTime(2030),
                          builder: (context, child) {
                            return Theme(
                              data: Theme.of(context).copyWith(
                                colorScheme: ColorScheme.dark(
                                  primary: primaryColor,
                                  onPrimary: Colors.black,
                                  surface: const Color(0xFF09090B),
                                  onSurface: Colors.white,
                                ),
                              ),
                              child: child!,
                            );
                          },
                        );
                        if (picked != null) {
                          setModalState(() {
                            selectedRefDate = picked;
                          });
                        }
                      },
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.05),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFF1F2937)),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              DateFormat('MM/yyyy').format(selectedRefDate),
                              style: const TextStyle(color: Colors.white, fontSize: 15),
                            ),
                            Icon(Icons.calendar_today, color: primaryColor, size: 20),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Observações
                    const Text(
                      'Observações (opcional)',
                      style: TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.w500),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: notesController,
                      style: const TextStyle(color: Colors.white),
                      decoration: InputDecoration(
                        hintText: 'Ex: Fatura manual',
                        hintStyle: const TextStyle(color: Colors.white38),
                        filled: true,
                        fillColor: Colors.white.withValues(alpha: 0.05),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: Color(0xFF1F2937)),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: Color(0xFF1F2937)),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: primaryColor),
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Botão Submit
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: primaryColor,
                        foregroundColor: Colors.black,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: isSubmitting
                          ? null
                          : () async {
                              final amountText = amountController.text.replaceAll(',', '.');
                              final amount = double.tryParse(amountText);
                              if (amount == null || amount <= 0) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('Informe um valor válido.')),
                                );
                                return;
                              }

                              setModalState(() => isSubmitting = true);
                              try {
                                final authProvider = ref.read(authNotifierProvider.notifier);
                                final token = await authProvider.authService.getToken();
                                final client = authProvider.authService.client;
                                if (token == null) throw Exception('Sessão expirada.');

                                final formattedDueDate = _formatDateOnly(selectedDueDate);
                                final formattedRefMonth = DateFormat('yyyy-MM').format(selectedRefDate);
                                final notes = notesController.text.trim().isNotEmpty
                                    ? notesController.text.trim()
                                    : 'Fatura gerada manualmente';

                                await client.mutation('payments:createPayment', {
                                  'token': token,
                                  'studentId': widget.memberId,
                                  'referenceMonth': formattedRefMonth,
                                  'dueDate': formattedDueDate,
                                  'expectedAmount': amount,
                                  'notes': notes,
                                });

                                if (mounted) {
                                  context.pop();
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text('Fatura gerada com sucesso!'),
                                      backgroundColor: Colors.green,
                                    ),
                                  );
                                  _loadMemberData();
                                }
                              } catch (e) {
                                setModalState(() => isSubmitting = false);
                                if (mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content: Text('Erro ao gerar fatura: $e')),
                                  );
                                }
                              }
                            },
                      child: isSubmitting
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Text(
                              'Confirmar e Gerar Fatura',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                              ),
                            ),
                    ),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _showGenerateDailyDialog() async {
    final defaultAmount = (_member?['monthlyAmount'] is num && (_member?['monthlyAmount'] as num) > 0)
        ? (_member!['monthlyAmount'] as num).toDouble().toStringAsFixed(2)
        : '30.00';
    final amountController = TextEditingController(text: defaultAmount);
    final notesController = TextEditingController();
    DateTime selectedDate = DateTime.now();
    String paymentStatus = 'paid';
    String paymentMethod = 'pix';
    bool isSubmitting = false;
    final primaryColor = Theme.of(context).colorScheme.primary;

    await showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF09090B),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(context).viewInsets.bottom,
                top: 24,
                left: 24,
                right: 24,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: primaryColor.withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(
                                Icons.today_rounded,
                                color: primaryColor,
                                size: 22,
                              ),
                            ),
                            const SizedBox(width: 12),
                            const Text(
                              'Gerar Diária',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                  fontSize: 18,
                              ),
                            ),
                          ],
                        ),
                        IconButton(
                          icon: const Icon(Icons.close, color: Colors.white54),
                          onPressed: () => context.pop(),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),

                    // Input Valor
                    const Text(
                      'Valor da Diária (R\$)',
                      style: TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.w500),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: amountController,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      style: const TextStyle(color: Colors.white),
                      decoration: InputDecoration(
                        prefixIcon: Icon(Icons.attach_money, color: primaryColor),
                        hintText: '0.00',
                        hintStyle: const TextStyle(color: Colors.white38),
                        filled: true,
                        fillColor: Colors.white.withValues(alpha: 0.05),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: Color(0xFF1F2937)),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: Color(0xFF1F2937)),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: primaryColor),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Data da Diária
                    const Text(
                      'Data da Diária',
                      style: TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.w500),
                    ),
                    const SizedBox(height: 6),
                    InkWell(
                      onTap: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: selectedDate,
                          firstDate: DateTime(2020),
                          lastDate: DateTime(2030),
                          builder: (context, child) {
                            return Theme(
                              data: Theme.of(context).copyWith(
                                colorScheme: ColorScheme.dark(
                                  primary: primaryColor,
                                  onPrimary: Colors.black,
                                  surface: const Color(0xFF09090B),
                                  onSurface: Colors.white,
                                ),
                              ),
                              child: child!,
                            );
                          },
                        );
                        if (picked != null) {
                          setModalState(() {
                            selectedDate = picked;
                          });
                        }
                      },
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.05),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFF1F2937)),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              DateFormat('dd/MM/yyyy').format(selectedDate),
                              style: const TextStyle(color: Colors.white, fontSize: 15),
                            ),
                            Icon(Icons.calendar_month, color: primaryColor, size: 20),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Status
                    const Text(
                      'Status do Pagamento',
                      style: TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.w500),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: GestureDetector(
                            onTap: () => setModalState(() => paymentStatus = 'paid'),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              decoration: BoxDecoration(
                                color: paymentStatus == 'paid'
                                    ? Colors.green.withValues(alpha: 0.2)
                                    : Colors.white.withValues(alpha: 0.05),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: paymentStatus == 'paid' ? Colors.green : Colors.transparent,
                                ),
                              ),
                              child: Center(
                                child: Text(
                                  'Pago (Recebido)',
                                  style: TextStyle(
                                    color: paymentStatus == 'paid' ? Colors.green : Colors.white60,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: GestureDetector(
                            onTap: () => setModalState(() => paymentStatus = 'pending'),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              decoration: BoxDecoration(
                                color: paymentStatus == 'pending'
                                    ? Colors.orange.withValues(alpha: 0.2)
                                    : Colors.white.withValues(alpha: 0.05),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: paymentStatus == 'pending' ? Colors.orange : Colors.transparent,
                                ),
                              ),
                              child: Center(
                                child: Text(
                                  'Pendente',
                                  style: TextStyle(
                                    color: paymentStatus == 'pending' ? Colors.orange : Colors.white60,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // Forma de pagamento (se pago)
                    if (paymentStatus == 'paid') ...[
                      const Text(
                        'Forma de Pagamento',
                        style: TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.w500),
                      ),
                      const SizedBox(height: 6),
                      DropdownButtonFormField<String>(
                        initialValue: paymentMethod,
                        dropdownColor: const Color(0xFF1E1E1E),
                        style: const TextStyle(color: Colors.white),
                        decoration: InputDecoration(
                          filled: true,
                          fillColor: Colors.white.withValues(alpha: 0.05),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(color: Color(0xFF1F2937)),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(color: Color(0xFF1F2937)),
                          ),
                        ),
                        items: const [
                          DropdownMenuItem(value: 'pix', child: Text('PIX')),
                          DropdownMenuItem(value: 'cash', child: Text('Dinheiro')),
                          DropdownMenuItem(value: 'credit_card', child: Text('Cartão de Crédito')),
                          DropdownMenuItem(value: 'debit_card', child: Text('Cartão de Débito')),
                          DropdownMenuItem(value: 'other', child: Text('Outro')),
                        ],
                        onChanged: (val) {
                          if (val != null) setModalState(() => paymentMethod = val);
                        },
                      ),
                      const SizedBox(height: 16),
                    ],

                    // Observações
                    const Text(
                      'Observações (opcional)',
                      style: TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.w500),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: notesController,
                      style: const TextStyle(color: Colors.white),
                      decoration: InputDecoration(
                        hintText: 'Ex: Diária aula avulsa',
                        hintStyle: const TextStyle(color: Colors.white38),
                        filled: true,
                        fillColor: Colors.white.withValues(alpha: 0.05),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: Color(0xFF1F2937)),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: Color(0xFF1F2937)),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: primaryColor),
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Botão Submit
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: primaryColor,
                        foregroundColor: Colors.black,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: isSubmitting
                          ? null
                          : () async {
                              final amountText = amountController.text.replaceAll(',', '.');
                              final amount = double.tryParse(amountText);
                              if (amount == null || amount <= 0) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('Informe um valor válido.')),
                                );
                                return;
                              }

                              setModalState(() => isSubmitting = true);
                              try {
                                final authProvider = ref.read(authNotifierProvider.notifier);
                                final token = await authProvider.authService.getToken();
                                final client = authProvider.authService.client;
                                if (token == null) throw Exception('Sessão expirada.');

                                final formattedDate = DateFormat('yyyy-MM-dd').format(selectedDate);
                                final notes = notesController.text.trim().isNotEmpty
                                    ? notesController.text.trim()
                                    : 'Diária gerada pelo admin';

                                await client.mutation('payments:createDailyPayment', {
                                  'token': token,
                                  'studentId': widget.memberId,
                                  'date': formattedDate,
                                  'expectedAmount': amount,
                                  'status': paymentStatus,
                                  'paymentMethod': paymentStatus == 'paid' ? paymentMethod : null,
                                  'notes': notes,
                                });

                                if (mounted) {
                                  context.pop();
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text('Diária gerada com sucesso!'),
                                      backgroundColor: Colors.green,
                                    ),
                                  );
                                  _loadMemberData();
                                }
                              } catch (e) {
                                setModalState(() => isSubmitting = false);
                                if (mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content: Text('Erro ao gerar diária: $e')),
                                  );
                                }
                              }
                            },
                      child: isSubmitting
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Text(
                              'Confirmar e Gerar Diária',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                              ),
                            ),
                    ),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }


  @override
  Widget build(BuildContext context) {
    final primaryColor = Theme.of(context).colorScheme.primary;

    if (_isLoading && _member == null) {
      return Scaffold(
        backgroundColor: const Color(0xFF000000),
        body: Center(
          child: CircularProgressIndicator(
            valueColor: AlwaysStoppedAnimation<Color>(primaryColor),
          ),
        ),
      );
    }

    if (_error != null) {
      return Scaffold(
        backgroundColor: const Color(0xFF000000),
        appBar: AppBar(backgroundColor: Colors.transparent),
        body: Center(
          child: Text(_error!, style: const TextStyle(color: Colors.redAccent)),
        ),
      );
    }

    final name = _member?['name'] ?? 'Aluno';

    return Scaffold(
      backgroundColor: const Color(0xFF000000),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text(
          name,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => Navigator.of(context)
                .push(
                  MaterialPageRoute(
                    builder: (context) => MemberFormPage(member: _member),
                  ),
                )
                .then((_) => _loadMemberData()),
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
            onPressed: _showMembershipActionsModal,
          ),
        ],
      ),
      body: Container(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: const Alignment(0.0, -0.9),
            radius: 1.3,
            colors: [
              primaryColor.withValues(alpha: 0.12),
              const Color(0xFF000000),
            ],
            stops: const [0.0, 1.0],
          ),
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildProfileCard(),
              const SizedBox(height: 24),
              if (canViewMemberBilling(ref.watch(authNotifierProvider).currentUser))
                _buildFinancialSummary(),
            ],
          ),
        ),
      ),
    );
  }



  Widget _buildProfileCard() {
    final avatarUrl = _member?['avatarUrl'] ?? _member?['photoUrl'];
    final email = _member?['email'] as String?;
    final username = _member?['username'] as String?;
    final phone = _member?['phone'] as String?;
    final whatsapp = _member?['whatsapp'] as String?;
    final contactWhatsapp = (whatsapp != null && whatsapp.isNotEmpty)
        ? whatsapp
        : phone;
    final planName = _member?['planName'] as String?;
    final categoryName = _displayCategoryName();
    final birthDate = _member?['birthDate'] as String?;
    final memberPaymentStatus = _member?['paymentStatus'];
    final membershipStatus = _memberStatus();
    final isMembershipSuspended = membershipStatus == 'suspended';
    final isMembershipInactive = membershipStatus == 'inactive';
    final partnershipApprovalStatus = _member?['partnershipApprovalStatus'] as String?;
    final isPartnershipApproved = partnershipApprovalStatus == 'approved';
    final isPartnershipPending = partnershipApprovalStatus == 'pending';
    final isPartnershipRejected = partnershipApprovalStatus == 'rejected';
    
    final isLate = memberPaymentStatus == 'late';
    final isPaid = memberPaymentStatus == 'paid';
    final isCancelledMonth = memberPaymentStatus == 'cancelled_month';
    final isPending = memberPaymentStatus == 'pending';

    final primaryColor = Theme.of(context).colorScheme.primary;
    Color paymentBadgeColor;
    String paymentBadgeText;
    
    if (isPartnershipApproved) {
      paymentBadgeText = 'Parceria';
      paymentBadgeColor = const Color(0xFFA78BFA);
    } else if (isMembershipSuspended) {
      paymentBadgeText = 'Pausado';
      paymentBadgeColor = Colors.blueGrey;
    } else if (isMembershipInactive) {
      paymentBadgeText = 'Inativo';
      paymentBadgeColor = Colors.grey;
    } else if (isPartnershipPending) {
      paymentBadgeText = 'Parceria Pendente';
      paymentBadgeColor = Colors.amber;
    } else if (isPaid) {
      paymentBadgeText = 'Em Dia';
      paymentBadgeColor = Colors.greenAccent;
    } else if (isLate) {
      paymentBadgeText = 'Atrasado';
      paymentBadgeColor = Colors.redAccent;
    } else if (isCancelledMonth) {
      paymentBadgeText = 'Cancelou/Mês';
      paymentBadgeColor = Colors.blueGrey;
    } else if (isPending) {
      paymentBadgeText = 'Pendente';
      paymentBadgeColor = Colors.amber;
    } else {
      paymentBadgeText = 'Admin';
      paymentBadgeColor = primaryColor;
    }

    String? formattedBirthDate;
    if (birthDate != null && birthDate.isNotEmpty) {
      try {
        final parts = birthDate.split('-');
        if (parts.length == 3) {
          formattedBirthDate = '${parts[2]}/${parts[1]}/${parts[0]}';
        } else {
          formattedBirthDate = birthDate;
        }
      } catch (_) {
        formattedBirthDate = birthDate;
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GlassContainer(
          borderRadius: BorderRadius.circular(24),
          blurSigma: 12,
          mobileWebBgColor: const Color(0xFF0F1115),
          nativeBgColor: const Color(0xFF0F1115).withOpacity(0.4),
          border: Border.all(
            color: Colors.white.withOpacity(0.08),
            width: 1,
          ),
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.center,
                children: [
                  Stack(
                    alignment: Alignment.bottomRight,
                    children: [
                      GestureDetector(
                        onTap: avatarUrl != null
                            ? () => _openProfilePhotoFullscreen(avatarUrl)
                            : _addProfilePicture,
                        child: Container(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: paymentBadgeColor.withOpacity(0.35),
                                blurRadius: 16,
                                spreadRadius: 2,
                              ),
                            ],
                            border: Border.all(
                              color: paymentBadgeColor.withOpacity(0.8),
                              width: 3,
                            ),
                          ),
                          child: CircleAvatar(
                            radius: 46,
                            backgroundColor: Colors.white10,
                            backgroundImage: avatarUrl != null
                                ? NetworkImage(avatarUrl)
                                : null,
                            child: avatarUrl == null
                                ? Icon(
                                    Icons.person_outline_rounded,
                                    size: 40,
                                    color: paymentBadgeColor,
                                  )
                                : null,
                          ),
                        ),
                      ),
                      GestureDetector(
                        onTap: _addProfilePicture,
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: primaryColor,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: const Color(0xFF0F1115),
                              width: 2,
                            ),
                          ),
                          child: const Icon(
                            Icons.camera_alt_outlined,
                            color: Colors.white,
                            size: 14,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (avatarUrl != null)
                    Positioned(
                      top: 0,
                      right: 0,
                      child: GestureDetector(
                        onTap: _removeProfilePicture,
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: Colors.redAccent,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: const Color(0xFF0F1115),
                              width: 2,
                            ),
                          ),
                          child: const Icon(
                            Icons.close_rounded,
                            color: Colors.white,
                            size: 14,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                _member?['name'] ?? 'Aluno',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 22,
                  letterSpacing: 0.5,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 14),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: primaryColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: primaryColor.withOpacity(0.3),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: primaryColor.withOpacity(0.05),
                          blurRadius: 8,
                          spreadRadius: 1,
                        ),
                      ],
                    ),
                    child: Text(
                      planName ?? 'Sem plano',
                      style: TextStyle(
                        color: primaryColor,
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  if (canViewMemberBilling(ref.watch(authNotifierProvider).currentUser)) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: paymentBadgeColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: paymentBadgeColor.withOpacity(0.3),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: paymentBadgeColor.withOpacity(0.05),
                          blurRadius: 8,
                          spreadRadius: 1,
                        ),
                      ],
                    ),
                    child: Text(
                      paymentBadgeText,
                      style: TextStyle(
                        color: paymentBadgeColor,
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  if (isPartnershipApproved ||
                      isPartnershipPending ||
                      isPartnershipRejected) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: isPartnershipApproved
                            ? const Color(0xFF8B5CF6).withOpacity(0.15)
                            : (isPartnershipPending
                                ? Colors.amber.withOpacity(0.15)
                                : Colors.redAccent.withOpacity(0.15)),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: isPartnershipApproved
                              ? const Color(0xFF8B5CF6).withOpacity(0.4)
                              : (isPartnershipPending
                                  ? Colors.amber.withOpacity(0.4)
                                  : Colors.redAccent.withOpacity(0.4)),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.handshake_outlined,
                            size: 14,
                            color: isPartnershipApproved
                                ? const Color(0xFFA78BFA)
                                : (isPartnershipPending
                                    ? Colors.amber
                                    : Colors.redAccent),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            isPartnershipApproved
                                ? 'Parceria'
                                : (isPartnershipPending
                                    ? 'Parceria Pendente'
                                    : 'Parceria Rejeitada'),
                            style: TextStyle(
                              color: isPartnershipApproved
                                  ? const Color(0xFFA78BFA)
                                  : (isPartnershipPending
                                      ? Colors.amber
                                      : Colors.redAccent),
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  ],
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        _buildInfoSection(
          whatsapp: contactWhatsapp,
          email: email,
          username: username,
          birthDate: formattedBirthDate,
          categoryName: categoryName,
          categoryTitle: _memberIsInstructor() ? 'Turmas que ministra' : 'Turma',
          planName: planName,
          partnershipApprovalStatus: partnershipApprovalStatus,
        ),
      ],
    );
  }

  Future<void> _launchUrl(String urlString) async {
    final uri = Uri.parse(urlString);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  void _openWhatsApp(String phone) {
    final cleanPhone = phone.replaceAll(RegExp(r'\D'), '');
    final targetPhone = cleanPhone.startsWith('55') ? cleanPhone : '55$cleanPhone';
    _launchUrl('https://wa.me/$targetPhone');
  }

  void _openDialer(String phone) {
    final cleanPhone = phone.replaceAll(RegExp(r'\D'), '');
    _launchUrl('tel:$cleanPhone');
  }

  void _openEmail(String email) {
    _launchUrl('mailto:$email');
  }

  Widget _buildInfoCard({
    required IconData icon,
    required String title,
    required String? value,
    required String emptyText,
    Color? accentColor,
    VoidCallback? onTap,
    bool copyable = false,
    bool highlight = false,
  }) {
    final primaryColor = Theme.of(context).colorScheme.primary;
    final isNotEmpty = value != null && value.isNotEmpty;
    final displayValue = isNotEmpty ? value : emptyText;
    final activeColor = accentColor ?? primaryColor;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: isNotEmpty && onTap != null ? onTap : null,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: highlight
                ? activeColor.withValues(alpha: 0.04)
                : Colors.white.withValues(alpha: 0.02),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: highlight
                  ? activeColor.withValues(alpha: 0.35)
                  : (isNotEmpty && onTap != null
                      ? activeColor.withValues(alpha: 0.15)
                      : Colors.white.withValues(alpha: 0.04)),
              width: 1,
            ),
            boxShadow: highlight
                ? [
                    BoxShadow(
                      color: activeColor.withValues(alpha: 0.05),
                      blurRadius: 8,
                      spreadRadius: 1,
                    )
                  ]
                : null,
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: activeColor.withValues(alpha: 0.08),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  icon,
                  size: 20,
                  color: isNotEmpty ? activeColor : Colors.white24,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: Colors.white38,
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      displayValue,
                      style: TextStyle(
                        color: isNotEmpty ? Colors.white : Colors.white24,
                        fontSize: 13,
                        fontWeight: isNotEmpty ? FontWeight.w600 : FontWeight.normal,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              if (isNotEmpty && onTap != null)
                Icon(
                  Icons.open_in_new_rounded,
                  size: 14,
                  color: activeColor.withValues(alpha: 0.5),
                )
              else if (isNotEmpty && copyable)
                IconButton(
                  icon: const Icon(Icons.copy_rounded, size: 14),
                  color: Colors.white38,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: value));
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('$title copiado para a área de transferência!'),
                        duration: const Duration(seconds: 2),
                      ),
                    );
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInfoSection({
    String? whatsapp,
    String? email,
    String? username,
    String? birthDate,
    String? categoryName,
    String categoryTitle = 'Turma',
    String? planName,
    String? partnershipApprovalStatus,
  }) {
    final isPartnershipApproved = partnershipApprovalStatus == 'approved';
    final isPartnershipPending = partnershipApprovalStatus == 'pending';

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth > 500;
        final double cardWidth = isWide 
            ? (constraints.maxWidth - 12) / 2 
            : constraints.maxWidth;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.only(left: 4, bottom: 12),
              child: Text(
                'Informações Pessoais',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                  letterSpacing: 0.5,
                ),
              ),
            ),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                SizedBox(
                  width: cardWidth,
                  child: _buildInfoCard(
                    icon: Icons.chat_bubble_outline_rounded,
                    title: 'WhatsApp',
                    value: whatsapp,
                    emptyText: 'Não informado',
                    accentColor: const Color(0xFF25D366),
                    onTap: whatsapp != null && whatsapp.isNotEmpty ? () => _openWhatsApp(whatsapp) : null,
                    copyable: true,
                  ),
                ),
                SizedBox(
                  width: cardWidth,
                  child: _buildInfoCard(
                    icon: Icons.email_outlined,
                    title: 'E-mail',
                    value: email,
                    emptyText: 'Não informado',
                    onTap: email != null && email.isNotEmpty ? () => _openEmail(email) : null,
                    copyable: true,
                  ),
                ),
                SizedBox(
                  width: cardWidth,
                  child: _buildInfoCard(
                    icon: Icons.alternate_email,
                    title: 'Usuário do App',
                    value: username != null && username.isNotEmpty ? '@$username' : null,
                    emptyText: 'Sem acesso ao app',
                    copyable: username != null && username.isNotEmpty,
                  ),
                ),
                SizedBox(
                  width: cardWidth,
                  child: _buildInfoCard(
                    icon: Icons.cake_outlined,
                    title: 'Data de Nascimento',
                    value: birthDate,
                    emptyText: 'Não informada',
                  ),
                ),
                SizedBox(
                  width: cardWidth,
                  child: _buildInfoCard(
                    icon: Icons.groups_outlined,
                    title: categoryTitle,
                    value: categoryName,
                    emptyText: 'Sem turma',
                  ),
                ),
                SizedBox(
                  width: cardWidth,
                  child: _buildInfoCard(
                    icon: Icons.card_membership_outlined,
                    title: 'Plano Ativo',
                    value: planName,
                    emptyText: 'Sem plano',
                    highlight: true,
                  ),
                ),
                if (isPartnershipApproved || isPartnershipPending)
                  SizedBox(
                    width: cardWidth,
                    child: _buildInfoCard(
                      icon: Icons.handshake_outlined,
                      title: 'Parceria',
                      value: isPartnershipApproved
                          ? 'Parceria Ativa (Isento)'
                          : 'Aguardando Aprovação',
                      emptyText: 'Não possui',
                      accentColor: isPartnershipApproved
                          ? const Color(0xFFA78BFA)
                          : Colors.amber,
                      highlight: true,
                    ),
                  ),
              ],
            ),
          ],
        );
      },
    );
  }

  Widget _buildFinancialSummary() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Padding(
              padding: EdgeInsets.only(left: 4),
              child: Text(
                'Histórico Financeiro',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                  letterSpacing: 0.5,
                ),
              ),
            ),
            IconButton(
              icon: Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.more_vert, color: Theme.of(context).colorScheme.primary, size: 18),
              ),
              onPressed: _showFinancialActionsModal,
              tooltip: 'Gerar cobrança',
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (_payments.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 24, horizontal: 8),
            child: Text(
              'Nenhum pagamento registrado.',
              style: TextStyle(color: Colors.white38, fontSize: 13),
            ),
          )
        else
          ListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: _payments.length,
            itemBuilder: (context, index) {
              final payment = _payments[index];
              final isLast = index == _payments.length - 1;
              return _buildTimelinePaymentItem(payment, isLast);
            },
          ),
      ],
    );
  }

  DateTime? _parsePaymentLocalDate(dynamic dueDateVal) {
    if (dueDateVal == null) return null;
    if (dueDateVal is int) {
      final dt = DateTime.fromMillisecondsSinceEpoch(dueDateVal, isUtc: true);
      return DateTime(dt.year, dt.month, dt.day);
    }
    if (dueDateVal is String) {
      final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})').firstMatch(dueDateVal);
      if (match != null) {
        return DateTime(
          int.parse(match.group(1)!),
          int.parse(match.group(2)!),
          int.parse(match.group(3)!),
        );
      }
      final parsed = DateTime.tryParse(dueDateVal);
      if (parsed != null) {
        return DateTime(parsed.year, parsed.month, parsed.day);
      }
    }
    return null;
  }

  String _formatDateOnly(DateTime date) {
    final year = date.year.toString().padLeft(4, '0');
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '$year-$month-$day';
  }

  Widget _buildTimelinePaymentItem(dynamic payment, bool isLast) {
    final primaryColor = Theme.of(context).colorScheme.primary;
    final status = payment['status'] ?? 'pending';
    final type = payment['type'] as String?;
    final isDaily = type == 'daily';
    final num amount = payment['expectedAmount'] is num
        ? payment['expectedAmount']
        : (payment['amount'] is num ? payment['amount'] : 0.0);

    String date = 'Sem data';
    if (payment['dueDate'] != null) {
      final parsed = _parsePaymentLocalDate(payment['dueDate']);
      if (parsed != null) {
        date = DateFormat('dd/MM/yyyy').format(parsed);
      }
    }

    Color statusColor = Colors.orange;
    String statusText = 'Pendente';
    if (status == 'paid') {
      statusColor = Colors.greenAccent;
      statusText = 'Pago';
    } else if (status == 'late') {
      statusColor = Colors.redAccent;
      statusText = 'Atrasado';
    } else if (status == 'cancelled') {
      statusColor = Colors.blueGrey;
      statusText = 'Cancelado';
    }

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Linha de tempo vertical à esquerda
          SizedBox(
            width: 32,
            child: Column(
              children: [
                // Ponto indicador (Dot brilhante)
                Container(
                  width: 14,
                  height: 14,
                  margin: const EdgeInsets.only(top: 18),
                  decoration: BoxDecoration(
                    color: statusColor,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: statusColor.withValues(alpha: 0.5),
                        blurRadius: 10,
                        spreadRadius: 2,
                      ),
                    ],
                    border: Border.all(
                      color: Colors.black,
                      width: 2,
                    ),
                  ),
                ),
                // Linha vertical conectora
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 2,
                      color: Colors.white.withValues(alpha: 0.08),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          // Card de dados do lado direito
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () async {
                    final updated = await Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => AdminInvoiceDetailPage(
                          payment: Map<String, dynamic>.from(payment),
                          studentName: _member?['name'] ?? 'Aluno',
                        ),
                      ),
                    );
                    if (updated == true && mounted) {
                      _loadMemberData();
                    }
                  },
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.02),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.05),
                        width: 1,
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text(
                                    'Vencimento: $date',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  if (isDaily) ...[
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: primaryColor.withValues(alpha: 0.15),
                                        borderRadius: BorderRadius.circular(6),
                                        border: Border.all(
                                          color: primaryColor.withValues(alpha: 0.4),
                                        ),
                                      ),
                                      child: Text(
                                        'Diária',
                                        style: TextStyle(
                                          color: primaryColor,
                                          fontSize: 9,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'R\$ ${amount.toStringAsFixed(2)}',
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: statusColor.withValues(alpha: 0.08),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: statusColor.withValues(alpha: 0.25),
                                  width: 1,
                                ),
                              ),
                              child: Text(
                                statusText,
                                style: TextStyle(
                                  color: statusColor,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 10,
                                  letterSpacing: 0.2,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            const Icon(
                              Icons.arrow_forward_ios_rounded,
                              color: Colors.white24,
                              size: 14,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
