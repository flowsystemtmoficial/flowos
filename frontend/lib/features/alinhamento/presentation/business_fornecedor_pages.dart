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
import 'aln_page_widgets.dart';

const Color _supCyan = Color(0xFF00E5FF);
const Color _supEmerald = Color(0xFF10B981);
const Color _supPurple = Color(0xFFA855F7);
const Color _supAmber = Color(0xFFF59E0B);
const Color _supPink = Color(0xFFEC4899);
const Color _supCard = Color(0xFF101218);

double _supAsDouble(dynamic v) {
  if (v is num) return v.toDouble();
  if (v is String) {
    final clean =
        v.trim().replaceAll('R\$', '').replaceAll(' ', '').replaceAll(',', '.');
    return double.tryParse(clean) ?? 0.0;
  }
  return 0.0;
}

int _supAsInt(dynamic v, {int fallback = 1}) {
  if (v is int) return v > 0 ? v : fallback;
  if (v is num) return v.toInt() > 0 ? v.toInt() : fallback;
  if (v is String) {
    final parsed = int.tryParse(v.trim());
    return (parsed != null && parsed > 0) ? parsed : fallback;
  }
  return fallback;
}

String _supFmtBrl(num value) =>
    'R\$ ${value.toStringAsFixed(2).replaceAll('.', ',')}';

List<Map<String, dynamic>> _supParseItems(dynamic raw) {
  if (raw is! List) return <Map<String, dynamic>>[];
  return raw
      .whereType<Map>()
      .map((m) {
        final map = Map<String, dynamic>.from(m);
        return <String, dynamic>{
          'id': map['id']?.toString() ?? 'item_${map['nome']}',
          'nome': map['nome']?.toString() ?? '',
          'preco': _supAsDouble(map['preco']),
          'quantidade': _supAsInt(map['quantidade'], fallback: 1),
          'link': map['link']?.toString().trim() ?? '',
          'imagemUrl': map['imagemUrl']?.toString() ?? '',
        };
      })
      .where((m) => (m['nome'] as String).isNotEmpty)
      .toList();
}

void showSupplierZoomImage(BuildContext context, String url, String title) {
  final normalized = normalizeUrl(url);
  if (normalized.isEmpty) return;
  showDialog<void>(
    context: context,
    builder: (ctx) => Dialog(
      backgroundColor: Colors.black87,
      insetPadding: const EdgeInsets.all(20),
      child: ConstrainedBox(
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
    ),
  );
}

class BusinessFornecedorDetailScreen extends ConsumerStatefulWidget {
  final Map<String, dynamic> supplier;

  const BusinessFornecedorDetailScreen({super.key, required this.supplier});

  @override
  ConsumerState<BusinessFornecedorDetailScreen> createState() =>
      _BusinessFornecedorDetailScreenState();
}

class _BusinessFornecedorDetailScreenState
    extends ConsumerState<BusinessFornecedorDetailScreen> {
  late Map<String, dynamic> _supplier;
  final Map<String, int> _cart = {};
  bool _changed = false;

  @override
  void initState() {
    super.initState();
    _supplier = Map<String, dynamic>.from(widget.supplier);
  }

  Future<void> _copy(String text, String label) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$label copiado!'),
        backgroundColor: _supEmerald,
      ),
    );
  }

  Future<void> _openWhatsApp(String phone) async {
    final digits = phone.replaceAll(RegExp(r'\D'), '');
    if (digits.isEmpty) return;
    final clean = digits.startsWith('55') ? digits : '55$digits';
    final uri = Uri.parse('https://wa.me/$clean');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  Future<void> _openEmail(String email) async {
    final uri = Uri.parse('mailto:${email.trim()}');
    if (await canLaunchUrl(uri)) await launchUrl(uri);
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

  Future<void> _editSupplier() async {
    final updated = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute(
        builder: (_) => BusinessFornecedorEditScreen(existing: _supplier),
      ),
    );
    if (updated != null && mounted) {
      setState(() {
        _supplier = updated;
        _changed = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final nome = (_supplier['nome']?.toString() ?? 'Fornecedor').trim();
    final doc = (_supplier['documento']?.toString() ?? '').trim();
    final tel = (_supplier['telefone']?.toString() ?? '').trim();
    final email = (_supplier['email']?.toString() ?? '').trim();
    final cat = (_supplier['categoria']?.toString() ?? '').trim();
    final end = (_supplier['endereco']?.toString() ?? '').trim();
    final link = (_supplier['link']?.toString() ?? '').trim();
    final obs = (_supplier['observacoes']?.toString() ?? '').trim();
    final freteFixo =
        _supAsDouble(_supplier['freteFixo'] ?? _supplier['frete_fixo']);
    final items = _supParseItems(_supplier['itens']);

    int totalUnits = 0;
    double subtotal = 0;
    for (final item in items) {
      final qty = _cart[item['id'] as String] ?? 0;
      if (qty > 0) {
        totalUnits += qty;
        subtotal += _supAsDouble(item['preco']) * qty;
      }
    }
    final orderTotal = totalUnits > 0 ? subtotal + freteFixo : 0.0;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.of(context).pop(_changed);
      },
      child: AlnScaffold(
        navIndex: AlnBottomNav.business,
        mostrarAssistente: false,
        body: Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              decoration: const BoxDecoration(
                color: kAlnSurface,
                border: Border(bottom: BorderSide(color: kAlnBorder)),
              ),
              child: Wrap(
                spacing: 12,
                runSpacing: 10,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: 'Voltar',
                        onPressed: () => Navigator.of(context).pop(_changed),
                        icon: const Icon(Icons.arrow_back_rounded,
                            color: Colors.white),
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(nome,
                                overflow: TextOverflow.ellipsis,
                                style: alnText(17, weight: FontWeight.w800)),
                            Text(
                              cat.isNotEmpty
                                  ? '$cat · ${items.length} produto(s)'
                                  : '${items.length} produto(s) cadastrado(s)',
                              style: alnText(11.5, color: kAlnTextSec),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (link.isNotEmpty)
                        OutlinedButton.icon(
                          onPressed: () => _openLink(link),
                          icon: const Icon(Icons.open_in_new_rounded, size: 16),
                          label: const Text('Abrir Link'),
                        ),
                      if (tel.isNotEmpty)
                        OutlinedButton.icon(
                          onPressed: () => _openWhatsApp(tel),
                          icon: const Icon(Icons.chat_rounded,
                              size: 16, color: _supEmerald),
                          label: const Text('WhatsApp'),
                        ),
                      FilledButton.icon(
                        style: FilledButton.styleFrom(backgroundColor: _supCyan),
                        onPressed: _editSupplier,
                        icon: const Icon(Icons.edit_rounded,
                            size: 16, color: Colors.black),
                        label: Text('Editar Fornecedor',
                            style: alnText(12.5,
                                weight: FontWeight.w800, color: Colors.black)),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1200),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(18),
                          decoration: BoxDecoration(
                            color: _supCard,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                                color: _supCyan.withValues(alpha: 0.25)),
                          ),
                          child: Wrap(
                            spacing: 24,
                            runSpacing: 12,
                            children: [
                              if (doc.isNotEmpty)
                                _detailChip(Icons.badge_outlined, 'CNPJ/CPF',
                                    doc, () => _copy(doc, 'CNPJ/CPF')),
                              if (tel.isNotEmpty)
                                _detailChip(Icons.phone_rounded, 'Telefone',
                                    tel, () => _copy(tel, 'Telefone')),
                              if (email.isNotEmpty)
                                _detailChip(Icons.alternate_email_rounded,
                                    'E-mail', email, () => _openEmail(email)),
                              if (end.isNotEmpty)
                                _detailChip(Icons.location_on_outlined,
                                    'Endereço', end, null),
                              _detailChip(
                                Icons.local_shipping_outlined,
                                'Frete único por pedido',
                                freteFixo > 0
                                    ? _supFmtBrl(freteFixo)
                                    : 'Grátis / Não informado',
                                null,
                              ),
                            ],
                          ),
                        ),
                        if (obs.isNotEmpty) ...[
                          const SizedBox(height: 14),
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: kAlnSurface,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: kAlnBorder),
                            ),
                            child: Text(obs,
                                style: alnText(12.5, color: Colors.white70)),
                          ),
                        ],
                        const SizedBox(height: 20),
                        if (totalUnits > 0) ...[
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: _supCyan.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                  color: _supCyan.withValues(alpha: 0.45)),
                            ),
                            child: Wrap(
                              spacing: 16,
                              runSpacing: 8,
                              alignment: WrapAlignment.spaceBetween,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  'Simulação: $totalUnits un. (${_supFmtBrl(subtotal)}) + Frete único 1x (${_supFmtBrl(freteFixo)})',
                                  style: alnText(13, weight: FontWeight.w600),
                                ),
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text('Total: ${_supFmtBrl(orderTotal)}',
                                        style: alnText(16,
                                            weight: FontWeight.w900,
                                            color: _supCyan)),
                                    const SizedBox(width: 12),
                                    TextButton(
                                      onPressed: () =>
                                          setState(() => _cart.clear()),
                                      child: const Text('Limpar'),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                        ],
                        Text('Produtos do Fornecedor (${items.length})',
                            style: alnText(15, weight: FontWeight.w800)),
                        const SizedBox(height: 12),
                        if (items.isEmpty)
                          Container(
                            padding: const EdgeInsets.all(32),
                            decoration: BoxDecoration(
                              color: kAlnSurface,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: kAlnBorder),
                            ),
                            child: Column(
                              children: [
                                const Icon(Icons.inventory_2_outlined,
                                    size: 36, color: Colors.white38),
                                const SizedBox(height: 10),
                                Text('Nenhum produto cadastrado ainda.',
                                    style: alnText(13, color: kAlnTextSec)),
                                const SizedBox(height: 12),
                                FilledButton.icon(
                                  style: FilledButton.styleFrom(
                                      backgroundColor: _supCyan),
                                  onPressed: _editSupplier,
                                  icon: const Icon(Icons.add_rounded,
                                      size: 17, color: Colors.black),
                                  label: Text('Adicionar Produtos',
                                      style: alnText(12.5,
                                          weight: FontWeight.w800,
                                          color: Colors.black)),
                                ),
                              ],
                            ),
                          )
                        else
                          LayoutBuilder(
                            builder: (context, constraints) {
                              final cols = constraints.maxWidth >= 960
                                  ? 3
                                  : (constraints.maxWidth >= 600 ? 2 : 1);
                              final w = (constraints.maxWidth - (cols - 1) * 14) /
                                  cols;
                              return Wrap(
                                spacing: 14,
                                runSpacing: 14,
                                children: [
                                  for (final item in items)
                                    _buildProductCard(item, w),
                                ],
                              );
                            },
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _detailChip(
      IconData icon, String label, String value, VoidCallback? onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: _supCyan),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: alnText(10.5, color: kAlnTextSec)),
              Text(value, style: alnText(12.5, weight: FontWeight.w700)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildProductCard(Map<String, dynamic> item, double width) {
    final id = item['id'] as String;
    final nome = item['nome'] as String;
    final preco = _supAsDouble(item['preco']);
    final itemQtd = _supAsInt(item['quantidade'], fallback: 1);
    final itemLink = item['link']?.toString().trim() ?? '';
    final img = item['imagemUrl']?.toString() ?? '';
    final qty = _cart[id] ?? 0;

    return Container(
      width: width,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _supCard,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: qty > 0 ? _supCyan.withValues(alpha: 0.55) : kAlnBorder,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (img.isNotEmpty)
            GestureDetector(
              onTap: () => showSupplierZoomImage(context, img, nome),
              child: Stack(
                alignment: Alignment.topRight,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Image.network(
                      normalizeUrl(img),
                      width: double.infinity,
                      height: 150,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => Container(
                        height: 150,
                        color: kAlnSurfaceAlt,
                        alignment: Alignment.center,
                        child: const Icon(Icons.broken_image_outlined,
                            color: Colors.white38, size: 36),
                      ),
                    ),
                  ),
                  Container(
                    margin: const EdgeInsets.all(8),
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.65),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(Icons.zoom_in_rounded,
                        size: 16, color: _supCyan),
                  ),
                ],
              ),
            )
          else
            Container(
              height: 100,
              decoration: BoxDecoration(
                color: kAlnSurfaceAlt,
                borderRadius: BorderRadius.circular(10),
              ),
              alignment: Alignment.center,
              child: const Icon(Icons.shopping_bag_outlined,
                  color: Colors.white24, size: 32),
            ),
          const SizedBox(height: 12),
          Text(nome,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: alnText(13.5, weight: FontWeight.w800)),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: _supCyan.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: _supCyan.withValues(alpha: 0.35)),
                ),
                child: Text(
                  'Qtd: $itemQtd un.',
                  style: alnText(11, weight: FontWeight.w700, color: _supCyan),
                ),
              ),
              if (itemQtd > 1)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: _supAmber.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(6),
                    border:
                        Border.all(color: _supAmber.withValues(alpha: 0.45)),
                  ),
                  child: Text(
                    'Unit: ${_supFmtBrl(preco / itemQtd)}/un.',
                    style:
                        alnText(11, weight: FontWeight.w800, color: _supAmber),
                  ),
                ),
              if (itemLink.isNotEmpty)
                InkWell(
                  onTap: () => _openLink(itemLink),
                  borderRadius: BorderRadius.circular(6),
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: _supPurple.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                          color: _supPurple.withValues(alpha: 0.4)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.open_in_new_rounded,
                            size: 12, color: _supPurple),
                        const SizedBox(width: 4),
                        Text(
                          'Abrir Link',
                          style: alnText(11,
                              weight: FontWeight.w700, color: _supPurple),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(_supFmtBrl(preco),
                      style: alnText(15,
                          weight: FontWeight.w900, color: _supEmerald)),
                  if (itemQtd > 1)
                    Text(
                      '${_supFmtBrl(preco / itemQtd)} / un. ($itemQtd un.)',
                      style: alnText(11,
                          weight: FontWeight.w700, color: _supAmber),
                    ),
                ],
              ),
              Container(
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      onPressed: qty > 0
                          ? () => setState(() {
                                if (qty == 1) {
                                  _cart.remove(id);
                                } else {
                                  _cart[id] = qty - 1;
                                }
                              })
                          : null,
                      icon: const Icon(Icons.remove_rounded, size: 15),
                    ),
                    Text('$qty', style: alnText(12.5, weight: FontWeight.w800)),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      onPressed: () => setState(() => _cart[id] = qty + 1),
                      icon: const Icon(Icons.add_rounded,
                          size: 15, color: _supCyan),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class BusinessFornecedorEditScreen extends ConsumerStatefulWidget {
  final Map<String, dynamic>? existing;
  final String? presetCategory;

  const BusinessFornecedorEditScreen({
    super.key,
    this.existing,
    this.presetCategory,
  });

  @override
  ConsumerState<BusinessFornecedorEditScreen> createState() =>
      _BusinessFornecedorEditScreenState();
}

class _BusinessFornecedorEditScreenState
    extends ConsumerState<BusinessFornecedorEditScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nomeCtrl;
  late final TextEditingController _docCtrl;
  late final TextEditingController _telCtrl;
  late final TextEditingController _emailCtrl;
  late final TextEditingController _catCtrl;
  late final TextEditingController _endCtrl;
  late final TextEditingController _linkCtrl;
  late final TextEditingController _freteCtrl;
  late final TextEditingController _obsCtrl;

  final _itemNomeCtrl = TextEditingController();
  final _itemPrecoCtrl = TextEditingController();
  final _itemQtdCtrl = TextEditingController(text: '1');
  final _itemLinkCtrl = TextEditingController();
  late List<Map<String, dynamic>> _items;
  String _pendingImageUrl = '';
  bool _uploadingImage = false;
  bool _saving = false;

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
    final e = widget.existing;
    _nomeCtrl = TextEditingController(text: e?['nome']?.toString() ?? '');
    _docCtrl = TextEditingController(text: e?['documento']?.toString() ?? '');
    _telCtrl = TextEditingController(text: e?['telefone']?.toString() ?? '');
    _emailCtrl = TextEditingController(text: e?['email']?.toString() ?? '');
    _catCtrl = TextEditingController(
        text: e?['categoria']?.toString() ?? widget.presetCategory ?? '');
    _endCtrl = TextEditingController(text: e?['endereco']?.toString() ?? '');
    _linkCtrl = TextEditingController(text: e?['link']?.toString() ?? '');
    final f = _supAsDouble(e?['freteFixo'] ?? e?['frete_fixo']);
    _freteCtrl = TextEditingController(
        text: f > 0 ? f.toStringAsFixed(2).replaceAll('.', ',') : '');
    _obsCtrl = TextEditingController(text: e?['observacoes']?.toString() ?? '');
    _items = _supParseItems(e?['itens']);
  }

  @override
  void dispose() {
    _nomeCtrl.dispose();
    _docCtrl.dispose();
    _telCtrl.dispose();
    _emailCtrl.dispose();
    _catCtrl.dispose();
    _endCtrl.dispose();
    _linkCtrl.dispose();
    _freteCtrl.dispose();
    _obsCtrl.dispose();
    _itemNomeCtrl.dispose();
    _itemPrecoCtrl.dispose();
    _itemQtdCtrl.dispose();
    _itemLinkCtrl.dispose();
    super.dispose();
  }

  Future<String?> _pickAndUploadImage() async {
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

  void _flushPendingItem() {
    final n = _itemNomeCtrl.text.trim();
    if (n.isEmpty) return;
    setState(() {
      _items.add(<String, dynamic>{
        'id': 'item_${DateTime.now().microsecondsSinceEpoch}',
        'nome': n,
        'preco': _supAsDouble(_itemPrecoCtrl.text),
        'quantidade': _supAsInt(_itemQtdCtrl.text, fallback: 1),
        'link': _itemLinkCtrl.text.trim(),
        'imagemUrl': _pendingImageUrl,
      });
      _itemNomeCtrl.clear();
      _itemPrecoCtrl.clear();
      _itemQtdCtrl.text = '1';
      _itemLinkCtrl.clear();
      _pendingImageUrl = '';
    });
  }

  Future<void> _editItemDialog(int index) async {
    final current = _items[index];
    final nomeCtrl =
        TextEditingController(text: current['nome']?.toString() ?? '');
    final qtdCtrl = TextEditingController(
        text: '${_supAsInt(current['quantidade'], fallback: 1)}');
    final precoVal = _supAsDouble(current['preco']);
    final precoCtrl = TextEditingController(
        text: precoVal > 0 ? precoVal.toStringAsFixed(2).replaceAll('.', ',') : '');
    final linkCtrl =
        TextEditingController(text: current['link']?.toString() ?? '');

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) {
          final q = _supAsInt(qtdCtrl.text, fallback: 1);
          final p = _supAsDouble(precoCtrl.text);
          final unit = p / (q > 0 ? q : 1);
          return AlertDialog(
            backgroundColor: _supCard,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: _supCyan.withValues(alpha: 0.4)),
            ),
            title: Text('Editar Produto', style: alnText(16, weight: FontWeight.w800)),
            content: SizedBox(
              width: 460,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _field(nomeCtrl, 'Nome do produto', Icons.shopping_bag_outlined),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: qtdCtrl,
                          keyboardType: TextInputType.number,
                          style: alnText(13),
                          onChanged: (_) => setDlg(() {}),
                          decoration: InputDecoration(
                            labelText: 'Qtd (unidades)',
                            labelStyle: alnText(11.5, color: kAlnTextSec),
                            prefixIcon: const Icon(Icons.numbers_rounded,
                                size: 17, color: _supCyan),
                            filled: true,
                            fillColor: kAlnSurface,
                            border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10)),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: precoCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          style: alnText(13),
                          onChanged: (_) => setDlg(() {}),
                          decoration: InputDecoration(
                            labelText: 'Valor Total (R\$)',
                            labelStyle: alnText(11.5, color: kAlnTextSec),
                            prefixIcon: const Icon(Icons.attach_money_rounded,
                                size: 17, color: _supCyan),
                            filled: true,
                            fillColor: kAlnSurface,
                            border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10)),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  _field(linkCtrl, 'Link do produto (opcional)', Icons.link_rounded),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: _supAmber.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(8),
                      border:
                          Border.all(color: _supAmber.withValues(alpha: 0.35)),
                    ),
                    child: Text(
                      'Custo unitário: ${_supFmtBrl(unit)} / un. ($q un.)',
                      style: alnText(12.5,
                          weight: FontWeight.w800, color: _supAmber),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: const Text('Cancelar')),
              FilledButton(
                style: FilledButton.styleFrom(
                    backgroundColor: _supCyan, foregroundColor: Colors.black),
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Aplicar',
                    style: TextStyle(fontWeight: FontWeight.w800)),
              ),
            ],
          );
        },
      ),
    );
    if (ok == true && nomeCtrl.text.trim().isNotEmpty) {
      setState(() {
        _items[index] = <String, dynamic>{
          ...current,
          'nome': nomeCtrl.text.trim(),
          'quantidade': _supAsInt(qtdCtrl.text, fallback: 1),
          'preco': _supAsDouble(precoCtrl.text),
          'link': linkCtrl.text.trim(),
        };
      });
    }
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    _flushPendingItem();
    setState(() => _saving = true);
    try {
      final client = ref.read(convexClientProvider);
      final args = {
        'nome': _nomeCtrl.text.trim(),
        'documento': _docCtrl.text.trim(),
        'telefone': _telCtrl.text.trim(),
        'email': _emailCtrl.text.trim(),
        'categoria': _catCtrl.text.trim(),
        'endereco': _endCtrl.text.trim(),
        'link': _linkCtrl.text.trim(),
        'freteFixo': _supAsDouble(_freteCtrl.text),
        'itens': _items,
        'observacoes': _obsCtrl.text.trim(),
      };
      final dynamic res;
      if (widget.existing != null) {
        res = await client.mutation('fga_suppliers:update', {
          'supplierId': widget.existing!['_id'] ?? widget.existing!['id'],
          ...args,
        });
      } else {
        res = await client.mutation('fga_suppliers:create', args);
      }
      if (!mounted) return;
      final savedMap = res is Map
          ? Map<String, dynamic>.from(res)
          : <String, dynamic>{...?widget.existing, ...args};
      Navigator.of(context).pop(savedMap);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Erro ao salvar: $e'),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.existing != null;
    return AlnScaffold(
      navIndex: AlnBottomNav.business,
      mostrarAssistente: false,
      body: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            decoration: const BoxDecoration(
              color: kAlnSurface,
              border: Border(bottom: BorderSide(color: kAlnBorder)),
            ),
            child: Wrap(
              spacing: 12,
              runSpacing: 10,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: 'Voltar',
                      onPressed: _saving ? null : () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.arrow_back_rounded,
                          color: Colors.white),
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isEdit ? 'Editar Fornecedor' : 'Novo Fornecedor',
                            overflow: TextOverflow.ellipsis,
                            style: alnText(17, weight: FontWeight.w800),
                          ),
                          Text(
                            'Dados comerciais, frete único por pedido e catálogo completo de produtos',
                            style: alnText(11.5, color: kAlnTextSec),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: _supCyan),
                  onPressed: _saving ? null : _save,
                  icon: _saving
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.black),
                        )
                      : const Icon(Icons.save_rounded,
                          size: 17, color: Colors.black),
                  label: Text(
                    _saving
                        ? 'Salvando...'
                        : (isEdit ? 'Salvar Alterações' : 'Cadastrar Fornecedor'),
                    style: alnText(12.5,
                        weight: FontWeight.w800, color: Colors.black),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 980),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final (catLabel, catIcon, catColor)
                                in _quickCategories)
                              ActionChip(
                                backgroundColor:
                                    _catCtrl.text.trim() == catLabel
                                        ? catColor.withValues(alpha: 0.2)
                                        : kAlnSurface,
                                side: BorderSide(
                                  color: _catCtrl.text.trim() == catLabel
                                      ? catColor
                                      : Colors.white12,
                                ),
                                avatar:
                                    Icon(catIcon, size: 14, color: catColor),
                                label: Text(catLabel, style: alnText(11.5)),
                                onPressed: () =>
                                    setState(() => _catCtrl.text = catLabel),
                              ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        _field(_nomeCtrl, 'Nome / Razão Social *',
                            Icons.business_rounded,
                            validator: (v) => (v == null || v.trim().isEmpty)
                                ? 'Informe o nome'
                                : null),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                                child: _field(_docCtrl, 'CNPJ / CPF',
                                    Icons.badge_outlined)),
                            const SizedBox(width: 12),
                            Expanded(
                                child: _field(_telCtrl, 'Telefone / WhatsApp',
                                    Icons.phone_rounded)),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                                child: _field(_emailCtrl, 'E-mail',
                                    Icons.alternate_email_rounded)),
                            const SizedBox(width: 12),
                            Expanded(
                                child: _field(
                                    _catCtrl,
                                    'Categoria / Produto Fornecido',
                                    Icons.category_rounded)),
                          ],
                        ),
                        const SizedBox(height: 12),
                        _field(_endCtrl, 'Endereço / Cidade',
                            Icons.location_on_outlined),
                        const SizedBox(height: 12),
                        _field(_linkCtrl, 'Link (Site, Catálogo, Mercado Livre...)',
                            Icons.link_rounded),
                        const SizedBox(height: 12),
                        _field(
                          _freteCtrl,
                          'Frete único por pedido (R\$ — não multiplica por item)',
                          Icons.local_shipping_outlined,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                        ),
                        const SizedBox(height: 12),
                        _field(
                          _obsCtrl,
                          'Observações, prazos, PIX ou condições comerciais',
                          Icons.notes_rounded,
                          maxLines: 3,
                        ),
                        const SizedBox(height: 20),
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: kAlnSurface,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: kAlnBorder),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Produtos & Preços (${_items.length})',
                                  style: alnText(14, weight: FontWeight.w800)),
                              const SizedBox(height: 4),
                              Text(
                                  'Anexe foto, nome, quantidade, valor e link. Clique em + ou diretamente em Salvar.',
                                  style: alnText(11.5, color: kAlnTextSec)),
                              const SizedBox(height: 12),
                              for (int i = 0; i < _items.length; i++)
                                Builder(builder: (_) {
                                  final img =
                                      _items[i]['imagemUrl']?.toString() ?? '';
                                  final itemQty = _supAsInt(
                                      _items[i]['quantidade'],
                                      fallback: 1);
                                  final itemLink =
                                      _items[i]['link']?.toString().trim() ??
                                          '';
                                  return Container(
                                    margin: const EdgeInsets.only(bottom: 8),
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 12, vertical: 8),
                                    decoration: BoxDecoration(
                                      color: kAlnSurfaceAlt,
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(color: kAlnBorder),
                                    ),
                                    child: Row(
                                      children: [
                                        if (img.isNotEmpty) ...[
                                          GestureDetector(
                                            onTap: () => showSupplierZoomImage(
                                                context,
                                                img,
                                                _items[i]['nome'] as String),
                                            child: ClipRRect(
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                              child: Image.network(
                                                normalizeUrl(img),
                                                width: 40,
                                                height: 40,
                                                fit: BoxFit.cover,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 10),
                                        ],
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                  _items[i]['nome'] as String,
                                                  style: alnText(13,
                                                      weight: FontWeight.w600)),
                                              const SizedBox(height: 2),
                                              Wrap(
                                                spacing: 8,
                                                runSpacing: 4,
                                                crossAxisAlignment:
                                                    WrapCrossAlignment.center,
                                                children: [
                                                  Text(
                                                    'Qtd: ${itemQty}x',
                                                    style: alnText(11.5,
                                                        weight: FontWeight.w700,
                                                        color: _supCyan),
                                                  ),
                                                  if (itemLink.isNotEmpty)
                                                    InkWell(
                                                      onTap: () async {
                                                        final raw = itemLink
                                                                .startsWith(
                                                                    'http')
                                                            ? itemLink
                                                            : 'https://$itemLink';
                                                        final uri =
                                                            Uri.tryParse(raw);
                                                        if (uri != null) {
                                                          await launchUrl(uri,
                                                              mode: LaunchMode
                                                                  .externalApplication);
                                                        }
                                                      },
                                                      child: Text(
                                                        itemLink,
                                                        maxLines: 1,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                        style: alnText(11,
                                                            color: _supPurple),
                                                      ),
                                                    ),
                                                ],
                                              ),
                                            ],
                                          ),
                                        ),
                                        Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.end,
                                          children: [
                                            Text(
                                                _supFmtBrl(_supAsDouble(
                                                    _items[i]['preco'])),
                                                style: alnText(13,
                                                    weight: FontWeight.w800,
                                                    color: _supEmerald)),
                                            if (itemQty > 1)
                                              Text(
                                                '${_supFmtBrl(_supAsDouble(_items[i]['preco']) / itemQty)}/un.',
                                                style: alnText(10.5,
                                                    weight: FontWeight.w700,
                                                    color: _supAmber),
                                              ),
                                          ],
                                        ),
                                        IconButton(
                                          tooltip: 'Editar produto',
                                          onPressed: () => _editItemDialog(i),
                                          icon: const Icon(
                                            Icons.edit_rounded,
                                            size: 18,
                                            color: _supCyan,
                                          ),
                                        ),
                                        IconButton(
                                          tooltip: img.isEmpty
                                              ? 'Anexar foto'
                                              : 'Trocar foto',
                                          onPressed: () async {
                                            final url =
                                                await _pickAndUploadImage();
                                            if (url != null) {
                                              setState(() =>
                                                  _items[i]['imagemUrl'] = url);
                                            }
                                          },
                                          icon: Icon(
                                            Icons.add_photo_alternate_outlined,
                                            size: 18,
                                            color: img.isEmpty
                                                ? Colors.white54
                                                : _supCyan,
                                          ),
                                        ),
                                        IconButton(
                                          tooltip: 'Remover produto',
                                          onPressed: () =>
                                              setState(() => _items.removeAt(i)),
                                          icon: const Icon(
                                              Icons.delete_outline_rounded,
                                              size: 18,
                                              color: Colors.redAccent),
                                        ),
                                      ],
                                    ),
                                  );
                                }),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  InkWell(
                                    borderRadius: BorderRadius.circular(10),
                                    onTap: _uploadingImage
                                        ? null
                                        : () async {
                                            setState(
                                                () => _uploadingImage = true);
                                            try {
                                              final url =
                                                  await _pickAndUploadImage();
                                              if (url != null) {
                                                setState(() =>
                                                    _pendingImageUrl = url);
                                              }
                                            } finally {
                                              setState(
                                                  () => _uploadingImage = false);
                                            }
                                          },
                                    child: Container(
                                      width: 48,
                                      height: 48,
                                      decoration: BoxDecoration(
                                        color: kAlnSurfaceAlt,
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(
                                          color: _pendingImageUrl.isNotEmpty
                                              ? _supCyan
                                              : kAlnBorder,
                                        ),
                                      ),
                                      child: _uploadingImage
                                          ? const Padding(
                                              padding: EdgeInsets.all(14),
                                              child: CircularProgressIndicator(
                                                  strokeWidth: 2,
                                                  color: _supCyan),
                                            )
                                          : _pendingImageUrl.isNotEmpty
                                              ? ClipRRect(
                                                  borderRadius:
                                                      BorderRadius.circular(9),
                                                  child: Image.network(
                                                    normalizeUrl(
                                                        _pendingImageUrl),
                                                    fit: BoxFit.cover,
                                                  ),
                                                )
                                              : const Icon(
                                                  Icons.add_a_photo_outlined,
                                                  size: 20,
                                                  color: _supCyan),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    flex: 3,
                                    child: _field(_itemNomeCtrl, 'Nome do produto',
                                        Icons.shopping_bag_outlined),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    flex: 1,
                                    child: _field(_itemQtdCtrl, 'Qtd',
                                        Icons.numbers_rounded,
                                        keyboardType: TextInputType.number),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    flex: 2,
                                    child: _field(_itemPrecoCtrl, 'Valor (R\$)',
                                        Icons.attach_money_rounded,
                                        keyboardType: const TextInputType
                                            .numberWithOptions(decimal: true)),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  Expanded(
                                    child: _field(
                                      _itemLinkCtrl,
                                      'Link do produto (opcional)',
                                      Icons.link_rounded,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  FilledButton.icon(
                                    style: FilledButton.styleFrom(
                                      backgroundColor:
                                          _supCyan.withValues(alpha: 0.2),
                                      foregroundColor: _supCyan,
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 14, vertical: 16),
                                    ),
                                    onPressed: _flushPendingItem,
                                    icon: const Icon(Icons.add_rounded, size: 18),
                                    label: const Text('Adicionar'),
                                  ),
                                ],
                              ),
                            ],
                          ),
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

  Widget _field(
    TextEditingController ctrl,
    String label,
    IconData icon, {
    int maxLines = 1,
    TextInputType? keyboardType,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: ctrl,
      maxLines: maxLines,
      keyboardType: keyboardType,
      validator: validator,
      style: alnText(13),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: alnText(12, color: kAlnTextSec),
        prefixIcon: Icon(icon, size: 17, color: _supCyan),
        filled: true,
        fillColor: kAlnSurface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: kAlnBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: kAlnBorder),
        ),
      ),
    );
  }
}
