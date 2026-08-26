import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:http/http.dart' as http;
import '../../core/auth/auth_provider.dart';
import '../../core/config/client_config.dart';
import 'member_form_page.dart';
import 'admin_invoice_detail_page.dart';
import 'package:go_router/go_router.dart';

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
  List<dynamic> _attendance = [];
  Map<String, dynamic>? _ct;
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
        client.query('attendance:listByStudentId', {
          'token': token,
          'studentId': widget.memberId,
        }),
        client.query('cts:getMyCT', {
          'token': token,
        }),
      ]);

      if (mounted) {
        setState(() {
          _member = results[0];
          _payments = results[1] ?? [];
          _attendance = results[2] ?? [];
          _ct = results[3] as Map<String, dynamic>?;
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

  Future<void> _showCouponSelector() async {
    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;

      if (token == null) throw Exception('Sessão expirada.');

      final coupons = await client.query('discountCoupons:listActiveByCT', {
        'token': token,
      });

      if (!mounted) return;

      if (coupons == null || coupons.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Nenhum cupom disponível.')),
        );
        return;
      }

      final selectedCoupon = await showModalBottomSheet<dynamic>(
        context: context,
        useRootNavigator: true,
        backgroundColor: const Color(0xFF09090B),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        builder: (context) => Container(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Selecionar Cupom de Desconto',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 18,
                ),
              ),
              const SizedBox(height: 20),
              ...coupons.map(
                (c) => Material(color: Colors.transparent, child: ListTile(
                  title: Text(
                    c['code'],
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  subtitle: Text(
                    c['discountType'] == 'percentage'
                        ? '${c['discountValue']}% de desconto'
                        : 'R\$ ${c['discountValue']} de desconto',
                    style: const TextStyle(color: Colors.white54),
                  ),
                  onTap: () =>
                      context.pop(Map<String, dynamic>.from(c)),
                )),
              ),
            ],
          ),
        ),
      );

      if (selectedCoupon != null) {
        if (mounted) setState(() => _isLoading = true);
        await client.mutation('members:applyCouponToStudent', {
          'token': token,
          'studentId': widget.memberId,
          'couponCode': selectedCoupon['code'],
        });
        if (mounted) _loadMemberData();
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

      // 3. Update student avatar with storageId
      await client.mutation('members:updateStudentAvatarByStudentId', {
        'token': token,
        'studentId': widget.memberId,
        'storageId': storageId,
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

        await client.mutation('members:updateStudent', {
          'token': token,
          'id': widget.memberId,
          'password': passwordController.text.trim(),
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

  /// Re-reconcilia o status financeiro de todos os alunos do CT,
  /// corrigindo casos onde um status desatualizado ficou gravado no banco.
  Future<void> _repairThisStudentStatus() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF09090B),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Sincronizar Status',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        content: const Text(
          'Isso vai recalcular o status financeiro com base '
          'nas faturas atuais deste aluno.\n\n'
          'Use quando o status estiver desatualizado — por exemplo, '
          'aparecendo como atrasado após uma fatura ser cancelada.',
          style: TextStyle(color: Colors.white70, height: 1.5),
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
              backgroundColor: Theme.of(context).colorScheme.primary,
              foregroundColor: Colors.black,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: const Text(
              'Sincronizar',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _isLoading = true);

    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;

      if (token == null) throw Exception('Sessão expirada.');

      await client.mutation('payments:repairStudentPaymentStatuses', {
        'token': token,
      });

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Status sincronizado com sucesso!'),
          backgroundColor: Colors.green,
        ),
      );
      await _loadMemberData();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Erro: ${e.toString().replaceAll('Exception: ', '')}'),
          backgroundColor: Colors.red,
        ),
      );
      setState(() => _isLoading = false);
    }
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

                                final formattedDueDate = DateFormat('yyyy-MM-dd').format(selectedDueDate);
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
        title: Text(name),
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
            onPressed: _deleteStudent,
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildProfileCard(),
            const SizedBox(height: 24),
            _buildActionButtons(),
            const SizedBox(height: 24),
            _buildModalitiesCard(),
            const SizedBox(height: 24),
            _buildFinancialSummary(),
            const SizedBox(height: 24),
            _buildAttendanceHistory(),
          ],
        ),
      ),
    );
  }

  Widget _buildModalitiesCard() {
    final availableModalities =
        (_ct?['modalities'] as List<dynamic>?)?.cast<String>() ?? [];
    final currentModalities =
        (_member?['modalities'] as List<dynamic>?)?.cast<String>() ?? [];

    if (availableModalities.isEmpty) {
      return const SizedBox.shrink();
    }

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: Colors.white.withValues(alpha: 0.05),
        ),
      ),
      color: Theme.of(context).colorScheme.surface,
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Modalidades Matriculadas',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: availableModalities.map((modality) {
                final isSelected = currentModalities.contains(modality);
                return FilterChip(
                  label: Text(modality),
                  selected: isSelected,
                  onSelected: (selected) async {
                    final newModalities = List<String>.from(currentModalities);
                    if (selected) {
                      newModalities.add(modality);
                    } else {
                      newModalities.remove(modality);
                    }
                    setState(() {
                      _member?['modalities'] = newModalities;
                    });
                    
                    try {
                      final authProvider = ref.read(authNotifierProvider.notifier);
                      final token = await authProvider.authService.getToken();
                      if (token == null) return;
                      await authProvider.authService.client.mutation('members:updateStudent', {
                        'token': token,
                        'id': widget.memberId,
                        'modalities': newModalities,
                      });
                    } catch (e) {
                      debugPrint('Erro ao atualizar modalidades: $e');
                      // Revert on error
                      setState(() {
                        _member?['modalities'] = currentModalities;
                      });
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Erro ao atualizar modalidade: $e')),
                        );
                      }
                    }
                  },
                  selectedColor: ClientConfig.primaryColor.withValues(alpha: 0.2),
                  checkmarkColor: ClientConfig.primaryColor,
                  labelStyle: TextStyle(
                    color: isSelected ? ClientConfig.primaryColor : Colors.white70,
                    fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                  ),
                  backgroundColor: const Color(0xFF2C2C2C),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                    side: BorderSide(
                      color: isSelected
                          ? ClientConfig.primaryColor
                          : Colors.transparent,
                    ),
                  ),
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProfileCard() {
    final avatarUrl = _member?['avatarUrl'];
    final email = _member?['email'] as String?;
    final phone = _member?['phone'] as String?;
    final whatsapp = _member?['whatsapp'] as String?;
    final planName = _member?['planName'] as String?;
    final categoryName = _member?['categoryName'] as String?;
    final birthDate = _member?['birthDate'] as String?;
    final memberPaymentStatus = _member?['paymentStatus'];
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
        Card(
          color: const Color(0xFF09090B),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  alignment: Alignment.center,
                  children: [
                    GestureDetector(
                      onTap: _addProfilePicture,
                      child: Stack(
                        alignment: Alignment.bottomRight,
                        children: [
                          CircleAvatar(
                            radius: 50,
                            backgroundColor:
                                primaryColor.withValues(alpha: 0.1),
                            backgroundImage: avatarUrl != null
                                ? NetworkImage(avatarUrl)
                                : null,
                            child: avatarUrl == null
                                ? Icon(
                                    Icons.person,
                                    size: 50,
                                    color: primaryColor,
                                  )
                                : null,
                          ),
                          Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: primaryColor,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: const Color(0xFF09090B),
                                width: 2,
                              ),
                            ),
                            child: const Icon(
                              Icons.camera_alt,
                              color: Colors.white,
                              size: 14,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (avatarUrl != null)
                      Positioned(
                        top: 0,
                        right: 0,
                        child: GestureDetector(
                          onTap: _removeProfilePicture,
                          child: Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: Colors.redAccent,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: const Color(0xFF09090B),
                                width: 2,
                              ),
                            ),
                            child: const Icon(
                              Icons.close,
                              color: Colors.white,
                              size: 14,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  _member?['name'] ?? 'Aluno',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 20,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: primaryColor.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: primaryColor.withValues(alpha: 0.3),
                        ),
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
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: paymentBadgeColor.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: paymentBadgeColor.withValues(alpha: 0.3),
                        ),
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
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: isPartnershipApproved
                              ? const Color(0xFF8B5CF6).withValues(alpha: 0.15)
                              : (isPartnershipPending
                                  ? Colors.amber.withValues(alpha: 0.15)
                                  : Colors.redAccent.withValues(alpha: 0.15)),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: isPartnershipApproved
                                ? const Color(0xFF8B5CF6).withValues(alpha: 0.4)
                                : (isPartnershipPending
                                    ? Colors.amber.withValues(alpha: 0.4)
                                    : Colors.redAccent.withValues(alpha: 0.4)),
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
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        _buildInfoSection(
          phone: phone,
          whatsapp: whatsapp,
          email: email,
          birthDate: formattedBirthDate,
          categoryName: categoryName,
          planName: planName,
          partnershipApprovalStatus: partnershipApprovalStatus,
        ),
      ],
    );
  }

  Widget _buildInfoSection({
    String? phone,
    String? whatsapp,
    String? email,
    String? birthDate,
    String? categoryName,
    String? planName,
    String? partnershipApprovalStatus,
  }) {
    final isPartnershipApproved = partnershipApprovalStatus == 'approved';
    final isPartnershipPending = partnershipApprovalStatus == 'pending';
    final isPartnershipRejected = partnershipApprovalStatus == 'rejected';

    return Card(
      color: const Color(0xFF09090B),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Informações',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
            ),
            const SizedBox(height: 12),
            _buildInfoRow(
              icon: Icons.phone_outlined,
              label: 'Telefone',
              value: phone,
              emptyText: 'Não informado',
              copyable: true,
            ),
            _buildInfoDivider(),
            _buildInfoRow(
              icon: Icons.chat_bubble_outline,
              label: 'WhatsApp',
              value: whatsapp,
              emptyText: 'Não informado',
              copyable: true,
            ),
            _buildInfoDivider(),
            _buildInfoRow(
              icon: Icons.email_outlined,
              label: 'E-mail',
              value: email,
              emptyText: 'Não informado',
            ),
            _buildInfoDivider(),
            _buildInfoRow(
              icon: Icons.cake_outlined,
              label: 'Data de Nascimento',
              value: birthDate,
              emptyText: 'Não informada',
            ),
            _buildInfoDivider(),
            _buildInfoRow(
              icon: Icons.groups_outlined,
              label: 'Turma',
              value: categoryName,
              emptyText: 'Sem turma',
            ),
            _buildInfoDivider(),
            _buildInfoRow(
              icon: Icons.card_membership_outlined,
              label: 'Plano',
              value: planName,
              emptyText: 'Sem plano',
              highlight: true,
            ),
            _buildInfoDivider(),
            _buildInfoRow(
              icon: Icons.handshake_outlined,
              label: 'Parceria',
              value: isPartnershipApproved
                  ? 'Parceria Ativa (Isento)'
                  : (isPartnershipPending
                      ? 'Aguardando Aprovação'
                      : (isPartnershipRejected ? 'Rejeitada' : null)),
              emptyText: 'Não possui',
              highlight: isPartnershipApproved || isPartnershipPending,
              highlightColor: isPartnershipApproved
                  ? const Color(0xFFA78BFA)
                  : (isPartnershipPending ? Colors.amber : null),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow({
    required IconData icon,
    required String label,
    required String? value,
    required String emptyText,
    bool highlight = false,
    Color? highlightColor,
    bool copyable = false,
  }) {
    final activeHighlightColor = highlightColor ?? Theme.of(context).colorScheme.primary;
    final hasValue = value != null && value.isNotEmpty;
    final textColor = hasValue
        ? (highlight ? activeHighlightColor : Colors.white)
        : Colors.white38;
    final iconColor =
        highlight && hasValue ? activeHighlightColor : Colors.white54;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: (highlight && hasValue)
                  ? activeHighlightColor.withValues(alpha: 0.1)
                  : Colors.white.withValues(alpha: 0.05),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: iconColor, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    color: Colors.white38,
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    letterSpacing: 0.5,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  hasValue ? value : emptyText,
                  style: TextStyle(
                    color: textColor,
                    fontSize: 14,
                    fontWeight: highlight && hasValue
                        ? FontWeight.bold
                        : FontWeight.normal,
                  ),
                ),
              ],
            ),
          ),
          if (copyable && hasValue) ...[
            const SizedBox(width: 8),
            IconButton(
              icon: const Icon(Icons.copy_rounded, color: Colors.white54, size: 18),
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: value));
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('$label copiado com sucesso!'),
                      duration: const Duration(seconds: 2),
                      behavior: SnackBarBehavior.floating,
                      backgroundColor: Colors.grey[900],
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  );
                }
              },
              constraints: const BoxConstraints(),
              padding: const EdgeInsets.all(8),
              splashRadius: 20,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildInfoDivider() {
    return Divider(
      color: Colors.white.withValues(alpha: 0.05),
      height: 1,
      thickness: 1,
    );
  }

  Widget _buildActionButtons() {
    final partnershipApprovalStatus =
        _member?['partnershipApprovalStatus'] as String?;
    final isPartnershipApproved = partnershipApprovalStatus == 'approved';
    final isPartnershipPending = partnershipApprovalStatus == 'pending';
    final primaryColor = Theme.of(context).colorScheme.primary;

    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: [
        _buildActionButton(
          label: 'Gerar Diária',
          icon: Icons.today_rounded,
          onTap: _showGenerateDailyDialog,
          color: primaryColor,
        ),
        _buildActionButton(
          label: 'Redefinir Senha',
          icon: Icons.lock_outline,
          onTap: _resetPassword,
        ),
        _buildActionButton(
          label: 'Aplicar Cupom',
          icon: Icons.confirmation_number_outlined,
          onTap: _showCouponSelector,
        ),

        if (isPartnershipPending) ...[
          _buildActionButton(
            label: 'Aprovar Parceria',
            icon: Icons.check_circle_outline,
            onTap: _approvePartnership,
            color: Colors.greenAccent,
          ),
          _buildActionButton(
            label: 'Rejeitar Parceria',
            icon: Icons.cancel_outlined,
            onTap: _removePartnership,
            color: Colors.redAccent,
          ),
        ] else if (isPartnershipApproved) ...[
          _buildActionButton(
            label: 'Remover Parceria',
            icon: Icons.heart_broken_outlined,
            onTap: _removePartnership,
            color: Colors.redAccent,
          ),
        ] else ...[
          _buildActionButton(
            label: 'Tornar Parceria',
            icon: Icons.handshake_outlined,
            onTap: _convertToPartnership,
            color: const Color(0xFFA78BFA),
          ),
        ],
        _buildActionButton(
          label: 'Sincronizar Status',
          icon: Icons.sync_problem_rounded,
          onTap: _repairThisStudentStatus,
          color: primaryColor,
        ),
      ],
    );
  }

  Widget _buildActionButton({
    required String label,
    required IconData icon,
    required VoidCallback onTap,
    Color? color,
  }) {
    final effectiveColor = color ?? Colors.white70;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: color != null
              ? color.withValues(alpha: 0.08)
              : Colors.white.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: color != null
                ? color.withValues(alpha: 0.25)
                : Colors.white.withValues(alpha: 0.05),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: effectiveColor, size: 18),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                color: effectiveColor,
                fontSize: 13,
                fontWeight: color != null ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFinancialSummary() {
    final primaryColor = Theme.of(context).colorScheme.primary;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Financeiro',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 18,
              ),
            ),
            Row(
              children: [
                InkWell(
                  onTap: _showGenerateInvoiceDialog,
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: primaryColor.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: primaryColor.withValues(alpha: 0.3),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.add, color: primaryColor, size: 16),
                        const SizedBox(width: 4),
                        Text(
                          'Gerar Fatura',
                          style: TextStyle(
                            color: primaryColor,
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (_payments.isEmpty)
          const Text(
            'Nenhum pagamento registrado.',
            style: TextStyle(color: Colors.white38),
          )
        else
          ..._payments.map((p) => _buildPaymentItem(p)),
      ],
    );
  }

  Widget _buildPaymentItem(dynamic payment) {
    final primaryColor = Theme.of(context).colorScheme.primary;
    final status = payment['status'] ?? 'pending';
    final type = payment['type'] as String?;
    final isDaily = type == 'daily';
    final num amount = payment['expectedAmount'] is num
        ? payment['expectedAmount']
        : (payment['amount'] is num ? payment['amount'] : 0.0);

    String date = 'Sem data';
    if (payment['dueDate'] != null) {
      final dueDateVal = payment['dueDate'];
      if (dueDateVal is int) {
        date = DateFormat(
          'dd/MM/yyyy',
        ).format(DateTime.fromMillisecondsSinceEpoch(dueDateVal));
      } else if (dueDateVal is String) {
        final parsed = DateTime.tryParse(dueDateVal);
        if (parsed != null) {
          date = DateFormat('dd/MM/yyyy').format(parsed);
        } else {
          date = dueDateVal;
        }
      }
    }

    Color statusColor = Colors.orange;
    String statusText = 'Pendente';
    if (status == 'paid') {
      statusColor = Colors.green;
      statusText = 'Pago';
    } else if (status == 'late') {
      statusColor = Colors.redAccent;
      statusText = 'Atrasado';
    } else if (status == 'cancelled') {
      statusColor = Colors.blueGrey;
      statusText = 'Cancelado';
    }

    return Card(
      color: const Color(0xFF09090B),
      margin: const EdgeInsets.only(bottom: 8),
      child: Material(color: Colors.transparent, child: ListTile(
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
        title: Row(
          children: [
            Text(
              'Vencimento: $date',
              style: const TextStyle(color: Colors.white, fontSize: 14),
            ),
            if (isDaily) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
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
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ],
        ),
        subtitle: Text(
          'R\$ ${amount.toStringAsFixed(2)}',
          style: const TextStyle(color: Colors.white54),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: statusColor.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                statusText,
                style: TextStyle(
                  color: statusColor,
                  fontWeight: FontWeight.bold,
                  fontSize: 10,
                ),
              ),
            ),
            const SizedBox(width: 8),
            const Icon(
              Icons.arrow_forward_ios,
              color: Colors.white24,
              size: 14,
            ),
          ],
        ),
      )),
    );
  }

  Widget _buildAttendanceHistory() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Presença',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
        ),
        const SizedBox(height: 12),
        if (_attendance.isEmpty)
          const Text(
            'Nenhuma presença registrada.',
            style: TextStyle(color: Colors.white38),
          )
        else
          ..._attendance.take(5).map((a) => _buildAttendanceItem(a)),
      ],
    );
  }

  Widget _buildAttendanceItem(dynamic attendance) {
    final date = attendance['_creationTime'] != null
        ? DateFormat('dd/MM/yyyy HH:mm').format(
            DateTime.fromMillisecondsSinceEpoch(
              attendance['_creationTime'].toInt(),
            ),
          )
        : 'Sem data';

    return Card(
      color: const Color(0xFF09090B),
      margin: const EdgeInsets.only(bottom: 8),
      child: Material(color: Colors.transparent, child: ListTile(
        leading: const Icon(Icons.check_circle, color: Colors.green, size: 20),
        title: Text(
          date,
          style: const TextStyle(color: Colors.white, fontSize: 14),
        ),
      )),
    );
  }
}
