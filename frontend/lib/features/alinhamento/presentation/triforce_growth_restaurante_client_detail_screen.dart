import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:flow_os/core/auth/auth_service.dart';
import 'package:flow_os/core/network/convex_client.dart';
import 'package:flow_os/features/grillflow/data/grill_restaurants.dart';
import 'alinhamento_theme.dart';
import 'aln_page_widgets.dart';

const _kAccent = Color(0xFFFF6B00);
const _kListRoute = '/alinhamento/operacao/clientes';

const _kVerde = Color(0xFF10B981);
const _kAmarelo = Color(0xFFF59E0B);
const _kVermelho = Color(0xFFEF4444);
const _kCinza = Color(0xFF94A3B8);

/// Rota da tela Gerenciar de um restaurante (Growth Restaurante) a partir do slug.
String growthRestauranteClientePath(String slug) =>
    '/alinhamento/operacao/infra-ia/growth-restaurante/clientes/${Uri.encodeComponent(slug)}';

/// Valores do seletor de situação de pagamento ('auto' = calculado pelo sistema).
const kGrillPaymentChoices = <String, String>{
  'auto': 'Automático',
  'em_dia': 'Em dia',
  'atrasado': 'Atrasado',
  'teste': 'Em teste',
  'expirado': 'Expirado',
};

const _kPaymentColors = <String, Color>{
  'em_dia': _kVerde,
  'atrasado': _kVermelho,
  'teste': _kAmarelo,
  'expirado': _kCinza,
};

void _snack(BuildContext context, String msg, {bool error = false}) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
    content: Text(msg),
    backgroundColor: error ? const Color(0xFFB91C1C) : const Color(0xFF065F46),
  ));
}

String _brl(double v) {
  final cents = (v * 100).round();
  final intPart = (cents.abs() ~/ 100).toString();
  final buf = StringBuffer();
  for (var i = 0; i < intPart.length; i++) {
    if (i > 0 && (intPart.length - i) % 3 == 0) buf.write('.');
    buf.write(intPart[i]);
  }
  return 'R\$ ${cents < 0 ? '-' : ''}$buf,${(cents.abs() % 100).toString().padLeft(2, '0')}';
}

/// "1.234,56" → "1234.56"; vazio → null (usar o valor de tabela).
double? parseGrillMoney(String raw) {
  final s = raw.trim().replaceAll('R\$', '').replaceAll(' ', '');
  if (s.isEmpty) return null;
  return double.tryParse(s.contains(',') ? s.replaceAll('.', '').replaceAll(',', '.') : s);
}

String _moneyText(double? v) => v == null ? '' : v.toStringAsFixed(2).replaceAll('.', ',');

Color _parseColor(String raw, Color fallback) {
  final s = raw.trim().replaceFirst('#', '');
  if (s.length != 6) return fallback;
  final v = int.tryParse(s, radix: 16);
  return v == null ? fallback : Color(0xFF000000 | v);
}

String _date(String? iso) => (iso ?? '').length >= 10 ? iso!.substring(0, 10) : '';

/// Triforce › Clientes › Gerenciar (restaurante do Growth Restaurante).
class TriforceGrowthRestauranteClientDetailScreen extends ConsumerStatefulWidget {
  final String slug;
  const TriforceGrowthRestauranteClientDetailScreen({super.key, required this.slug});

  @override
  ConsumerState<TriforceGrowthRestauranteClientDetailScreen> createState() => _DetailState();
}

class _DetailState extends ConsumerState<TriforceGrowthRestauranteClientDetailScreen> {
  GrillRestaurantDetail? _d;
  String? _error;
  bool _saving = false;
  bool _uploadingLogo = false;
  bool _uploadingVideo = false;
  String? _snapshot;

  final _name = TextEditingController();
  final _appName = TextEditingController();
  final _logo = TextEditingController();
  final _video = TextEditingController();
  final _color = TextEditingController();
  final _color2 = TextEditingController();
  final _whats = TextEditingController();
  final _city = TextEditingController();
  final _fee = TextEditingController();
  final _setup = TextEditingController();
  final _billingDay = TextEditingController();
  final _accessUntil = TextEditingController();
  final _notes = TextEditingController();
  String _plan = 'GrillOsPlan.pdvOnly';
  String _payment = 'auto';

  List<TextEditingController> get _controllers =>
      [_name, _appName, _logo, _video, _color, _color2, _whats, _city, _fee, _setup, _billingDay, _accessUntil, _notes];

  bool get _dirty => _snapshot != null && jsonEncode(_payload()) != _snapshot;

  @override
  void initState() {
    super.initState();
    for (final c in _controllers) {
      c.addListener(_onEdit);
    }
    _load();
  }

  void _onEdit() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    for (final c in _controllers) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    try {
      ref.invalidate(grillRestaurantDetailProvider(widget.slug));
      _fill(await ref.read(grillRestaurantDetailProvider(widget.slug).future));
    } catch (e) {
      if (mounted) setState(() => _error = '$e'.replaceFirst('Exception: ', ''));
    }
  }

  void _fill(GrillRestaurantDetail d) {
    _name.text = d.summary.name;
    _appName.text = d.summary.appName ?? '';
    _logo.text = d.logoUrl;
    _video.text = d.loginVideoUrl;
    _color.text = d.primaryColor;
    _color2.text = d.secondaryColor;
    _whats.text = d.whatsapp;
    _city.text = d.city;
    _fee.text = _moneyText(d.monthlyFee);
    _setup.text = _moneyText(d.setupFee);
    _billingDay.text = d.billingDay?.toString() ?? '';
    _accessUntil.text = _date(d.accessUntil);
    _notes.text = d.billingNotes;
    _plan = d.planEnum;
    _payment = kGrillPaymentChoices.containsKey(d.paymentOverride) ? d.paymentOverride! : 'auto';
    _snapshot = jsonEncode(_payload());
    if (mounted) {
      setState(() {
        _d = d;
        _error = null;
      });
    }
  }

  Map<String, dynamic> _payload() {
    final hasOwner = _d?.loginEmail != null;
    final access = _accessUntil.text.trim();
    return {
      'name': _name.text.trim(),
      'appName': _appName.text.trim(),
      'logoUrl': _logo.text.trim(),
      'loginVideoUrl': _video.text.trim(),
      'primaryColor': _color.text.trim(),
      'secondaryColor': _color2.text.trim(),
      'whatsapp': _whats.text.trim(),
      'city': _city.text.trim(),
      // Plano e validade ficam no login do dono: só vão se ele existir.
      if (hasOwner) 'plan': _plan,
      // Só reenvia a validade se a data mudou (evita deslocar o horário gravado ao salvar outros campos).
      if (hasOwner && access != _date(_d?.accessUntil)) 'accessUntil': access.isEmpty ? null : '${access}T23:59:59-03:00',
      'monthlyFee': parseGrillMoney(_fee.text),
      'setupFee': parseGrillMoney(_setup.text),
      'billingDay': _billingDay.text.trim().isEmpty ? null : int.tryParse(_billingDay.text.trim()),
      'billingNotes': _notes.text.trim(),
      'paymentStatus': _payment,
    };
  }

  void _refreshLists() {
    ref.invalidate(grillOperationProvider);
    ref.invalidate(grillRestaurantDetailProvider(widget.slug));
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final d = await grillAdminUpdateRestaurant(ref, widget.slug, _payload());
      _refreshLists();
      _fill(d);
      if (mounted) _snack(context, 'Cliente atualizado.');
    } catch (e) {
      if (mounted) _snack(context, '$e'.replaceFirst('Exception: ', ''), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _toggleStatus() async {
    final d = _d;
    if (d == null) return;
    final suspend = !d.suspended;
    if (suspend) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Suspender restaurante'),
          content: Text('${d.summary.displayName} perde o acesso ao app até ser reativado. Os dados são mantidos.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Suspender')),
          ],
        ),
      );
      if (ok != true || !mounted) return;
    }
    setState(() => _saving = true);
    try {
      await grillAdminUpdateRestaurant(ref, widget.slug, {'status': suspend ? 'suspended' : 'active'});
      _refreshLists();
      await _load();
      if (mounted) _snack(context, suspend ? '${d.summary.displayName} suspenso (app bloqueado).' : '${d.summary.displayName} reativado.');
    } catch (e) {
      if (mounted) _snack(context, '$e'.replaceFirst('Exception: ', ''), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _resetPassword() async {
    final d = _d;
    if (d == null) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Resetar senha'),
        content: Text('Gerar uma senha temporária para ${d.summary.displayName}${d.loginEmail != null ? ' (${d.loginEmail})' : ''}? '
            'A senha atual deixa de funcionar e o cliente precisará trocá-la no próximo login.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Resetar')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      final res = Map<String, dynamic>.from(
          await ref.read(convexClientProvider).mutation('grill:adminResetPassword', {'slug': widget.slug}) as Map);
      final senha = '${res['tempPassword'] ?? ''}';
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Senha temporária gerada'),
          content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Login: ${res['email'] ?? ''}'),
            const SizedBox(height: 8),
            SelectableText(senha, style: alnText(22, weight: FontWeight.w800)),
            const SizedBox(height: 8),
            Text('Ela só aparece agora. Envie ao cliente; ele troca no primeiro acesso.', style: alnText(12, color: kAlnTextSec)),
          ]),
          actions: [
            TextButton(
              onPressed: () {
                Clipboard.setData(ClipboardData(text: senha));
                _snack(ctx, 'Senha copiada.');
              },
              child: const Text('Copiar'),
            ),
            FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('Fechar')),
          ],
        ),
      );
    } catch (e) {
      if (mounted) _snack(context, '$e'.replaceFirst('Exception: ', ''), error: true);
    }
  }

  Future<void> _upload({required bool video}) async {
    final picker = ImagePicker();
    final XFile? file = video
        ? await picker.pickVideo(source: ImageSource.gallery)
        : await picker.pickImage(source: ImageSource.gallery, maxWidth: 1200, maxHeight: 1200, imageQuality: 88);
    if (file == null) return;
    setState(() => video ? _uploadingVideo = true : _uploadingLogo = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      final url = await ref.read(authServiceProvider).uploadFile(
            token: prefs.getString('auth_jwt_token') ?? '',
            fileBytes: await file.readAsBytes(),
            filename: file.name,
          );
      if (!mounted) return;
      setState(() => (video ? _video : _logo).text = url);
    } catch (e) {
      if (mounted) _snack(context, 'Erro no upload: $e', error: true);
    } finally {
      if (mounted) setState(() => video ? _uploadingVideo = false : _uploadingLogo = false);
    }
  }

  Future<void> _pickAccessDate() async {
    final current = DateTime.tryParse(_accessUntil.text.trim()) ?? DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateTime.now().subtract(const Duration(days: 365)),
      lastDate: DateTime.now().add(const Duration(days: 365 * 5)),
    );
    if (picked != null) _accessUntil.text = picked.toIso8601String().substring(0, 10);
  }

  void _extendAccess(int days) {
    final base = DateTime.tryParse(_accessUntil.text.trim());
    final start = base != null && base.isAfter(DateTime.now()) ? base : DateTime.now();
    _accessUntil.text = start.add(Duration(days: days)).toIso8601String().substring(0, 10);
  }

  String get _webUrl => 'https://${widget.slug}.fgaos.com.br';

  // ── Abas ────────────────────────────────────────────────────────────────

  Widget _overviewTab(GrillRestaurantDetail d) {
    final r = d.summary;
    final lastSale = DateTime.tryParse(r.lastSaleAt ?? '')?.toLocal();
    final steps = <(String, bool)>[
      ('Logo', d.logoUrl.isNotEmpty),
      ('Cardápio com 10+ itens', r.activeMenuItems >= 10),
      ('Primeira venda registrada', r.lastSaleAt != null),
      ('Vendeu nos últimos 30 dias', r.sales30d > 0),
      ('Plano pago em dia', r.isPaying),
    ];
    final done = steps.where((e) => e.$2).length;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        _Section(
          title: 'Acessos',
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            _LinkRow(label: 'Web do restaurante', url: _webUrl),
            const SizedBox(height: 4),
            Text('O link só abre se o domínio do restaurante já estiver ativo.', style: alnText(11.5, color: kAlnTextSec)),
            const SizedBox(height: 8),
            Text('Login: ${d.loginEmail ?? '— nenhum usuário vinculado'}', style: alnText(12.5, color: kAlnTextSec)),
          ]),
        ),
        _Section(
          title: 'Uso nos últimos 30 dias',
          child: Wrap(spacing: 24, runSpacing: 12, children: [
            _Metric('${r.sales30d}', 'vendas'),
            _Metric(_brl(r.revenue30d), 'faturado'),
            _Metric(_brl(r.averageTicket), 'ticket médio'),
            _Metric('${r.activeMenuItems}', 'itens no cardápio'),
            _Metric('${r.activeCustomers}', 'clientes ativos'),
            _Metric(r.openCreditCount > 0 ? '${r.openCreditCount} · ${_brl(r.openCreditTotal)}' : '—', 'fiado em aberto'),
            _Metric(lastSale == null ? 'nunca' : '${DateTime.now().difference(lastSale).inDays} d atrás', 'última venda'),
          ]),
        ),
        _Section(
          title: 'Onboarding ($done/${steps.length})',
          child: Column(children: [
            for (final (label, ok) in steps)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(children: [
                  Icon(ok ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                      size: 18, color: ok ? _kVerde : kAlnTextSec),
                  const SizedBox(width: 8),
                  Text(label, style: alnText(13, color: ok ? Colors.white : kAlnTextSec)),
                ]),
              ),
          ]),
        ),
      ],
    );
  }

  Widget _planTab(GrillRestaurantDetail d) {
    final accessOk = DateTime.tryParse(_accessUntil.text.trim())?.isAfter(DateTime.now()) ?? false;
    GrillPlanOption? selected;
    for (final p in d.planOptions) {
      if (p.value == _plan) selected = p;
    }
    final (autoLabel, autoCor) = switch (d.summary.payment) {
      'em_dia' => ('Em dia', _kVerde),
      'atrasado' => ('Atrasado', _kVermelho),
      'teste' => ('Em teste', _kAmarelo),
      _ => ('Expirado', _kCinza),
    };
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        _Section(
          title: 'Plano do cliente',
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (d.loginEmail == null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text('Sem usuário dono: plano e validade do acesso ficam bloqueados até existir um login.',
                    style: alnText(12, color: _kAmarelo)),
              ),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final p in d.planOptions)
                ChoiceChip(
                  label: Text('${p.label} · ${_brl(p.price)}/mês'),
                  selected: _plan == p.value,
                  selectedColor: _kAccent.withValues(alpha: 0.25),
                  side: BorderSide(color: _plan == p.value ? _kAccent : kAlnBorder),
                  labelStyle: alnText(12.5,
                      weight: FontWeight.w700, color: _plan == p.value ? Colors.white : kAlnTextSec),
                  onSelected: d.loginEmail == null
                      ? null
                      : (_) => setState(() {
                            final previous = d.planOptions.where((o) => o.value == _plan).firstOrNull;
                            _plan = p.value;
                            // Mensalidade ainda no preço de tabela do plano anterior acompanha a troca.
                            final fee = parseGrillMoney(_fee.text);
                            if (fee == null || (previous != null && (fee - previous.price).abs() < 0.005)) {
                              _fee.text = '';
                            }
                          }),
                ),
            ]),
            const SizedBox(height: 8),
            Text(
              selected == null
                  ? 'Plano atual fora da tabela: ${grillPlanLabel(_plan)}.'
                  : 'Preço de tabela: ${_brl(selected.price)}/mês. Deixe a mensalidade vazia para usar a tabela.',
              style: alnText(12, color: kAlnTextSec),
            ),
          ]),
        ),
        _Section(
          title: 'Acesso',
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: _Field(_accessUntil, 'Acesso válido até', hint: 'AAAA-MM-DD', enabled: d.loginEmail != null)),
              const SizedBox(width: 8),
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: OutlinedButton.icon(
                  onPressed: d.loginEmail == null ? null : _pickAccessDate,
                  icon: const Icon(Icons.event_rounded, size: 16),
                  label: const Text('Data'),
                ),
              ),
            ]),
            Wrap(spacing: 8, runSpacing: 4, children: [
              for (final days in const [7, 30, 90])
                ActionChip(
                  label: Text('+$days dias'),
                  onPressed: d.loginEmail == null ? null : () => _extendAccess(days),
                ),
            ]),
            const SizedBox(height: 6),
            Text(
              _accessUntil.text.trim().isEmpty
                  ? 'Sem data: o acesso é tratado como vencido.'
                  : (accessOk ? 'Acesso vigente.' : 'Acesso vencido.'),
              style: alnText(12, color: kAlnTextSec),
            ),
          ]),
        ),
        _Section(
          title: 'Cobrança',
          child: Column(children: [
            Row(children: [
              Expanded(
                  child: _Field(_fee, 'Mensalidade (R\$)',
                      hint: selected == null ? null : 'Tabela: ${_moneyText(selected.price)}', keyboard: TextInputType.number)),
              const SizedBox(width: 8),
              Expanded(child: _Field(_setup, 'Setup (R\$)', keyboard: TextInputType.number)),
            ]),
            _Field(_billingDay, 'Dia do vencimento', hint: '1 a 31', keyboard: TextInputType.number),
            Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text('Situação de pagamento', style: alnText(12.5, color: kAlnTextSec)),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Wrap(spacing: 8, runSpacing: 8, children: [
                for (final e in kGrillPaymentChoices.entries)
                  ChoiceChip(
                    label: Text(e.value),
                    selected: _payment == e.key,
                    selectedColor: (_kPaymentColors[e.key] ?? _kAccent).withValues(alpha: 0.25),
                    side: BorderSide(color: _payment == e.key ? (_kPaymentColors[e.key] ?? _kAccent) : kAlnBorder),
                    labelStyle: alnText(12.5,
                        weight: FontWeight.w700,
                        color: _payment == e.key ? (_kPaymentColors[e.key] ?? Colors.white) : kAlnTextSec),
                    onSelected: (_) => setState(() => _payment = e.key),
                  ),
              ]),
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(
                  _payment == 'auto'
                      ? 'Automático: hoje o sistema calcula "$autoLabel" pelas faturas e pela validade do acesso.'
                      : 'Forçado manualmente: ignora as faturas e a validade do acesso nos relatórios e no MRR.',
                  style: alnText(11.5, color: _payment == 'auto' ? autoCor : kAlnTextSec),
                ),
              ),
            ),
            _Field(_notes, 'Anotações internas (o cliente não vê)', maxLines: 2),
          ]),
        ),
      ],
    );
  }

  Widget _uploadField(TextEditingController c, String label, bool busy, bool video) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: _Field(c, label, hint: 'https://...')),
            const SizedBox(width: 8),
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: OutlinedButton.icon(
                onPressed: busy ? null : () => _upload(video: video),
                icon: busy
                    ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                    : Icon(video ? Icons.video_file_rounded : Icons.image_rounded, size: 16),
                label: const Text('Enviar'),
              ),
            ),
          ]),
          if (!video)
            ValueListenableBuilder<TextEditingValue>(
              valueListenable: c,
              builder: (_, v, _) {
                final url = v.text.trim();
                if (!url.startsWith('http')) return const SizedBox(height: 6);
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      height: 96,
                      width: double.infinity,
                      color: Colors.black26,
                      child: Image.network(url, fit: BoxFit.contain, errorBuilder: (_, _, _) => const Icon(Icons.broken_image_rounded)),
                    ),
                  ),
                );
              },
            ),
        ],
      );

  Widget _colorField(TextEditingController c, String label) => Row(children: [
        Expanded(child: _Field(c, label, hint: '#FF4500')),
        const SizedBox(width: 8),
        Container(
          width: 32,
          height: 32,
          margin: const EdgeInsets.only(bottom: 10),
          decoration: BoxDecoration(
            color: _parseColor(c.text, Colors.transparent),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: kAlnBorder),
          ),
        ),
      ]);

  Widget _brandTab() => ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          _Section(
            title: 'App do cliente (white-label)',
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _Field(_appName, 'Nome do app', hint: _name.text),
              _uploadField(_logo, 'Logo (URL)', _uploadingLogo, false),
              _uploadField(_video, 'Vídeo da tela de login (URL)', _uploadingVideo, true),
              Row(children: [
                Expanded(child: _colorField(_color, 'Cor primária')),
                const SizedBox(width: 12),
                Expanded(child: _colorField(_color2, 'Cor secundária')),
              ]),
              Text('Salve para aplicar. O app e o PDV deste cliente puxam essa configuração.',
                  style: alnText(11.5, color: kAlnTextSec)),
            ]),
          ),
        ],
      );

  Widget _dataTab(GrillRestaurantDetail d) => ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          _Section(
            title: 'Dados do cliente',
            child: Column(children: [
              _Field(_name, 'Nome do restaurante'),
              _Field(_whats, 'WhatsApp'),
              _Field(_city, 'Cidade'),
              Align(
                alignment: Alignment.centerLeft,
                child: Text('Slug: ${d.summary.slug} (não pode ser alterado)', style: alnText(12, color: kAlnTextSec)),
              ),
            ]),
          ),
        ],
      );

  Widget _saveBar() => Container(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
        decoration: const BoxDecoration(color: kAlnSurface, border: Border(top: BorderSide(color: kAlnBorder))),
        child: SafeArea(
          top: false,
          child: Row(children: [
            Icon(_dirty ? Icons.edit_note_rounded : Icons.cloud_done_rounded,
                size: 18, color: _dirty ? _kAmarelo : kAlnTextSec),
            const SizedBox(width: 8),
            Expanded(
              child: Text(_dirty ? 'Alterações não salvas' : 'Tudo salvo',
                  style: alnText(12.5, weight: FontWeight.w600, color: _dirty ? _kAmarelo : kAlnTextSec)),
            ),
            if (_dirty)
              TextButton(
                onPressed: _saving || _d == null ? null : () => _fill(_d!),
                child: const Text('Descartar'),
              ),
            const SizedBox(width: 6),
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: _kAccent),
              onPressed: _saving || !_dirty ? null : _save,
              icon: _saving
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.save_rounded, size: 18),
              label: const Text('Salvar'),
            ),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final d = _d;
    return AlnScaffold(
      navIndex: AlnBottomNav.infraIa,
      backgroundColor: kAlnBackground,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(icon: const Icon(Icons.arrow_back_rounded), onPressed: () => context.go(_kListRoute)),
        title: Text(d?.summary.displayName ?? 'Restaurante', style: alnText(17, weight: FontWeight.w800)),
      ),
      body: _error != null
          ? Center(child: Text(_error!, style: alnText(13, color: Colors.redAccent)))
          : d == null
              ? const Center(child: CircularProgressIndicator())
              : DefaultTabController(
                  length: 4,
                  child: Column(children: [
                    Expanded(
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 820),
                          child: NestedScrollView(
                            headerSliverBuilder: (context, _) => [
                              SliverToBoxAdapter(
                                child: Padding(
                                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                                  child: _Hero(
                                    detail: d,
                                    color: _parseColor(_color.text, _kAccent),
                                    planLabel: grillPlanLabel(_plan),
                                    feeLabel: _fee.text.trim().isNotEmpty
                                        ? 'R\$ ${_fee.text.trim()}/mês'
                                        : (d.summary.monthlyFee > 0 ? '${_brl(d.summary.monthlyFee)}/mês' : null),
                                    onCopyLink: () {
                                      Clipboard.setData(ClipboardData(text: _webUrl));
                                      _snack(context, 'Link copiado: $_webUrl');
                                    },
                                    onOpen: () => launchUrl(Uri.parse(_webUrl), mode: LaunchMode.externalApplication),
                                    onResetPassword: _resetPassword,
                                    onToggleStatus: _saving ? null : _toggleStatus,
                                  ),
                                ),
                              ),
                              SliverPersistentHeader(pinned: true, delegate: _TabsHeader()),
                            ],
                            body: TabBarView(children: [
                              _overviewTab(d),
                              _planTab(d),
                              _brandTab(),
                              _dataTab(d),
                            ]),
                          ),
                        ),
                      ),
                    ),
                    _saveBar(),
                  ]),
                ),
    );
  }
}

class _Hero extends StatelessWidget {
  final GrillRestaurantDetail detail;
  final Color color;
  final String planLabel;
  final String? feeLabel;
  final VoidCallback onCopyLink;
  final VoidCallback onOpen;
  final VoidCallback onResetPassword;
  final VoidCallback? onToggleStatus;
  const _Hero({
    required this.detail,
    required this.color,
    required this.planLabel,
    required this.feeLabel,
    required this.onCopyLink,
    required this.onOpen,
    required this.onResetPassword,
    required this.onToggleStatus,
  });

  @override
  Widget build(BuildContext context) {
    final d = detail;
    final r = d.summary;
    final hasLogo = d.logoUrl.isNotEmpty;
    final payCor = _kPaymentColors[r.payment] ?? _kCinza;
    final payTxt = kGrillPaymentChoices[r.payment] ?? 'Expirado';
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [color.withValues(alpha: 0.22), kAlnSurface],
        ),
        border: Border.all(color: d.suspended ? const Color(0xFF7F1D1D) : kAlnBorder),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: Colors.black26,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: kAlnBorder),
            ),
            clipBehavior: Clip.antiAlias,
            child: hasLogo
                ? Image.network(d.logoUrl, fit: BoxFit.contain, errorBuilder: (_, _, _) => _initial(r))
                : _initial(r),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(r.displayName, style: alnText(19, weight: FontWeight.w900)),
              const SizedBox(height: 2),
              Text(
                [d.loginEmail ?? 'sem login', if (d.city.isNotEmpty) d.city, '/${r.slug}'].join(' · '),
                style: alnText(12, color: kAlnTextSec),
              ),
              const SizedBox(height: 8),
              Wrap(spacing: 6, runSpacing: 6, children: [
                _Pill(d.suspended ? 'SUSPENSO' : 'ATIVO', d.suspended ? _kVermelho : _kVerde),
                _Pill(payTxt.toUpperCase(), payCor),
              ]),
            ]),
          ),
        ]),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.18),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: kAlnBorder),
          ),
          child: Row(children: [
            const Icon(Icons.workspace_premium_rounded, color: _kAccent, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('PLANO', style: alnText(10, weight: FontWeight.w800, color: kAlnTextSec)),
                Text(planLabel, style: alnText(14, weight: FontWeight.w800)),
              ]),
            ),
            if (feeLabel != null) Text(feeLabel!, style: alnText(13.5, weight: FontWeight.w800, color: _kAccent)),
            const SizedBox(width: 12),
            _Metric('${r.sales30d}', 'vendas/30d', end: true),
            const SizedBox(width: 12),
            _Metric('${r.activeMenuItems}', 'no cardápio', end: true),
          ]),
        ),
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 8, children: [
          _ActionBtn(icon: Icons.copy_rounded, label: 'Copiar link do site', onTap: onCopyLink),
          _ActionBtn(icon: Icons.open_in_new_rounded, label: 'Abrir site', onTap: onOpen),
          _ActionBtn(icon: Icons.lock_reset_rounded, label: 'Resetar senha', onTap: onResetPassword),
          if (onToggleStatus != null)
            _ActionBtn(
              icon: d.suspended ? Icons.play_circle_outline_rounded : Icons.pause_circle_outline_rounded,
              label: d.suspended ? 'Reativar' : 'Suspender',
              onTap: onToggleStatus!,
            ),
        ]),
      ]),
    );
  }

  Widget _initial(GrillRestaurant r) => Center(
        child: Text(r.displayName.isEmpty ? '?' : r.displayName[0].toUpperCase(),
            style: alnText(26, weight: FontWeight.w900, color: color)),
      );
}

class _TabsHeader extends SliverPersistentHeaderDelegate {
  @override
  double get minExtent => 48;
  @override
  double get maxExtent => 48;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) => Container(
        color: kAlnBackground,
        child: TabBar(
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          labelColor: Colors.white,
          unselectedLabelColor: kAlnTextSec,
          indicatorColor: _kAccent,
          dividerColor: kAlnBorder,
          labelStyle: alnText(13, weight: FontWeight.w700),
          unselectedLabelStyle: alnText(13, weight: FontWeight.w600),
          tabs: const [
            Tab(height: 46, child: Text('Visão geral')),
            Tab(height: 46, child: Text('Plano e cobrança')),
            Tab(height: 46, child: Text('Marca do app')),
            Tab(height: 46, child: Text('Dados')),
          ],
        ),
      );

  @override
  bool shouldRebuild(covariant _TabsHeader oldDelegate) => false;
}

class _Pill extends StatelessWidget {
  final String texto;
  final Color cor;
  const _Pill(this.texto, this.cor);

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(color: cor.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(20)),
        child: Text(texto, style: alnText(10, weight: FontWeight.w800, color: cor)),
      );
}

class _Metric extends StatelessWidget {
  final String value;
  final String label;
  final bool end;
  const _Metric(this.value, this.label, {this.end = false});

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: end ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          Text(value, style: alnText(14, weight: FontWeight.w800)),
          Text(label, style: alnText(10.5, color: kAlnTextSec)),
        ],
      );
}

class _ActionBtn extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _ActionBtn({required this.icon, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
        style: OutlinedButton.styleFrom(
          visualDensity: VisualDensity.compact,
          side: const BorderSide(color: kAlnBorder),
          foregroundColor: Colors.white,
        ),
        onPressed: onTap,
        icon: Icon(icon, size: 16, color: _kAccent),
        label: Text(label, style: alnText(12, weight: FontWeight.w700)),
      );
}

class _Section extends StatelessWidget {
  final String title;
  final Widget child;
  const _Section({required this.title, required this.child});

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: kAlnSurface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: kAlnBorder),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(title, style: alnText(14, weight: FontWeight.w800)),
          const SizedBox(height: 10),
          child,
        ]),
      );
}

class _LinkRow extends StatelessWidget {
  final String label;
  final String url;
  const _LinkRow({required this.label, required this.url});

  @override
  Widget build(BuildContext context) => Row(children: [
        SizedBox(width: 130, child: Text(label, style: alnText(12.5, color: kAlnTextSec))),
        Expanded(child: SelectableText(url, style: alnText(12.5, color: _kAccent))),
        IconButton(
          tooltip: 'Copiar',
          visualDensity: VisualDensity.compact,
          icon: const Icon(Icons.copy_rounded, size: 16, color: kAlnTextSec),
          onPressed: () {
            Clipboard.setData(ClipboardData(text: url));
            _snack(context, 'Link copiado.');
          },
        ),
        IconButton(
          tooltip: 'Abrir',
          visualDensity: VisualDensity.compact,
          icon: const Icon(Icons.open_in_new_rounded, size: 16, color: kAlnTextSec),
          onPressed: () => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication),
        ),
      ]);
}

class _Field extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final String? hint;
  final TextInputType? keyboard;
  final int maxLines;
  final bool enabled;
  const _Field(this.controller, this.label, {this.hint, this.keyboard, this.maxLines = 1, this.enabled = true});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: TextField(
          controller: controller,
          keyboardType: keyboard,
          maxLines: maxLines,
          enabled: enabled,
          style: alnText(13),
          decoration: InputDecoration(
            labelText: label,
            hintText: hint,
            labelStyle: alnText(12.5, color: kAlnTextSec),
            hintStyle: alnText(12.5, color: Colors.white24),
            isDense: true,
            filled: true,
            fillColor: kAlnSurfaceAlt,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
          ),
        ),
      );
}
