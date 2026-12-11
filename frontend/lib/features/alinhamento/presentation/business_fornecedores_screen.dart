import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/auth/auth_service.dart';
import '../../../core/network/convex_client.dart';
import '../../../core/utils/url_helper.dart';
import 'alinhamento_theme.dart';
import 'business_fornecedor_pages.dart';

const Color _supCyan = Color(0xFF00E5FF);
const Color _supEmerald = Color(0xFF10B981);
const Color _supPurple = Color(0xFFA855F7);
const Color _supAmber = Color(0xFFF59E0B);
const Color _supPink = Color(0xFFEC4899);
const Color _supCard = Color(0xFF101218);

class BusinessFornecedoresScreen extends ConsumerStatefulWidget {
  const BusinessFornecedoresScreen({super.key});

  @override
  ConsumerState<BusinessFornecedoresScreen> createState() =>
      _BusinessFornecedoresScreenState();
}

class _BusinessFornecedoresScreenState
    extends ConsumerState<BusinessFornecedoresScreen> {
  final _searchCtrl = TextEditingController();
  List<Map<String, dynamic>> _suppliers = [];
  bool _isLoading = true;
  String? _errorMessage;
  String _selectedCategory = 'Todos';
  bool _gridMode = true;
  final Map<String, Map<String, int>> _cartQtyBySupplier = {};

  double _parsePrice(String raw) {
    final clean = raw.trim().replaceAll('R\$', '').replaceAll(' ', '').replaceAll(',', '.');
    return double.tryParse(clean) ?? 0.0;
  }

  double _asDouble(dynamic v) {
    if (v is num) return v.toDouble();
    if (v is String) return _parsePrice(v);
    return 0.0;
  }

  String _fmtBrl(num value) => 'R\$ ${value.toStringAsFixed(2).replaceAll('.', ',')}';

  List<Map<String, dynamic>> _parseItems(dynamic raw) {
    if (raw is! List) return <Map<String, dynamic>>[];
    return raw.whereType<Map>().map((m) {
      final map = Map<String, dynamic>.from(m);
      final rawQty = map['quantidade'];
      final qty = rawQty is num
          ? (rawQty.toInt() > 0 ? rawQty.toInt() : 1)
          : (int.tryParse(rawQty?.toString() ?? '') ?? 1);
      return <String, dynamic>{
        'id': map['id']?.toString() ?? 'item_${map['nome']}',
        'nome': map['nome']?.toString() ?? '',
        'preco': _asDouble(map['preco']),
        'quantidade': qty > 0 ? qty : 1,
        'link': map['link']?.toString().trim() ?? '',
        'imagemUrl': map['imagemUrl']?.toString() ?? '',
      };
    }).where((m) => (m['nome'] as String).isNotEmpty).toList();
  }

  Future<String?> _pickAndUploadProductImage() async {
    final file = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (file == null) return null;
    final bytes = await file.readAsBytes();
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('auth_jwt_token') ?? '';
    return ref.read(authServiceProvider).uploadFile(
          token: token,
          fileBytes: bytes,
          filename: file.name,
        );
  }

  void _showExpandedImage(String url, String title) {
    final normalized = normalizeUrl(url);
    if (normalized.isEmpty) return;
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.black87,
        insetPadding: const EdgeInsets.all(20),
        child: Stack(
          children: [
            ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: 920,
                maxHeight: MediaQuery.sizeOf(ctx).height * 0.85,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            title,
                            style: alnText(14, weight: FontWeight.w700),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.pop(ctx),
                          icon: const Icon(Icons.close_rounded, color: Colors.white),
                        ),
                      ],
                    ),
                  ),
                  Flexible(
                    child: InteractiveViewer(
                      minScale: 0.8,
                      maxScale: 4.5,
                      child: Image.network(
                        normalized,
                        fit: BoxFit.contain,
                        errorBuilder: (_, _, _) => const Padding(
                          padding: EdgeInsets.all(32),
                          child: Icon(Icons.broken_image_outlined,
                              color: Colors.white54, size: 48),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  static const _quickCategories = [
    ('Infra & Cloud', Icons.cloud_rounded, _supCyan),
    ('Hardware & IoT', Icons.memory_rounded, _supAmber),
    ('Marketing & Ads', Icons.campaign_rounded, _supPink),
    ('Contábil & Jurídico', Icons.gavel_rounded, _supPurple),
    ('Design & Mídia', Icons.palette_rounded, _supEmerald),
    ('Logística & Frete', Icons.local_shipping_rounded, Color(0xFF38BDF8)),
  ];

  @override
  void initState() {
    super.initState();
    _fetchSuppliers();
    _searchCtrl.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _fetchSuppliers() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final masterClient = ref.read(convexClientProvider);
      final result = await masterClient.query('fga_suppliers:list', {});
      final parsed = (result as List? ?? [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      if (mounted) setState(() => _suppliers = parsed);
    } catch (e) {
      if (mounted) {
        setState(() => _errorMessage = 'Falha ao buscar fornecedores: $e');
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Color _categoryColor(String category) {
    final lower = category.toLowerCase();
    if (lower.contains('infra') || lower.contains('cloud') || lower.contains('ti') || lower.contains('hosped')) {
      return _supCyan;
    }
    if (lower.contains('hard') || lower.contains('rastreador') || lower.contains('iot') || lower.contains('chip')) {
      return _supAmber;
    }
    if (lower.contains('mark') || lower.contains('ads') || lower.contains('traf')) {
      return _supPink;
    }
    if (lower.contains('contab') || lower.contains('jur') || lower.contains('adv')) {
      return _supPurple;
    }
    if (lower.contains('design') || lower.contains('midia') || lower.contains('video')) {
      return _supEmerald;
    }
    final palette = [_supCyan, _supEmerald, _supPurple, _supAmber, _supPink];
    final idx = category.isEmpty ? 0 : category.codeUnits.fold(0, (a, b) => a + b) % palette.length;
    return palette[idx];
  }

  String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
    if (parts.isEmpty) return 'FN';
    if (parts.length == 1) return parts.first.substring(0, parts.first.length >= 2 ? 2 : 1).toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  void _copy(String value, String label) {
    Clipboard.setData(ClipboardData(text: value));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$label copiado: $value'),
        backgroundColor: _supEmerald,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _openWhatsApp(String phone) async {
    final digits = phone.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) return;
    final withCountry = digits.length <= 11 ? '55$digits' : digits;
    final uri = Uri.parse('https://wa.me/$withCountry');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  Future<void> _openEmail(String email) async {
    final uri = Uri.parse('mailto:${email.trim()}');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    }
  }

  Future<void> _openLink(String raw) async {
    var trimmed = raw.trim();
    if (trimmed.isEmpty) return;
    if (!trimmed.startsWith('http://') && !trimmed.startsWith('https://')) {
      trimmed = 'https://$trimmed';
    }
    final uri = Uri.tryParse(trimmed);
    if (uri != null && await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  Future<void> _deleteSupplier(Map<String, dynamic> supplier) async {
    final id = supplier['_id']?.toString() ?? '';
    final nome = supplier['nome']?.toString() ?? 'este fornecedor';
    if (id.isEmpty) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _supCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: Colors.redAccent.withValues(alpha: 0.35)),
        ),
        title: Text('Remover fornecedor?', style: alnText(16, weight: FontWeight.w800)),
        content: Text(
          'Deseja excluir "$nome" da sua base operacional?',
          style: alnText(13, color: kAlnTextSec),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Excluir'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;
    try {
      final masterClient = ref.read(convexClientProvider);
      await masterClient.mutation('fga_suppliers:delete', {'supplierId': id});
      await _fetchSuppliers();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Fornecedor "$nome" removido.'),
            backgroundColor: _supCard,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Falha ao excluir: $e'), backgroundColor: Colors.redAccent),
        );
      }
    }
  }

  Future<void> _openSupplierDetail(Map<String, dynamic> supplier) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => BusinessFornecedorDetailScreen(supplier: supplier),
      ),
    );
    if (changed == true) {
      await _fetchSuppliers();
    }
  }

  Future<void> _openSupplierModal({
    Map<String, dynamic>? existing,
    String? presetCategory,
  }) async {
    final saved = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute(
        builder: (_) => BusinessFornecedorEditScreen(
          existing: existing,
          presetCategory: presetCategory,
        ),
      ),
    );
    if (saved != null) {
      await _fetchSuppliers();
    }
  }

  Future<void> _legacyOpenSupplierModal({
    Map<String, dynamic>? existing,
    String? presetCategory,
  }) async {
    final formKey = GlobalKey<FormState>();
    final nomeCtrl = TextEditingController(text: existing?['nome']?.toString() ?? '');
    final docCtrl = TextEditingController(text: existing?['documento']?.toString() ?? '');
    final telCtrl = TextEditingController(text: existing?['telefone']?.toString() ?? '');
    final emailCtrl = TextEditingController(text: existing?['email']?.toString() ?? '');
    final catCtrl = TextEditingController(
      text: existing?['categoria']?.toString() ?? presetCategory ?? '',
    );
    final endCtrl = TextEditingController(text: existing?['endereco']?.toString() ?? '');
    final linkCtrl = TextEditingController(text: existing?['link']?.toString() ?? '');
    final freteRaw = _asDouble(existing?['freteFixo'] ?? existing?['frete_fixo']);
    final freteCtrl = TextEditingController(
      text: freteRaw > 0 ? freteRaw.toStringAsFixed(2).replaceAll('.', ',') : '',
    );
    final obsCtrl = TextEditingController(text: existing?['observacoes']?.toString() ?? '');
    final itemNomeCtrl = TextEditingController();
    final itemPrecoCtrl = TextEditingController();
    final items = _parseItems(existing?['itens']);
    String pendingImageUrl = '';
    bool uploadingImage = false;
    bool saving = false;

    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: !saving,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final isEdit = existing != null;
          return Dialog(
            backgroundColor: Colors.transparent,
            insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
            child: Container(
              constraints: BoxConstraints(
                maxWidth: 640,
                maxHeight: MediaQuery.sizeOf(ctx).height * 0.9,
              ),
              decoration: BoxDecoration(
                color: const Color(0xFF0E1118),
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: _supCyan.withValues(alpha: 0.35)),
                boxShadow: [
                  BoxShadow(
                    color: _supCyan.withValues(alpha: 0.14),
                    blurRadius: 36,
                    offset: const Offset(0, 14),
                  ),
                ],
              ),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: _supCyan.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(
                              isEdit ? Icons.edit_note_rounded : Icons.local_shipping_rounded,
                              color: _supCyan,
                              size: 22,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  isEdit ? 'Editar Fornecedor' : 'Novo Fornecedor Estratégico',
                                  style: alnText(17, weight: FontWeight.w800),
                                ),
                                Text(
                                  'Centralize contatos, CNPJ, categoria e observações operacionais.',
                                  style: alnText(12, color: kAlnTextSec),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            onPressed: saving ? null : () => Navigator.pop(ctx, false),
                            icon: const Icon(Icons.close_rounded, color: Colors.white54),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      Text('Categoria rápida', style: alnText(11.5, color: kAlnTextSec, weight: FontWeight.w700)),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final (label, icon, color) in _quickCategories)
                            InkWell(
                              borderRadius: BorderRadius.circular(20),
                              onTap: () => setModalState(() => catCtrl.text = label),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                decoration: BoxDecoration(
                                  color: catCtrl.text == label
                                      ? color.withValues(alpha: 0.22)
                                      : Colors.white.withValues(alpha: 0.04),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: catCtrl.text == label ? color : Colors.white12,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(icon, size: 13, color: color),
                                    const SizedBox(width: 5),
                                    Text(
                                      label,
                                      style: alnText(
                                        11.5,
                                        color: catCtrl.text == label ? Colors.white : kAlnTextSec,
                                        weight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            flex: 3,
                            child: _modalField(
                              ctrl: nomeCtrl,
                              label: 'Nome / Razão Social *',
                              icon: Icons.business_rounded,
                              validator: (v) => (v == null || v.trim().isEmpty)
                                  ? 'Informe o nome do fornecedor'
                                  : null,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            flex: 2,
                            child: _modalField(
                              ctrl: docCtrl,
                              label: 'CNPJ / CPF',
                              icon: Icons.badge_outlined,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: _modalField(
                              ctrl: telCtrl,
                              label: 'Telefone / WhatsApp',
                              icon: Icons.phone_rounded,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _modalField(
                              ctrl: emailCtrl,
                              label: 'E-mail',
                              icon: Icons.alternate_email_rounded,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      _modalField(
                        ctrl: catCtrl,
                        label: 'Categoria / Produto Fornecido',
                        icon: Icons.category_rounded,
                      ),
                      const SizedBox(height: 12),
                      _modalField(
                        ctrl: endCtrl,
                        label: 'Endereço / Cidade',
                        icon: Icons.location_on_outlined,
                      ),
                      const SizedBox(height: 12),
                      _modalField(
                        ctrl: linkCtrl,
                        label: 'Link (Site, Catálogo, Lista Mercado Livre...)',
                        icon: Icons.link_rounded,
                      ),
                      const SizedBox(height: 12),
                      _modalField(
                        ctrl: freteCtrl,
                        label: 'Frete único por pedido (R\$ — não multiplica por item)',
                        icon: Icons.local_shipping_outlined,
                      ),
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.03),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: Colors.white12),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(Icons.inventory_2_outlined, size: 16, color: _supCyan),
                                const SizedBox(width: 8),
                                Text(
                                  'Itens & Valores deste Fornecedor (${items.length})',
                                  style: alnText(12.5, weight: FontWeight.w700),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            if (items.isNotEmpty) ...[
                              for (int i = 0; i < items.length; i++)
                                Builder(builder: (_) {
                                  final img = items[i]['imagemUrl']?.toString() ?? '';
                                  return Container(
                                    margin: const EdgeInsets.only(bottom: 6),
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(alpha: 0.04),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Row(
                                      children: [
                                        if (img.isNotEmpty) ...[
                                          GestureDetector(
                                            onTap: () => _showExpandedImage(
                                                img, items[i]['nome'] as String),
                                            child: ClipRRect(
                                              borderRadius: BorderRadius.circular(6),
                                              child: Image.network(
                                                normalizeUrl(img),
                                                width: 30,
                                                height: 30,
                                                fit: BoxFit.cover,
                                                errorBuilder: (_, _, _) => const Icon(
                                                    Icons.image_not_supported_outlined,
                                                    size: 18,
                                                    color: Colors.white38),
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                        ],
                                        Expanded(
                                          child: Text(
                                            items[i]['nome'] as String,
                                            style: alnText(12, weight: FontWeight.w600),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Text(
                                          _fmtBrl(_asDouble(items[i]['preco'])),
                                          style: alnText(12, weight: FontWeight.w700, color: _supEmerald),
                                        ),
                                        const SizedBox(width: 6),
                                        InkWell(
                                          onTap: () async {
                                            final url = await _pickAndUploadProductImage();
                                            if (url != null) {
                                              setModalState(() => items[i]['imagemUrl'] = url);
                                            }
                                          },
                                          child: Tooltip(
                                            message: img.isEmpty ? 'Anexar foto' : 'Trocar foto',
                                            child: Icon(
                                              Icons.add_photo_alternate_outlined,
                                              size: 16,
                                              color: img.isEmpty ? Colors.white54 : _supCyan,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        InkWell(
                                          onTap: () => setModalState(() => items.removeAt(i)),
                                          child: const Icon(Icons.close_rounded, size: 16, color: Colors.redAccent),
                                        ),
                                      ],
                                    ),
                                  );
                                }),
                              const SizedBox(height: 8),
                            ],
                            Row(
                              children: [
                                InkWell(
                                  borderRadius: BorderRadius.circular(10),
                                  onTap: uploadingImage
                                      ? null
                                      : () async {
                                          setModalState(() => uploadingImage = true);
                                          try {
                                            final url = await _pickAndUploadProductImage();
                                            if (url != null) {
                                              setModalState(() => pendingImageUrl = url);
                                            }
                                          } finally {
                                            setModalState(() => uploadingImage = false);
                                          }
                                        },
                                  child: Container(
                                    width: 44,
                                    height: 44,
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(alpha: 0.05),
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                        color: pendingImageUrl.isNotEmpty
                                            ? _supCyan
                                            : Colors.white12,
                                      ),
                                    ),
                                    child: uploadingImage
                                        ? const Padding(
                                            padding: EdgeInsets.all(12),
                                            child: CircularProgressIndicator(
                                                strokeWidth: 2, color: _supCyan),
                                          )
                                        : pendingImageUrl.isNotEmpty
                                            ? ClipRRect(
                                                borderRadius: BorderRadius.circular(9),
                                                child: Image.network(
                                                  normalizeUrl(pendingImageUrl),
                                                  fit: BoxFit.cover,
                                                ),
                                              )
                                            : const Icon(Icons.add_a_photo_outlined,
                                                size: 18, color: _supCyan),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  flex: 3,
                                  child: _modalField(
                                    ctrl: itemNomeCtrl,
                                    label: 'Nome do item',
                                    icon: Icons.shopping_bag_outlined,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  flex: 2,
                                  child: _modalField(
                                    ctrl: itemPrecoCtrl,
                                    label: 'Valor (R\$)',
                                    icon: Icons.attach_money_rounded,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                FilledButton(
                                  style: FilledButton.styleFrom(
                                    backgroundColor: _supCyan.withValues(alpha: 0.2),
                                    foregroundColor: _supCyan,
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                  ),
                                  onPressed: () {
                                    final n = itemNomeCtrl.text.trim();
                                    if (n.isEmpty) return;
                                    final p = _parsePrice(itemPrecoCtrl.text);
                                    setModalState(() {
                                      items.add({
                                        'id': 'item_${DateTime.now().microsecondsSinceEpoch}',
                                        'nome': n,
                                        'preco': p,
                                        'imagemUrl': pendingImageUrl,
                                      });
                                      itemNomeCtrl.clear();
                                      itemPrecoCtrl.clear();
                                      pendingImageUrl = '';
                                    });
                                  },
                                  child: const Icon(Icons.add_rounded, size: 18),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      _modalField(
                        ctrl: obsCtrl,
                        label: 'Observações, prazos, PIX ou condições comerciais',
                        icon: Icons.notes_rounded,
                        maxLines: 3,
                      ),
                      const SizedBox(height: 20),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          TextButton(
                            onPressed: saving ? null : () => Navigator.pop(ctx, false),
                            child: const Text('Cancelar'),
                          ),
                          const SizedBox(width: 10),
                          FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: _supCyan,
                              foregroundColor: Colors.black,
                              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                            onPressed: saving
                                ? null
                                : () async {
                                    if (!(formKey.currentState?.validate() ?? false)) return;
                                    setModalState(() => saving = true);
                                    try {
                                      final masterClient = ref.read(convexClientProvider);
                                      final args = {
                                        'nome': nomeCtrl.text.trim(),
                                        'documento': docCtrl.text.trim(),
                                        'telefone': telCtrl.text.trim(),
                                        'email': emailCtrl.text.trim(),
                                        'categoria': catCtrl.text.trim(),
                                        'endereco': endCtrl.text.trim(),
                                        'link': linkCtrl.text.trim(),
                                        'freteFixo': _parsePrice(freteCtrl.text),
                                        'itens': items,
                                        'observacoes': obsCtrl.text.trim(),
                                      };
                                      if (isEdit) {
                                        await masterClient.mutation('fga_suppliers:update', {
                                          'supplierId': existing['_id'],
                                          ...args,
                                        });
                                      } else {
                                        await masterClient.mutation('fga_suppliers:create', args);
                                      }
                                      if (ctx.mounted) Navigator.pop(ctx, true);
                                    } catch (e) {
                                      setModalState(() => saving = false);
                                      if (mounted) {
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          SnackBar(
                                            content: Text('Erro ao salvar: $e'),
                                            backgroundColor: Colors.redAccent,
                                          ),
                                        );
                                      }
                                    }
                                  },
                            icon: saving
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black),
                                  )
                                : Icon(isEdit ? Icons.save_rounded : Icons.add_rounded, size: 18),
                            label: Text(
                              saving
                                  ? 'Salvando...'
                                  : (isEdit ? 'Salvar Alterações' : 'Cadastrar Fornecedor'),
                              style: const TextStyle(fontWeight: FontWeight.w800),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );

    nomeCtrl.dispose();
    docCtrl.dispose();
    telCtrl.dispose();
    emailCtrl.dispose();
    catCtrl.dispose();
    endCtrl.dispose();
    obsCtrl.dispose();

    if (saved == true) {
      await _fetchSuppliers();
    }
  }

  Widget _modalField({
    required TextEditingController ctrl,
    required String label,
    required IconData icon,
    int maxLines = 1,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: ctrl,
      maxLines: maxLines,
      validator: validator,
      style: alnText(13.5),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: alnText(12, color: kAlnTextSec),
        prefixIcon: Icon(icon, size: 18, color: _supCyan.withValues(alpha: 0.85)),
        filled: true,
        fillColor: Colors.white.withValues(alpha: 0.04),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Colors.white12),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Colors.white12),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: _supCyan),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final categories = <String>{};
    int withPhone = 0;
    int withEmail = 0;
    for (final s in _suppliers) {
      final cat = (s['categoria']?.toString() ?? '').trim();
      if (cat.isNotEmpty) categories.add(cat);
      if ((s['telefone']?.toString() ?? '').trim().isNotEmpty) withPhone++;
      if ((s['email']?.toString() ?? '').trim().isNotEmpty) withEmail++;
    }

    final q = _searchCtrl.text.trim().toLowerCase();
    final filtered = _suppliers.where((s) {
      final cat = (s['categoria']?.toString() ?? '').trim();
      if (_selectedCategory != 'Todos' && cat != _selectedCategory) return false;
      if (q.isEmpty) return true;
      final hay = [
        s['nome'],
        s['documento'],
        s['telefone'],
        s['email'],
        s['categoria'],
        s['endereco'],
        s['observacoes'],
      ].map((e) => (e?.toString() ?? '').toLowerCase()).join(' ');
      return hay.contains(q);
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildHeroBanner(
          total: _suppliers.length,
          categoriesCount: categories.length,
          withPhone: withPhone,
          withEmail: withEmail,
        ),
        const SizedBox(height: 16),
        _buildKpiRow(
          total: _suppliers.length,
          categoriesCount: categories.length,
          withPhone: withPhone,
          withEmail: withEmail,
        ),
        const SizedBox(height: 16),
        _buildToolbar(categories.toList()..sort()),
        const SizedBox(height: 16),
        if (_isLoading)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 64),
            child: Center(child: CircularProgressIndicator(color: _supCyan)),
          )
        else if (_errorMessage != null)
          _buildErrorState()
        else if (_suppliers.isEmpty)
          _buildEpicEmptyState()
        else if (filtered.isEmpty)
          _buildNoResultsState()
        else if (_gridMode)
          _buildGrid(filtered)
        else
          _buildList(filtered),
      ],
    );
  }

  Widget _buildHeroBanner({
    required int total,
    required int categoriesCount,
    required int withPhone,
    required int withEmail,
  }) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: LinearGradient(
          colors: [
            _supCyan.withValues(alpha: 0.16),
            _supPurple.withValues(alpha: 0.11),
            _supCard,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(color: _supCyan.withValues(alpha: 0.30)),
      ),
      child: Wrap(
        spacing: 16,
        runSpacing: 14,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(13),
                decoration: BoxDecoration(
                  color: _supCyan.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: _supCyan.withValues(alpha: 0.35)),
                ),
                child: const Icon(Icons.hub_rounded, color: _supCyan, size: 24),
              ),
              const SizedBox(width: 14),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text('CENTRAL DE FORNECEDORES',
                              overflow: TextOverflow.ellipsis,
                              style: alnText(16, weight: FontWeight.w900)),
                        ),
                        const SizedBox(width: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: _supEmerald.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: _supEmerald.withValues(alpha: 0.45)),
                        ),
                        child: Text(
                          '$total ATIVOS',
                          style: alnText(10, color: _supEmerald, weight: FontWeight.w800),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    'Parceiros operacionais, contatos diretos via WhatsApp, CNPJ e condições comerciais.',
                    style: alnText(12, color: kAlnTextSec),
                  ),
                ],
                ),
              ),
            ],
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                tooltip: 'Atualizar lista',
                onPressed: _fetchSuppliers,
                icon: const Icon(Icons.refresh_rounded, color: _supCyan),
              ),
              const SizedBox(width: 6),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: _supCyan,
                  foregroundColor: Colors.black,
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: () => _openSupplierModal(),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Novo Fornecedor', style: TextStyle(fontWeight: FontWeight.w800)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildKpiRow({
    required int total,
    required int categoriesCount,
    required int withPhone,
    required int withEmail,
  }) {
    final cards = [
      ('FORNECEDORES', '$total', 'Base cadastrada', Icons.local_shipping_rounded, _supCyan),
      ('CATEGORIAS', '$categoriesCount', 'Verticais distintas', Icons.category_rounded, _supPurple),
      ('WHATSAPP / TEL', '$withPhone', 'Com contato rápido', Icons.chat_rounded, _supEmerald),
      ('E-MAIL DIRETO', '$withEmail', 'Faturamento & NF', Icons.alternate_email_rounded, _supAmber),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final cols = constraints.maxWidth >= 900 ? 4 : (constraints.maxWidth >= 540 ? 2 : 1);
        final itemWidth = (constraints.maxWidth - (cols - 1) * 12) / cols;
        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            for (final (label, value, sub, icon, color) in cards)
              SizedBox(
                width: itemWidth,
                child: Container(
                  padding: const EdgeInsets.all(15),
                  decoration: BoxDecoration(
                    color: _supCard,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: color.withValues(alpha: 0.25)),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(icon, color: color, size: 20),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(label, style: alnText(10, color: kAlnTextSec, weight: FontWeight.w800)),
                            Text(value, style: alnText(20, color: color, weight: FontWeight.w900)),
                            Text(sub, style: alnText(11, color: Colors.white54)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _buildToolbar(List<String> categories) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _searchCtrl,
                style: alnText(13.5),
                decoration: InputDecoration(
                  hintText: 'Buscar por nome, CNPJ, categoria, telefone, cidade ou observação...',
                  hintStyle: alnText(13, color: Colors.white54),
                  prefixIcon: const Icon(Icons.search_rounded, color: _supCyan),
                  suffixIcon: _searchCtrl.text.isEmpty
                      ? null
                      : IconButton(
                          icon: const Icon(Icons.close_rounded, size: 18),
                          onPressed: _searchCtrl.clear,
                        ),
                  filled: true,
                  fillColor: _supCard,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(13),
                    borderSide: const BorderSide(color: Colors.white12),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(13),
                    borderSide: const BorderSide(color: Colors.white12),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(13),
                    borderSide: const BorderSide(color: _supCyan),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Container(
              decoration: BoxDecoration(
                color: _supCard,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.white12),
              ),
              child: Row(
                children: [
                  IconButton(
                    tooltip: 'Visualização em Grade',
                    onPressed: () => setState(() => _gridMode = true),
                    icon: Icon(
                      Icons.grid_view_rounded,
                      size: 18,
                      color: _gridMode ? _supCyan : Colors.white38,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Visualização em Lista',
                    onPressed: () => setState(() => _gridMode = false),
                    icon: Icon(
                      Icons.view_agenda_rounded,
                      size: 18,
                      color: !_gridMode ? _supCyan : Colors.white38,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        if (categories.isNotEmpty) ...[
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final cat in ['Todos', ...categories])
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      selected: _selectedCategory == cat,
                      onSelected: (_) => setState(() => _selectedCategory = cat),
                      label: Text(cat),
                      selectedColor: _supCyan.withValues(alpha: 0.22),
                      backgroundColor: _supCard,
                      side: BorderSide(
                        color: _selectedCategory == cat ? _supCyan : Colors.white12,
                      ),
                      labelStyle: alnText(
                        12,
                        color: _selectedCategory == cat ? _supCyan : kAlnTextSec,
                        weight: FontWeight.w700,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildGrid(List<Map<String, dynamic>> items) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final cols = constraints.maxWidth >= 1060 ? 3 : (constraints.maxWidth >= 680 ? 2 : 1);
        final cardWidth = (constraints.maxWidth - (cols - 1) * 14) / cols;
        return Wrap(
          spacing: 14,
          runSpacing: 14,
          children: [
            for (final s in items)
              SizedBox(
                width: cardWidth,
                child: _buildSupplierCard(s),
              ),
          ],
        );
      },
    );
  }

  Widget _buildList(List<Map<String, dynamic>> items) {
    return Column(
      children: [
        for (final s in items)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _buildSupplierCard(s),
          ),
      ],
    );
  }

  Widget _buildSupplierCard(Map<String, dynamic> supplier) {
    final nome = (supplier['nome']?.toString() ?? 'Sem nome').trim();
    final doc = (supplier['documento']?.toString() ?? '').trim();
    final tel = (supplier['telefone']?.toString() ?? '').trim();
    final email = (supplier['email']?.toString() ?? '').trim();
    final cat = (supplier['categoria']?.toString() ?? '').trim();
    final end = (supplier['endereco']?.toString() ?? '').trim();
    final link = (supplier['link']?.toString() ?? '').trim();
    final freteFixo = _asDouble(supplier['freteFixo'] ?? supplier['frete_fixo']);
    final items = _parseItems(supplier['itens']);
    final supplierId = (supplier['_id'] ?? supplier['id'] ?? nome).toString();
    final cart = _cartQtyBySupplier[supplierId] ?? const <String, int>{};
    final obs = (supplier['observacoes']?.toString() ?? '').trim();
    final accent = _categoryColor(cat.isEmpty ? nome : cat);

    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () => _openSupplierDetail(supplier),
      child: Container(
        padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _supCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: accent.withValues(alpha: 0.28)),
        boxShadow: [
          BoxShadow(
            color: accent.withValues(alpha: 0.05),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [accent.withValues(alpha: 0.35), accent.withValues(alpha: 0.10)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: accent.withValues(alpha: 0.5)),
                ),
                alignment: Alignment.center,
                child: Text(
                  _initials(nome),
                  style: alnText(14, color: accent, weight: FontWeight.w900),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      nome,
                      style: alnText(14.5, weight: FontWeight.w800),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        if (cat.isNotEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: accent.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: accent.withValues(alpha: 0.35)),
                            ),
                            child: Text(
                              cat,
                              style: alnText(10.5, color: accent, weight: FontWeight.w700),
                            ),
                          )
                        else
                          Text('Sem categoria', style: alnText(11, color: Colors.white54)),
                      ],
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Editar',
                onPressed: () => _openSupplierModal(existing: supplier),
                icon: const Icon(Icons.edit_rounded, size: 17, color: Colors.white60),
              ),
              IconButton(
                tooltip: 'Excluir',
                onPressed: () => _deleteSupplier(supplier),
                icon: const Icon(Icons.delete_outline_rounded, size: 17, color: Colors.redAccent),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Divider(color: Colors.white10, height: 1),
          const SizedBox(height: 10),
          if (doc.isNotEmpty)
            _infoLine(
              icon: Icons.badge_outlined,
              text: doc,
              onTap: () => _copy(doc, 'CNPJ/CPF'),
              trailing: const Icon(Icons.copy_rounded, size: 13, color: Colors.white38),
            ),
          if (tel.isNotEmpty)
            _infoLine(
              icon: Icons.phone_rounded,
              text: tel,
              onTap: () => _copy(tel, 'Telefone'),
              trailing: const Icon(Icons.copy_rounded, size: 13, color: Colors.white38),
            ),
          if (email.isNotEmpty)
            _infoLine(
              icon: Icons.alternate_email_rounded,
              text: email,
              onTap: () => _copy(email, 'E-mail'),
              trailing: const Icon(Icons.copy_rounded, size: 13, color: Colors.white38),
            ),
          if (end.isNotEmpty)
            _infoLine(icon: Icons.location_on_outlined, text: end),
          if (link.isNotEmpty)
            _infoLine(
              icon: Icons.link_rounded,
              text: link,
              onTap: () => _openLink(link),
              trailing: const Icon(Icons.open_in_new_rounded, size: 13, color: _supCyan),
            ),
          if (freteFixo > 0)
            _infoLine(
              icon: Icons.local_shipping_outlined,
              text: 'Frete único por pedido: ${_fmtBrl(freteFixo)} (não multiplica por item)',
            ),
          if (items.isNotEmpty) ...[
            Builder(builder: (_) {
              int totalUnits = 0;
              double itemsSubtotal = 0.0;
              for (final item in items) {
                final itemId = item['id'] as String;
                final qty = cart[itemId] ?? 0;
                if (qty > 0) {
                  totalUnits += qty;
                  itemsSubtotal += _asDouble(item['preco']) * qty;
                }
              }
              final orderTotal = totalUnits > 0 ? itemsSubtotal + freteFixo : 0.0;

              return Container(
                margin: const EdgeInsets.only(top: 8),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.03),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.white12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Itens (${items.length})',
                          style: alnText(11.5, weight: FontWeight.w700, color: Colors.white70),
                        ),
                        if (totalUnits > 0)
                          InkWell(
                            onTap: () => setState(() => _cartQtyBySupplier.remove(supplierId)),
                            child: Text(
                              'Limpar simulação',
                              style: alnText(10.5, color: _supCyan, weight: FontWeight.w600),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    for (final item in items)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 5),
                        child: Row(
                          children: [
                            if ((item['imagemUrl']?.toString() ?? '').isNotEmpty) ...[
                              InkWell(
                                borderRadius: BorderRadius.circular(6),
                                onTap: () => _showExpandedImage(
                                  item['imagemUrl'].toString(),
                                  item['nome'] as String,
                                ),
                                child: Stack(
                                  alignment: Alignment.bottomRight,
                                  children: [
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(6),
                                      child: Image.network(
                                        normalizeUrl(item['imagemUrl'].toString()),
                                        width: 34,
                                        height: 34,
                                        fit: BoxFit.cover,
                                        errorBuilder: (_, _, _) => const Icon(
                                            Icons.broken_image_outlined,
                                            size: 20,
                                            color: Colors.white38),
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.all(2),
                                      decoration: BoxDecoration(
                                        color: Colors.black.withValues(alpha: 0.7),
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: const Icon(Icons.zoom_in_rounded,
                                          size: 10, color: _supCyan),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                            ],
                            Expanded(
                              child: Text(
                                item['nome'] as String,
                                style: alnText(11.5, color: Colors.white),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              _fmtBrl(_asDouble(item['preco'])),
                              style: alnText(11.5, weight: FontWeight.w700, color: _supEmerald),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.05),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  InkWell(
                                    onTap: () {
                                      final id = item['id'] as String;
                                      final cur = cart[id] ?? 0;
                                      if (cur <= 0) return;
                                      setState(() {
                                        final next = Map<String, int>.from(cart);
                                        if (cur == 1) {
                                          next.remove(id);
                                        } else {
                                          next[id] = cur - 1;
                                        }
                                        _cartQtyBySupplier[supplierId] = next;
                                      });
                                    },
                                    child: const Padding(
                                      padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                      child: Icon(Icons.remove_rounded, size: 13, color: Colors.white70),
                                    ),
                                  ),
                                  Text(
                                    '${cart[item['id']] ?? 0}',
                                    style: alnText(11, weight: FontWeight.w700),
                                  ),
                                  InkWell(
                                    onTap: () {
                                      final id = item['id'] as String;
                                      setState(() {
                                        final next = Map<String, int>.from(cart);
                                        next[id] = (next[id] ?? 0) + 1;
                                        _cartQtyBySupplier[supplierId] = next;
                                      });
                                    },
                                    child: const Padding(
                                      padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                      child: Icon(Icons.add_rounded, size: 13, color: _supCyan),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    if (totalUnits > 0) ...[
                      const Divider(color: Colors.white10, height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Itens ($totalUnits) + Frete único (1x)',
                            style: alnText(11, color: kAlnTextSec),
                          ),
                          Text(
                            '${_fmtBrl(itemsSubtotal)} + ${_fmtBrl(freteFixo)}',
                            style: alnText(11, color: Colors.white70),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('Total do Pedido', style: alnText(12, weight: FontWeight.w800)),
                          Text(
                            _fmtBrl(orderTotal),
                            style: alnText(13, weight: FontWeight.w900, color: _supCyan),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              );
            }),
          ],
          if (obs.isNotEmpty)
            Container(
              margin: const EdgeInsets.only(top: 6),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.03),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.white10),
              ),
              child: Text(
                obs,
                style: alnText(11.5, color: kAlnTextSec),
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          if (tel.isNotEmpty || email.isNotEmpty || link.isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (link.isNotEmpty)
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: _supPurple,
                      side: BorderSide(color: _supPurple.withValues(alpha: 0.45)),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                      textStyle: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                    ),
                    onPressed: () => _openLink(link),
                    icon: const Icon(Icons.open_in_new_rounded, size: 14),
                    label: const Text('Abrir Link'),
                  ),
                if (tel.isNotEmpty)
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: _supEmerald,
                      side: BorderSide(color: _supEmerald.withValues(alpha: 0.45)),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                      textStyle: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                    ),
                    onPressed: () => _openWhatsApp(tel),
                    icon: const Icon(Icons.chat_rounded, size: 14),
                    label: const Text('WhatsApp'),
                  ),
                if (email.isNotEmpty)
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: _supCyan,
                      side: BorderSide(color: _supCyan.withValues(alpha: 0.45)),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                      textStyle: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                    ),
                    onPressed: () => _openEmail(email),
                    icon: const Icon(Icons.mail_outline_rounded, size: 14),
                    label: const Text('E-mail'),
                  ),
              ],
            ),
          ],
        ],
      ),
      ),
    );
  }

  Widget _infoLine({
    required IconData icon,
    required String text,
    VoidCallback? onTap,
    Widget? trailing,
  }) {
    final row = Padding(
      padding: const EdgeInsets.symmetric(vertical: 3.5),
      child: Row(
        children: [
          Icon(icon, size: 14, color: Colors.white54),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: alnText(12.5, color: kAlnTextSec),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (trailing != null) trailing,
        ],
      ),
    );
    if (onTap == null) return row;
    return InkWell(
      borderRadius: BorderRadius.circular(6),
      onTap: onTap,
      child: row,
    );
  }

  Widget _buildEpicEmptyState() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
      decoration: BoxDecoration(
        color: _supCard,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _supCyan.withValues(alpha: 0.22)),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: _supCyan.withValues(alpha: 0.12),
              shape: BoxShape.circle,
              border: Border.all(color: _supCyan.withValues(alpha: 0.35)),
            ),
            child: const Icon(Icons.hub_rounded, size: 36, color: _supCyan),
          ),
          const SizedBox(height: 16),
          Text(
            'Sua rede de fornecedores começa aqui',
            style: alnText(17, weight: FontWeight.w800),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 6),
          Text(
            'Escolha uma vertical abaixo para cadastrar seu primeiro parceiro com categoria preenchida:',
            style: alnText(13, color: kAlnTextSec),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 18),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            alignment: WrapAlignment.center,
            children: [
              for (final (label, icon, color) in _quickCategories)
                ActionChip(
                  avatar: Icon(icon, size: 16, color: color),
                  label: Text(label),
                  backgroundColor: color.withValues(alpha: 0.12),
                  side: BorderSide(color: color.withValues(alpha: 0.40)),
                  labelStyle: alnText(12, color: Colors.white, weight: FontWeight.w700),
                  onPressed: () => _openSupplierModal(presetCategory: label),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildNoResultsState() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 48),
      decoration: BoxDecoration(
        color: _supCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white10),
      ),
      child: Center(
        child: Column(
          children: [
            Text('Nenhum fornecedor encontrado neste filtro.', style: alnText(13.5, color: kAlnTextSec)),
            const SizedBox(height: 10),
            TextButton(
              onPressed: () {
                _searchCtrl.clear();
                setState(() => _selectedCategory = 'Todos');
              },
              child: const Text('Limpar filtros'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorState() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.redAccent.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.redAccent.withValues(alpha: 0.4)),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline_rounded, color: Colors.redAccent),
          const SizedBox(width: 12),
          Expanded(child: Text(_errorMessage!, style: alnText(13))),
          FilledButton(onPressed: _fetchSuppliers, child: const Text('Tentar novamente')),
        ],
      ),
    );
  }
}
