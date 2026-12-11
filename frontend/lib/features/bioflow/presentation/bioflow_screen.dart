import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/auth/auth_service.dart';
import '../../alinhamento/presentation/alinhamento_theme.dart';
import '../../alinhamento/presentation/aln_page_widgets.dart';
import '../data/bioflow_repository.dart';
import 'biosite_appearance_studio_screen.dart';
import 'biosite_editor_screen.dart';
import 'biosite_essential_screen.dart';
import 'biosite_links_status_screen.dart';
import 'biosite_story_screen.dart';

const _kBioPurple = Color(0xFF8B5CF6);
const _kBioCyan = Color(0xFF06B6D4);
const _kBioEmerald = Color(0xFF10B981);
const _kBioAmber = Color(0xFFF59E0B);

enum BioFlowSection { all, biosites, tags, analytics }

class BioFlowScreen extends ConsumerStatefulWidget {
  final BioFlowSection section;

  const BioFlowScreen({super.key, this.section = BioFlowSection.all});

  @override
  ConsumerState<BioFlowScreen> createState() => _BioFlowScreenState();
}

class _BioFlowScreenState extends ConsumerState<BioFlowScreen>
    with SingleTickerProviderStateMixin {
  final _repo = BioFlowRepository();
  late final TabController _tabController;

  bool _loading = true;
  bool _refreshing = false;
  bool _isAdmin = false;
  bool _onlyShowcaseModels = false;
  String _userEmail = '';
  int _selectedSiteIndex = 0;
  String? _error;
  List<BioSite> _sites = [];
  List<BioTag> _tags = [];
  BioAnalytics _analytics = const BioAnalytics();
  Timer? _autoRefreshTimer;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _loadAll();
    _autoRefreshTimer = Timer.periodic(
      const Duration(seconds: 15),
      (_) => _loadAll(silent: true),
    );
  }

  @override
  void dispose() {
    _autoRefreshTimer?.cancel();
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadAll({bool silent = false}) async {
    if (_refreshing) return;
    _refreshing = true;
    if (!silent) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      final role = (prefs.getString('auth_user_role') ?? '').toLowerCase();
      final userEmail = (prefs.getString('auth_user_email') ?? '').trim().toLowerCase();
      final isAdmin = role == 'flowos_admin' || role == 'alinhamento_admin' || role == 'bioflow_admin';
      final results = await Future.wait([
        _repo.listSites(),
        _repo.listTags(),
        _repo.getAnalytics(),
      ]);
      if (!mounted) return;
      final rawSites = results[0] as List<BioSite>;
      final rawTags = results[1] as List<BioTag>;
      final isStandaloneApp = widget.section == BioFlowSection.all;
      final scopedSites = (isStandaloneApp && userEmail.isNotEmpty)
          ? rawSites.where((s) => s.ownerEmail.trim().toLowerCase() == userEmail).toList()
          : rawSites;
      final scopedTags = (isStandaloneApp && userEmail.isNotEmpty)
          ? rawTags.where((t) => (t.ownerEmail ?? '').trim().toLowerCase() == userEmail).toList()
          : rawTags;
      setState(() {
        _isAdmin = isAdmin;
        _userEmail = userEmail;
        _sites = scopedSites;
        if (_selectedSiteIndex >= _sites.length) _selectedSiteIndex = 0;
        _tags = scopedTags;
        _analytics = results[2] as BioAnalytics;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      if (!silent) {
        setState(() {
          _error = e.toString().replaceFirst('Exception: ', '');
          _loading = false;
        });
      }
    } finally {
      _refreshing = false;
    }
  }

  void _toast(String msg, {Color bg = kAlnSurfaceAlt}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg, style: alnText(13)), backgroundColor: bg),
    );
  }

  Future<void> _copy(String text, String label) async {
    await Clipboard.setData(ClipboardData(text: text));
    _toast('$label copiado!');
  }

  Future<void> _openUrl(String url) async {
    final uri = Uri.tryParse(url);
    if (uri != null) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  Future<void> _printCounterDisplayPdf({
    required String title,
    required String qrUrl,
  }) async {
    final doc = pw.Document();
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a5,
        margin: const pw.EdgeInsets.all(24),
        build: (_) => pw.Container(
          width: double.infinity,
          padding: const pw.EdgeInsets.all(24),
          decoration: pw.BoxDecoration(
            color: PdfColor.fromHex('#09090B'),
            borderRadius: pw.BorderRadius.circular(20),
            border: pw.Border.all(color: PdfColor.fromHex('#F59E0B'), width: 2),
          ),
          child: pw.Column(
            mainAxisAlignment: pw.MainAxisAlignment.center,
            children: [
              pw.Container(
                padding: const pw.EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                decoration: pw.BoxDecoration(
                  color: PdfColor.fromHex('#F59E0B'),
                  borderRadius: pw.BorderRadius.circular(99),
                ),
                child: pw.Text(
                  'BIOFLOW NFC & QR',
                  style: pw.TextStyle(
                    fontSize: 10,
                    fontWeight: pw.FontWeight.bold,
                    color: PdfColors.black,
                  ),
                ),
              ),
              pw.SizedBox(height: 16),
              pw.Text(
                title.toUpperCase(),
                textAlign: pw.TextAlign.center,
                style: pw.TextStyle(
                  fontSize: 22,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.white,
                ),
              ),
              pw.SizedBox(height: 8),
              pw.Text(
                'Aponte a câmera do celular ou aproxime na plaquinha',
                textAlign: pw.TextAlign.center,
                style: pw.TextStyle(fontSize: 11, color: PdfColor.fromHex('#D4D4D8')),
              ),
              pw.SizedBox(height: 22),
              pw.Container(
                padding: const pw.EdgeInsets.all(16),
                decoration: pw.BoxDecoration(
                  color: PdfColors.white,
                  borderRadius: pw.BorderRadius.circular(16),
                ),
                child: pw.BarcodeWidget(
                  barcode: pw.Barcode.qrCode(),
                  data: qrUrl,
                  width: 180,
                  height: 180,
                ),
              ),
              pw.SizedBox(height: 18),
              pw.Text(
                'Wi-Fi • Serviços • Avaliações • WhatsApp',
                textAlign: pw.TextAlign.center,
                style: pw.TextStyle(
                  fontSize: 10,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColor.fromHex('#FDE68A'),
                ),
              ),
              pw.SizedBox(height: 6),
              pw.Text(
                qrUrl.replaceFirst('https://', ''),
                textAlign: pw.TextAlign.center,
                style: pw.TextStyle(fontSize: 8.5, color: PdfColor.fromHex('#A1A1AA')),
              ),
            ],
          ),
        ),
      ),
    );
    await Printing.layoutPdf(onLayout: (_) async => doc.save(), name: 'arte-balcao-bioflow.pdf');
  }

  void _showQrModal({required String title, required String url, String? subtitle}) {
    final qrUrl = url.contains('?') ? '$url&source=qr' : '$url?source=qr';
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kAlnSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: _kBioPurple.withValues(alpha: 0.4)),
        ),
        title: Text(title, style: alnText(16, weight: FontWeight.w800)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
              ),
              child: QrImageView(
                data: qrUrl,
                version: QrVersions.auto,
                size: 200,
              ),
            ),
            const SizedBox(height: 12),
            if (subtitle != null) ...[
              Text(subtitle, style: alnText(12, color: kAlnTextSec), textAlign: TextAlign.center),
              const SizedBox(height: 8),
            ],
            SelectableText(
              url,
              style: alnText(12, color: _kBioCyan, weight: FontWeight.w600),
              textAlign: TextAlign.center,
            ),
          ],
        ),
        actions: [
          Wrap(
            alignment: WrapAlignment.end,
            spacing: 8,
            runSpacing: 8,
            children: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: Text('Fechar', style: alnText(13, color: kAlnTextSec)),
              ),
              OutlinedButton.icon(
                onPressed: () => _printCounterDisplayPdf(
                  title: title.replaceFirst('QR Code · ', '').replaceFirst('Plaquinha ', ''),
                  qrUrl: qrUrl,
                ),
                style: OutlinedButton.styleFrom(
                  side: BorderSide(color: _kBioAmber.withValues(alpha: 0.5)),
                ),
                icon: const Icon(Icons.print_rounded, size: 16, color: _kBioAmber),
                label: Text('Arte de Balcão (PDF)',
                    style: alnText(12.5, weight: FontWeight.w700, color: _kBioAmber)),
              ),
              ElevatedButton.icon(
                onPressed: () => _copy(url, 'Link'),
                style: ElevatedButton.styleFrom(backgroundColor: _kBioPurple),
                icon: const Icon(Icons.copy_rounded, size: 16),
                label: Text('Copiar URL NFC', style: alnText(12.5, weight: FontWeight.w700)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _openSiteEditor({BioSite? site, int initialStep = 0}) async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => BioSiteEditorScreen(
          site: site,
          useAlnScaffold: widget.section != BioFlowSection.all,
          initialStep: initialStep,
        ),
      ),
    );
    if (mounted) _loadAll(silent: true);
  }

  Future<void> _openFocusedEditor(BioSite site, int step, String title) async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => BioSiteEditorScreen(
          site: site,
          useAlnScaffold: widget.section != BioFlowSection.all,
          initialStep: step,
          mode: BioEditorMode.focused,
          focusTitle: title,
        ),
      ),
    );
    if (mounted) _loadAll(silent: true);
  }

  Future<void> _openLivePreview(BioSite site) async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => BioSiteEditorScreen(
          site: site,
          useAlnScaffold: widget.section != BioFlowSection.all,
          mode: BioEditorMode.previewOnly,
          focusTitle: 'Preview ao Vivo',
        ),
      ),
    );
    if (mounted) _loadAll(silent: true);
  }

  Future<void> _openStoryStudio(BioSite site) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => BioSiteStoryScreen(site: site),
      ),
    );
    if (mounted) _loadAll(silent: true);
  }

  Future<void> _openEssentialStudio(BioSite site) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => BioSiteEssentialScreen(site: site),
      ),
    );
    if (mounted) _loadAll(silent: true);
  }

  Future<void> _openAppearanceStudio(BioSite site) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => BioSiteAppearanceStudioScreen(site: site),
      ),
    );
    if (mounted) _loadAll(silent: true);
  }

  Future<void> _openLinksStatusStudio(BioSite site) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => BioSiteLinksStatusScreen(site: site),
      ),
    );
    if (mounted) _loadAll(silent: true);
  }

  Future<void> _confirmLogout() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kAlnSurface,
        title: Text('Sair da conta', style: alnText(16, weight: FontWeight.w800)),
        content: Text(
          'Deseja realmente encerrar a sessão no BioFlow Studio?',
          style: alnText(13, color: kAlnTextSec),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text('Cancelar', style: alnText(13, color: kAlnTextSec)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text('Sair', style: alnText(13, weight: FontWeight.w700, color: Colors.white)),
          ),
        ],
      ),
    );
    if (confirm == true) {
      await ref.read(authStateProvider.notifier).logout();
    }
  }

  Future<void> _openBatchTagsDialog() async {
    final prefixCtrl = TextEditingController(text: 'BF');
    final labelCtrl = TextEditingController();
    int qty = 5;
    String? selectedSiteId;

    final created = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          backgroundColor: kAlnSurface,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Text('Gerar Plaquinhas NFC', style: alnText(16, weight: FontWeight.w800)),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Crie códigos únicos para gravar nas plaquinhas NFC. Depois basta vincular ou editar o BioSite sem regravar o chip.',
                  style: alnText(12, color: kAlnTextSec),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: prefixCtrl,
                        style: alnText(13),
                        decoration: _inputDeco('Prefixo (ex: BF)'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: DropdownButtonFormField<int>(
                        initialValue: qty,
                        dropdownColor: kAlnSurfaceAlt,
                        isExpanded: true,
                        style: alnText(13),
                        decoration: _inputDeco('Quantidade'),
                        items: [1, 5, 10, 20, 50]
                            .map((n) => DropdownMenuItem(value: n, child: Text('$n plaquinhas')))
                            .toList(),
                        onChanged: (v) => setS(() => qty = v ?? 5),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: labelCtrl,
                  style: alnText(13),
                  decoration: _inputDeco('Identificação (opcional, ex: Mesa / Lote)'),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String?>(
                  initialValue: selectedSiteId,
                  dropdownColor: kAlnSurfaceAlt,
                  isExpanded: true,
                  style: alnText(13),
                  decoration: _inputDeco('Vincular a um BioSite (opcional)'),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('Deixar em estoque (vincular depois)'),
                    ),
                    ..._sites.map((s) => DropdownMenuItem<String?>(
                          value: s.id,
                          child: Text(s.title, overflow: TextOverflow.ellipsis),
                        )),
                  ],
                  onChanged: (v) => setS(() => selectedSiteId = v),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text('Cancelar', style: alnText(13, color: kAlnTextSec)),
            ),
            ElevatedButton(
              onPressed: () async {
                try {
                  await _repo.createTags(
                    prefix: prefixCtrl.text.trim(),
                    quantity: qty,
                    label: labelCtrl.text.trim(),
                    siteId: selectedSiteId,
                  );
                  if (ctx.mounted) Navigator.of(ctx).pop(true);
                } catch (e) {
                  _toast(e.toString().replaceFirst('Exception: ', ''), bg: Colors.redAccent);
                }
              },
              style: ElevatedButton.styleFrom(backgroundColor: _kBioPurple),
              child: Text('Gerar Lote', style: alnText(13, weight: FontWeight.w700)),
            ),
          ],
        ),
      ),
    );
    prefixCtrl.dispose();
    labelCtrl.dispose();
    if (created == true) {
      _toast('Plaquinhas geradas com sucesso!', bg: _kBioEmerald);
      _loadAll();
    }
  }

  Future<void> _openClaimTagDialog() async {
    final codeCtrl = TextEditingController();
    final labelCtrl = TextEditingController();
    String? selectedSiteId = _sites.isNotEmpty ? _sites.first.id : null;

    final claimed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          backgroundColor: kAlnSurface,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Text('Ativar / Vincular Plaquinha', style: alnText(16, weight: FontWeight.w800)),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: codeCtrl,
                  style: alnText(13),
                  decoration: _inputDeco('Código da Plaquinha (ex: BF-A1B2C) ou URL /t/...'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: labelCtrl,
                  style: alnText(13),
                  decoration: _inputDeco('Nome da plaquinha (ex: Balcão Caixa)'),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String?>(
                  initialValue: selectedSiteId,
                  dropdownColor: kAlnSurfaceAlt,
                  isExpanded: true,
                  style: alnText(13),
                  decoration: _inputDeco('BioSite de destino'),
                  items: _sites
                      .map((s) => DropdownMenuItem<String?>(
                            value: s.id,
                            child: Text('${s.title} (/bio/${s.slug})', overflow: TextOverflow.ellipsis),
                          ))
                      .toList(),
                  onChanged: (v) => setS(() => selectedSiteId = v),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text('Cancelar', style: alnText(13, color: kAlnTextSec)),
            ),
            ElevatedButton(
              onPressed: () async {
                var raw = codeCtrl.text.trim();
                if (raw.contains('/t/')) {
                  raw = raw.split('/t/').last.split('?').first;
                }
                if (raw.isEmpty) {
                  _toast('Informe o código da plaquinha.', bg: Colors.redAccent);
                  return;
                }
                try {
                  await _repo.claimTag(
                    code: raw,
                    siteId: selectedSiteId,
                    label: labelCtrl.text.trim(),
                  );
                  if (ctx.mounted) Navigator.of(ctx).pop(true);
                } catch (e) {
                  _toast(e.toString().replaceFirst('Exception: ', ''), bg: Colors.redAccent);
                }
              },
              style: ElevatedButton.styleFrom(backgroundColor: _kBioEmerald),
              child: Text('Vincular Agora', style: alnText(13, weight: FontWeight.w700)),
            ),
          ],
        ),
      ),
    );
    codeCtrl.dispose();
    labelCtrl.dispose();
    if (claimed == true) {
      _toast('Plaquinha vinculada!', bg: _kBioEmerald);
      _loadAll();
    }
  }

  bool get _canManageAdmin => _isAdmin && widget.section != BioFlowSection.all;

  @override
  Widget build(BuildContext context) {
    if (widget.section == BioFlowSection.all) {
      return Scaffold(
        backgroundColor: kAlnBackground,
        body: SafeArea(
          child: _loading
              ? const Center(child: CircularProgressIndicator(color: _kBioPurple))
              : _error != null
                  ? _buildError()
                  : _buildClientHub(),
        ),
      );
    }

    final content = Column(
      children: [
        _buildHeader(),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator(color: _kBioPurple))
              : _error != null
                  ? _buildError()
                  : switch (widget.section) {
                      BioFlowSection.biosites => _buildSitesTab(),
                      BioFlowSection.tags => _buildTagsTab(),
                      BioFlowSection.analytics => _buildAnalyticsTab(),
                      BioFlowSection.all => _buildClientHub(),
                    },
        ),
      ],
    );

    return AlnScaffold(
      navIndex: AlnBottomNav.plataformas,
      mostrarAssistente: false,
      body: content,
    );
  }

  Color _parseSiteColor(String hex, Color fallback) {
    try {
      final clean = hex.trim().replaceFirst('#', '');
      if (clean.length == 6) return Color(int.parse('0xFF$clean'));
    } catch (_) {}
    return fallback;
  }

  Widget _buildClientHub() {
    if (_sites.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Container(
            constraints: const BoxConstraints(maxWidth: 460),
            padding: const EdgeInsets.all(28),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  _kBioPurple.withValues(alpha: 0.16),
                  kAlnSurface,
                ],
              ),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: _kBioPurple.withValues(alpha: 0.35)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: _kBioPurple.withValues(alpha: 0.18),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.auto_awesome_rounded, size: 38, color: _kBioPurple),
                ),
                const SizedBox(height: 16),
                Text(
                  'Seu BioSite está quase pronto!',
                  textAlign: TextAlign.center,
                  style: alnText(20, weight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                Text(
                  'Ainda não encontramos um BioSite vinculado à sua conta${_userEmail.isNotEmpty ? ' ($_userEmail)' : ''}. Peça ao administrador para vincular o seu site.',
                  textAlign: TextAlign.center,
                  style: alnText(13, color: kAlnTextSec),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final site = _sites[_selectedSiteIndex.clamp(0, _sites.length - 1)];
    final accent = _parseSiteColor(site.accentHex, _kBioPurple);

    final missingSteps = <({String label, int step, IconData icon})>[
      if (site.avatarUrl == null || site.avatarUrl!.trim().isEmpty)
        (label: '+ Adicionar Logo', step: 0, icon: Icons.image_outlined),
      if (site.catalogItems.isEmpty)
        (label: '+ Adicionar Serviços', step: 3, icon: Icons.storefront_outlined),
      if (site.hoursRows.isEmpty)
        (label: '+ Horários', step: 3, icon: Icons.schedule_rounded),
      if (site.mapAddress == null || site.mapAddress!.trim().isEmpty)
        (label: '+ Endereço no Mapa', step: 4, icon: Icons.location_on_outlined),
    ];
    final totalChecklist = 5;
    final doneChecklist = (totalChecklist - missingSteps.length).clamp(1, totalChecklist);
    final readiness = doneChecklist / totalChecklist;

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 40),
      children: [
        // Top Brand Bar
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: [accent, _kBioPurple]),
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Icon(Icons.bolt_rounded, color: Colors.white, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('BioFlow Studio', style: alnText(18, weight: FontWeight.w900)),
                  Text(
                    'Gerencie seu site, cardápio, QR Code e visitas em um só lugar',
                    style: alnText(11.5, color: kAlnTextSec),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: _kBioEmerald.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: _kBioEmerald.withValues(alpha: 0.35)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.circle, size: 7, color: _kBioEmerald),
                  const SizedBox(width: 5),
                  Text('Ao vivo', style: alnText(11, weight: FontWeight.w700, color: _kBioEmerald)),
                ],
              ),
            ),
            const SizedBox(width: 6),
            IconButton(
              tooltip: 'Sair',
              onPressed: _confirmLogout,
              style: IconButton.styleFrom(
                backgroundColor: Colors.redAccent.withValues(alpha: 0.12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: BorderSide(color: Colors.redAccent.withValues(alpha: 0.3)),
                ),
              ),
              icon: const Icon(Icons.logout_rounded, color: Colors.redAccent, size: 18),
            ),
          ],
        ),

        if (_sites.length > 1) ...[
          const SizedBox(height: 14),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (var i = 0; i < _sites.length; i++) ...[
                  ChoiceChip(
                    selected: _selectedSiteIndex == i,
                    onSelected: (_) => setState(() => _selectedSiteIndex = i),
                    label: Text(_sites[i].title, style: alnText(12, weight: FontWeight.w700)),
                    backgroundColor: kAlnSurface,
                    selectedColor: accent.withValues(alpha: 0.25),
                    side: BorderSide(color: _selectedSiteIndex == i ? accent : kAlnBorder),
                  ),
                  if (i < _sites.length - 1) const SizedBox(width: 8),
                ],
              ],
            ),
          ),
        ],

        const SizedBox(height: 16),

        // Hero BioSite Card
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                accent.withValues(alpha: 0.20),
                const Color(0xFF13151E),
              ],
            ),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: accent.withValues(alpha: 0.45)),
            boxShadow: [
              BoxShadow(
                color: accent.withValues(alpha: 0.14),
                blurRadius: 28,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 60,
                    height: 60,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: accent, width: 2),
                      color: accent.withValues(alpha: 0.18),
                    ),
                    child: (site.avatarUrl != null && site.avatarUrl!.trim().isNotEmpty)
                        ? ClipOval(
                            child: Image.network(
                              site.avatarUrl!.trim(),
                              width: 60,
                              height: 60,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => Center(
                                child: Text(
                                  site.title.isNotEmpty ? site.title[0].toUpperCase() : 'B',
                                  style: alnText(22, weight: FontWeight.w900, color: accent),
                                ),
                              ),
                            ),
                          )
                        : Center(
                            child: Text(
                              site.title.isNotEmpty ? site.title[0].toUpperCase() : 'B',
                              style: alnText(22, weight: FontWeight.w900, color: accent),
                            ),
                          ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              site.title,
                              style: alnText(19, weight: FontWeight.w900),
                            ),
                            _badge(site.active ? 'No Ar' : 'Pausado',
                                site.active ? _kBioEmerald : _kBioAmber),
                          ],
                        ),
                        const SizedBox(height: 4),
                        InkWell(
                          onTap: () => _openUrl(site.publicUrl),
                          child: Text(
                            site.publicUrl.replaceFirst('https://', ''),
                            style: alnText(12.5, color: _kBioCyan, weight: FontWeight.w600),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Text(
                    'Prontidão do site · ${(readiness * 100).round()}%',
                    style: alnText(11.5, weight: FontWeight.w700, color: kAlnTextSec),
                  ),
                  const Spacer(),
                  if (missingSteps.isEmpty)
                    Text('Tudo completo!', style: alnText(11.5, weight: FontWeight.w700, color: _kBioEmerald)),
                ],
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: LinearProgressIndicator(
                  value: readiness,
                  minHeight: 6,
                  backgroundColor: Colors.white10,
                  color: readiness >= 0.99 ? _kBioEmerald : accent,
                ),
              ),
              if (missingSteps.isNotEmpty) ...[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    for (final m in missingSteps)
                      ActionChip(
                        onPressed: () => _openSiteEditor(site: site, initialStep: m.step),
                        avatar: Icon(m.icon, size: 14, color: _kBioAmber),
                        label: Text(m.label, style: alnText(11, weight: FontWeight.w700)),
                        backgroundColor: Colors.black26,
                        side: BorderSide(color: _kBioAmber.withValues(alpha: 0.35)),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 18),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  OutlinedButton.icon(
                    onPressed: () => _openUrl(site.publicUrl),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: BorderSide(color: Colors.white.withValues(alpha: 0.22)),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    icon: const Icon(Icons.open_in_new_rounded, size: 17, color: _kBioEmerald),
                    label: Text('Ver Site', style: alnText(13, weight: FontWeight.w700)),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => _copy(site.publicUrl, 'Link do BioSite'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: BorderSide(color: Colors.white.withValues(alpha: 0.18)),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    icon: const Icon(Icons.copy_rounded, size: 16),
                    label: Text('Copiar Link', style: alnText(13, weight: FontWeight.w700)),
                  ),
                ],
              ),
            ],
          ),
        ),

        const SizedBox(height: 22),

        Text('O que você quer fazer agora?', style: alnText(15, weight: FontWeight.w800)),
        const SizedBox(height: 10),
        LayoutBuilder(
          builder: (context, c) {
            final cols = c.maxWidth >= 720 ? 2 : 1;
            const gap = 12.0;
            final w = (c.maxWidth - gap * (cols - 1)) / cols;
            final actions = [
              _quickActionCard(
                width: w,
                icon: Icons.badge_rounded,
                color: const Color(0xFFEC4899),
                title: 'Essencial & Identidade',
                subtitle: 'Logo, nome da empresa, bio, WhatsApp, Instagram e Google',
                onTap: () => _openEssentialStudio(site),
              ),
              _quickActionCard(
                width: w,
                icon: Icons.palette_rounded,
                color: _kBioPurple,
                title: 'Aparência, Cores & Vídeo',
                subtitle: 'Estúdio dedicado para Hero, tema, cores e vídeo',
                onTap: () => _openAppearanceStudio(site),
              ),
              _quickActionCard(
                width: w,
                icon: Icons.restaurant_menu_rounded,
                color: _kBioAmber,
                title: 'Serviços & Horários',
                subtitle: 'Cardápio/serviços, Monte seu Pedido, pagamentos e horário de funcionamento',
                onTap: () => _openFocusedEditor(site, 3, 'Serviços & Horários'),
              ),
              _quickActionCard(
                width: w,
                icon: Icons.wifi_rounded,
                color: _kBioCyan,
                title: 'Wi-Fi da Loja, Links & Status',
                subtitle: 'Tela dedicada para botões, status Aberto/Fechado e Wi-Fi',
                onTap: () => _openLinksStatusStudio(site),
              ),
              _quickActionCard(
                width: w,
                icon: Icons.location_on_rounded,
                color: _kBioEmerald,
                title: 'Provas & Mapa',
                subtitle: 'Depoimentos, endereço no Google Maps, chamada final e rodapé',
                onTap: () => _openFocusedEditor(site, 4, 'Provas & Mapa'),
              ),
              _quickActionCard(
                width: w,
                icon: Icons.auto_stories_rounded,
                color: _kBioAmber,
                title: 'Conheça nossa História',
                subtitle: 'Conte como tudo começou, foto de bastidores e linha do tempo',
                onTap: () => _openStoryStudio(site),
              ),
              _quickActionCard(
                width: w,
                icon: Icons.phone_iphone_rounded,
                color: _kBioPurple,
                title: 'Preview ao Vivo',
                subtitle: 'Veja como seu BioSite aparece no celular dos clientes',
                onTap: () => _openLivePreview(site),
              ),
              _quickActionCard(
                width: w,
                icon: Icons.insights_rounded,
                color: _kBioCyan,
                title: 'Estatísticas',
                subtitle: 'Visitas, cliques, origem dos acessos, links rastreáveis e resumo semanal',
                onTap: () => _openStatsScreen(site),
              ),
            ];
            return Wrap(spacing: gap, runSpacing: gap, children: actions);
          },
        ),

        if (_tags.isNotEmpty) ...[
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: kAlnSurface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: kAlnBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Minhas Plaquinhas NFC (${_tags.length})', style: alnText(14, weight: FontWeight.w800)),
                const SizedBox(height: 10),
                for (final t in _tags)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: CircleAvatar(
                      backgroundColor: _kBioCyan.withValues(alpha: 0.16),
                      child: const Icon(Icons.nfc_rounded, color: _kBioCyan, size: 18),
                    ),
                    title: Text(t.label?.isNotEmpty == true ? t.label! : t.code,
                        style: alnText(13.5, weight: FontWeight.w700)),
                    subtitle: Text('${t.tapCount} toques registrados',
                        style: alnText(11.5, color: kAlnTextSec)),
                    trailing: IconButton(
                      tooltip: 'QR Code da Plaquinha',
                      icon: const Icon(Icons.qr_code_2_rounded, color: _kBioPurple),
                      onPressed: () => _showQrModal(
                        title: 'Plaquinha ${t.code}',
                        url: '$kBioFlowPublicBase/t/${t.code}',
                        subtitle: 'Escaneie ou imprima a Arte de Balcão',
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

  Widget _clientMetricCard(String label, String value, String sub, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: alnText(11.5, color: kAlnTextSec)),
                Text(value, style: alnText(22, weight: FontWeight.w900, color: color)),
                Text(sub, style: alnText(11, color: kAlnTextSec)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _quickActionCard({
    required double width,
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return SizedBox(
      width: width,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: kAlnSurface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: color.withValues(alpha: 0.3)),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(icon, color: color, size: 22),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: alnText(13.5, weight: FontWeight.w800)),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: alnText(11.5, color: kAlnTextSec),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Icon(Icons.arrow_forward_ios_rounded, size: 14, color: color),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    final (title, subtitle) = switch (widget.section) {
      BioFlowSection.biosites => (
          'BioFlow · BioSites (${_sites.length})',
          'Crie e personalize suas páginas rápidas com templates e blocos',
        ),
      BioFlowSection.tags => (
          'BioFlow · Plaquinhas NFC (${_tags.length})',
          'Gere lotes, vincule códigos e controle redirecionamentos NFC',
        ),
      BioFlowSection.analytics => (
          'BioFlow · Análises',
          'Acompanhe toques NFC, visualizações, cliques e conversão',
        ),
      BioFlowSection.all => (
          'BioFlow · BioSites & NFC',
          'Crie páginas rápidas e gerencie suas plaquinhas NFC',
        ),
    };
    final showGenerateTags = _canManageAdmin && widget.section == BioFlowSection.tags;
    final showNewSite = _canManageAdmin && widget.section == BioFlowSection.biosites;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 10),
      child: Wrap(
        spacing: 12,
        runSpacing: 10,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: _kBioPurple.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: _kBioPurple.withValues(alpha: 0.4)),
                ),
                child: Icon(
                  widget.section == BioFlowSection.biosites
                      ? Icons.web_rounded
                      : widget.section == BioFlowSection.analytics
                          ? Icons.analytics_outlined
                          : Icons.nfc_rounded,
                  color: _kBioPurple,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: alnText(19, weight: FontWeight.w800)),
                    Text(
                      subtitle,
                      style: alnText(12, color: kAlnTextSec),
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
              if (showGenerateTags)
                OutlinedButton.icon(
                  onPressed: _openBatchTagsDialog,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _kBioCyan,
                    side: BorderSide(color: _kBioCyan.withValues(alpha: 0.5)),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  icon: const Icon(Icons.nfc_rounded, size: 17),
                  label: Text('Gerar Plaquinhas',
                      style: alnText(12.5, weight: FontWeight.w700, color: _kBioCyan)),
                ),
              if (widget.section == BioFlowSection.tags)
                ElevatedButton.icon(
                  onPressed: _openClaimTagDialog,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _kBioEmerald,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  icon: const Icon(Icons.link_rounded, size: 18),
                  label: Text('Vincular Código', style: alnText(12.5, weight: FontWeight.w700)),
                ),
              if (showNewSite)
                ElevatedButton.icon(
                  onPressed: () => _openSiteEditor(),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _kBioPurple,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: Text('Novo BioSite', style: alnText(12.5, weight: FontWeight.w700)),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildError() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline_rounded, color: Colors.redAccent, size: 40),
            const SizedBox(height: 10),
            Text(_error ?? 'Erro desconhecido', style: alnText(14, color: kAlnTextSec), textAlign: TextAlign.center),
            const SizedBox(height: 14),
            ElevatedButton(onPressed: _loadAll, child: const Text('Tentar novamente')),
          ],
        ),
      ),
    );
  }

  Widget _buildSitesTab() {
    if (_sites.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.web_rounded, size: 46, color: _kBioPurple),
              const SizedBox(height: 12),
              Text(
                _canManageAdmin
                    ? 'Nenhum BioSite criado ainda'
                    : 'Nenhum BioSite vinculado a esta conta',
                style: alnText(16, weight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              Text(
                _canManageAdmin
                    ? 'Crie seu primeiro BioSite com template pronto (Comércio, Cartão NFC, Barbearia ou Corretor).'
                    : 'Solicite ao administrador para vincular o seu BioSite a este e-mail.',
                style: alnText(12.5, color: kAlnTextSec),
                textAlign: TextAlign.center,
              ),
              if (_canManageAdmin) ...[
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: () => _openSiteEditor(),
                  style: ElevatedButton.styleFrom(backgroundColor: _kBioPurple),
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Criar Primeiro BioSite'),
                ),
              ],
            ],
          ),
        ),
      );
    }

    final showcaseCount = _sites.where((s) => s.isShowcaseModel).length;
    final visibleSites = _onlyShowcaseModels
        ? _sites.where((s) => s.isShowcaseModel).toList()
        : _sites;

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ChoiceChip(
              selected: !_onlyShowcaseModels,
              onSelected: (_) => setState(() => _onlyShowcaseModels = false),
              label: Text('Todos (${_sites.length})', style: alnText(12, weight: FontWeight.w700)),
              backgroundColor: kAlnSurfaceAlt,
              selectedColor: _kBioPurple.withValues(alpha: 0.24),
            ),
            ChoiceChip(
              selected: _onlyShowcaseModels,
              onSelected: (_) => setState(() => _onlyShowcaseModels = true),
              label: Text('📣 Modelos para Divulgação ($showcaseCount)',
                  style: alnText(12, weight: FontWeight.w700)),
              backgroundColor: kAlnSurfaceAlt,
              selectedColor: _kBioAmber.withValues(alpha: 0.24),
            ),
          ],
        ),
        const SizedBox(height: 14),
        if (visibleSites.isEmpty)
          Container(
            padding: const EdgeInsets.all(28),
            decoration: BoxDecoration(
              color: kAlnSurface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: kAlnBorder),
            ),
            child: Column(
              children: [
                const Icon(Icons.campaign_outlined, size: 36, color: _kBioAmber),
                const SizedBox(height: 10),
                Text(
                  'Nenhum BioSite marcado como Modelo para Divulgação',
                  style: alnText(14, weight: FontWeight.w700),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 4),
                Text(
                  'Toque no ícone de megafone em qualquer BioSite na aba "Todos" para destacá-lo aqui.',
                  style: alnText(12, color: kAlnTextSec),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        for (var i = 0; i < visibleSites.length; i++) ...[
          if (i > 0) const SizedBox(height: 12),
          Builder(builder: (_) {
            final s = visibleSites[i];
        return Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: kAlnSurface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: s.isShowcaseModel
                  ? _kBioAmber.withValues(alpha: 0.5)
                  : (s.active ? _kBioPurple.withValues(alpha: 0.35) : kAlnBorder),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 20,
                    backgroundColor: _kBioPurple.withValues(alpha: 0.2),
                    child: (s.avatarUrl != null && s.avatarUrl!.trim().isNotEmpty)
                        ? ClipOval(
                            child: Image.network(
                              s.avatarUrl!.trim(),
                              width: 40,
                              height: 40,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => Text(
                                s.title.isNotEmpty ? s.title[0].toUpperCase() : 'B',
                                style: alnText(16, weight: FontWeight.w800, color: _kBioPurple),
                              ),
                            ),
                          )
                        : Text(
                            s.title.isNotEmpty ? s.title[0].toUpperCase() : 'B',
                            style: alnText(16, weight: FontWeight.w800, color: _kBioPurple),
                          ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              s.title,
                              style: alnText(15, weight: FontWeight.w800),
                              overflow: TextOverflow.ellipsis,
                            ),
                            _badge(
                              s.directMode ? 'Modo Direto' : '${s.blocks.length} blocos',
                              s.directMode ? _kBioAmber : _kBioCyan,
                            ),
                            if (s.isShowcaseModel)
                              _badge('📣 Modelo Divulgação', _kBioAmber),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          s.publicUrl,
                          style: alnText(12, color: _kBioCyan),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  Wrap(
                    spacing: 2,
                    children: [
                      if (_canManageAdmin)
                        IconButton(
                          tooltip: s.isShowcaseModel
                              ? 'Remover dos Modelos de Divulgação'
                              : 'Marcar como Modelo para Divulgação',
                          icon: Icon(
                            s.isShowcaseModel
                                ? Icons.campaign_rounded
                                : Icons.campaign_outlined,
                            size: 19,
                            color: s.isShowcaseModel ? _kBioAmber : kAlnTextSec,
                          ),
                          onPressed: () async {
                            try {
                              await _repo.setShowcaseModel(s, !s.isShowcaseModel);
                              _toast(
                                !s.isShowcaseModel
                                    ? 'Marcado como Modelo para Divulgação!'
                                    : 'Removido dos Modelos de Divulgação.',
                              );
                              _loadAll(silent: true);
                            } catch (e) {
                              _toast('Erro ao atualizar modelo: $e', bg: Colors.redAccent);
                            }
                          },
                        ),
                      IconButton(
                        tooltip: 'Abrir BioSite',
                        icon: const Icon(Icons.open_in_new_rounded, size: 18, color: _kBioEmerald),
                        onPressed: () => _openUrl(s.publicUrl),
                      ),
                      IconButton(
                        tooltip: 'QR Code & Link',
                        icon: const Icon(Icons.qr_code_2_rounded, size: 18, color: _kBioCyan),
                        onPressed: () => _showQrModal(
                          title: 'QR Code · ${s.title}',
                          url: s.publicUrl,
                          subtitle: 'Escaneie para abrir o BioSite instantaneamente',
                        ),
                      ),
                      IconButton(
                        tooltip: 'Editar BioSite',
                        icon: const Icon(Icons.edit_outlined, size: 18, color: kAlnTextSec),
                        onPressed: () => _openSiteEditor(site: s),
                      ),
                      if (_canManageAdmin)
                        IconButton(
                          tooltip: 'Excluir',
                          icon: const Icon(Icons.delete_outline_rounded, size: 18, color: Colors.redAccent),
                          onPressed: () async {
                            await _repo.deleteSite(s.id);
                            _toast('BioSite removido.');
                            _loadAll();
                          },
                        ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 12,
                runSpacing: 6,
                children: [
                  Text('${s.viewsCount} visualizações', style: alnText(12, color: kAlnTextSec)),
                  Text('${s.clicksCount} cliques', style: alnText(12, color: kAlnTextSec)),
                  Text('Template: ${s.template}', style: alnText(12, color: kAlnTextSec)),
                ],
              ),
            ],
          ),
        );
          }),
        ],
      ],
    );
  }

  Widget _buildTagsTab() {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: _kBioCyan.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: _kBioCyan.withValues(alpha: 0.25)),
          ),
          child: Row(
            children: [
              const Icon(Icons.nfc_rounded, color: _kBioCyan, size: 22),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Grave na plaquinha NFC o link curto /t/CODIGO. Assim você troca o BioSite ou ativa o Modo Direto no app sem nunca regravar o chip.',
                  style: alnText(12, color: kAlnTextSec),
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton(
                onPressed: _openClaimTagDialog,
                style: ElevatedButton.styleFrom(backgroundColor: _kBioEmerald),
                child: Text('Vincular Código', style: alnText(12, weight: FontWeight.w700)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        if (_tags.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 40),
            child: Center(
              child: Text(
                'Nenhuma plaquinha gerada ainda. Clique em "Gerar Plaquinhas".',
                style: alnText(13, color: kAlnTextSec),
              ),
            ),
          )
        else
          for (final t in _tags) ...[
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: kAlnSurface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: kAlnBorder),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: (t.status == 'active' ? _kBioEmerald : _kBioAmber).withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      Icons.nfc_rounded,
                      color: t.status == 'active' ? _kBioEmerald : _kBioAmber,
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(t.code, style: alnText(14, weight: FontWeight.w800)),
                            const SizedBox(width: 8),
                            _badge(
                              t.status == 'active'
                                  ? 'Ativa'
                                  : (t.status == 'paused' ? 'Pausada' : 'Estoque'),
                              t.status == 'active'
                                  ? _kBioEmerald
                                  : (t.status == 'paused' ? Colors.redAccent : _kBioAmber),
                            ),
                            if (t.label != null && t.label!.isNotEmpty) ...[
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  t.label!,
                                  style: alnText(12, color: kAlnTextSec),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          t.siteTitle != null
                              ? 'Destino: ${t.siteTitle} (/bio/${t.siteSlug}) · ${t.tapCount} toques'
                              : 'Sem BioSite vinculado · ${t.nfcUrl}',
                          style: alnText(12, color: kAlnTextSec),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  Wrap(
                    spacing: 2,
                    children: [
                      IconButton(
                        tooltip: 'Copiar URL para gravar NFC',
                        icon: const Icon(Icons.copy_rounded, size: 18, color: _kBioCyan),
                        onPressed: () => _copy(t.nfcUrl, 'URL NFC (${t.code})'),
                      ),
                      IconButton(
                        tooltip: 'QR Code da Plaquinha',
                        icon: const Icon(Icons.qr_code_2_rounded, size: 18, color: _kBioPurple),
                        onPressed: () => _showQrModal(
                          title: 'Plaquinha ${t.code}',
                          url: t.nfcUrl,
                          subtitle: 'Grave este link no chip NFC ou imprima o QR Code atrás da plaquinha.',
                        ),
                      ),
                      IconButton(
                        tooltip: t.status == 'paused' ? 'Reativar' : 'Pausar',
                        icon: Icon(
                          t.status == 'paused' ? Icons.play_arrow_rounded : Icons.pause_rounded,
                          size: 18,
                          color: _kBioAmber,
                        ),
                        onPressed: () async {
                          await _repo.updateTag(
                            id: t.id,
                            status: t.status == 'paused' ? 'active' : 'paused',
                          );
                          _loadAll();
                        },
                      ),
                      IconButton(
                        tooltip: 'Excluir plaquinha',
                        icon: const Icon(Icons.delete_outline_rounded, size: 18, color: Colors.redAccent),
                        onPressed: () async {
                          await _repo.deleteTag(t.id);
                          _loadAll();
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
          ],
      ],
    );
  }

  String _weeklyReportMessage() {
    final firstSite = _sites.isNotEmpty ? _sites.first : null;
    final name = firstSite?.title ?? 'seu BioSite';
    return '📊 *Resumo Semanal BioFlow — $name*\n\n'
        '👀 Visualizações (7 dias): *${_analytics.views7d}*\n'
        '🖱️ Cliques nos links (7 dias): *${_analytics.clicks7d}*\n'
        '📡 Leituras NFC / QR (7 dias): *${_analytics.tags7d}*\n\n'
        '${firstSite != null ? '🔗 ${firstSite.publicUrl}' : ''}';
  }

  Widget _buildAnalyticsTab() {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: _analyticsChildren(),
    );
  }

  Future<void> _openStatsScreen(BioSite site) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (ctx) => Scaffold(
          backgroundColor: kAlnBackground,
          appBar: AppBar(
            backgroundColor: kAlnSurface,
            elevation: 0,
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Estatísticas', style: alnText(16, weight: FontWeight.w900)),
                Text(
                  site.title,
                  style: alnText(11, color: _kBioCyan),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 36),
            children: [
              _siteMetricsRow(site),
              const SizedBox(height: 16),
              _statsShareCard(site),
              const SizedBox(height: 16),
              ..._analyticsChildren(),
            ],
          ),
        ),
      ),
    );
    if (mounted) _loadAll(silent: true);
  }

  Widget _siteMetricsRow(BioSite site) {
    final ctr = site.viewsCount > 0
        ? ((site.clicksCount / site.viewsCount) * 100).toStringAsFixed(1)
        : '0.0';
    return LayoutBuilder(
      builder: (context, c) {
        final cards = [
          _clientMetricCard('Visitas no Site', '${site.viewsCount}', 'Pessoas que abriram',
              Icons.visibility_rounded, _kBioPurple),
          _clientMetricCard('Cliques nos Botões', '${site.clicksCount}', '$ctr% de conversão',
              Icons.touch_app_rounded, _kBioEmerald),
          _clientMetricCard('Leituras NFC / QR', '${_analytics.totalTaps}', 'Últimos 7 dias: ${_analytics.tags7d}',
              Icons.nfc_rounded, _kBioCyan),
        ];
        if (c.maxWidth >= 680) {
          return Row(
            children: [
              for (var i = 0; i < cards.length; i++) ...[
                if (i > 0) const SizedBox(width: 12),
                Expanded(child: cards[i]),
              ],
            ],
          );
        }
        return Column(
          children: [
            for (var i = 0; i < cards.length; i++) ...[
              cards[i],
              if (i < cards.length - 1) const SizedBox(height: 10),
            ],
          ],
        );
      },
    );
  }

  Widget _statsShareCard(BioSite site) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: kAlnBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Divulgar e Medir Origem', style: alnText(14, weight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text(
            'Use links prontos para saber quantos clientes vêm do Instagram, WhatsApp ou QR do balcão.',
            style: alnText(12, color: kAlnTextSec),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: () => _copy('${site.publicUrl}?source=instagram', 'Link para Instagram'),
                icon: const Icon(Icons.camera_alt_outlined, size: 15, color: _kBioPurple),
                label: Text('Copiar p/ Bio do Instagram',
                    style: alnText(12, weight: FontWeight.w700, color: _kBioPurple)),
              ),
              OutlinedButton.icon(
                onPressed: () => _copy('${site.publicUrl}?source=whatsapp', 'Link para WhatsApp'),
                icon: const Icon(Icons.chat_bubble_outline_rounded, size: 15, color: _kBioEmerald),
                label: Text('Copiar p/ WhatsApp',
                    style: alnText(12, weight: FontWeight.w700, color: _kBioEmerald)),
              ),
              OutlinedButton.icon(
                onPressed: () => _printCounterDisplayPdf(
                  title: site.title,
                  qrUrl: '${site.publicUrl}?source=qr',
                ),
                icon: const Icon(Icons.print_rounded, size: 15, color: _kBioAmber),
                label: Text('Imprimir Arte de Balcão (PDF)',
                    style: alnText(12, weight: FontWeight.w700, color: _kBioAmber)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  List<Widget> _analyticsChildren() {
    final ctr = _analytics.totalViews > 0
        ? ((_analytics.totalClicks / _analytics.totalViews) * 100).toStringAsFixed(1)
        : '0.0';
    final firstSite = _sites.isNotEmpty ? _sites.first : null;

    String sourceLabel(String key) {
      switch (key.toLowerCase()) {
        case 'nfc':
          return '📡 Plaquinha NFC';
        case 'qr':
          return '📷 QR Code Balcão';
        case 'instagram':
          return '📸 Instagram Bio';
        case 'whatsapp':
          return '💬 WhatsApp';
        default:
          return '🌐 Acesso Direto';
      }
    }

    return [
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            _kpiCard('BioSites Ativos', '${_analytics.totalSites}', _kBioPurple),
            _kpiCard('Plaquinhas NFC', '${_analytics.totalTags}', _kBioCyan),
            _kpiCard('Toques NFC', '${_analytics.totalTaps}', _kBioEmerald),
            _kpiCard('Visualizações', '${_analytics.totalViews}', _kBioAmber),
            _kpiCard('Cliques ($ctr% CTR)', '${_analytics.totalClicks}', const Color(0xFFF472B6)),
          ],
        ),
        const SizedBox(height: 20),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: kAlnSurface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: kAlnBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Acessos por Origem (30 dias)', style: alnText(14, weight: FontWeight.w800)),
              const SizedBox(height: 6),
              Text(
                'Compare quanto tráfego veio da plaquinha física, QR Code ou Instagram.',
                style: alnText(12, color: kAlnTextSec),
              ),
              const SizedBox(height: 12),
              if (_analytics.last30DaysBySource.isEmpty)
                Text('Ainda sem acessos registrados por origem.', style: alnText(12.5, color: kAlnTextSec))
              else
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: _analytics.last30DaysBySource.entries
                      .map((e) => _badge('${sourceLabel(e.key)}: ${e.value}', _kBioPurple))
                      .toList(),
                ),
              if (firstSite != null) ...[
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () => _copy('${firstSite.publicUrl}?source=instagram', 'Link Instagram'),
                      icon: const Icon(Icons.copy_rounded, size: 14, color: _kBioCyan),
                      label: Text('Copiar Link p/ Bio do Instagram',
                          style: alnText(11.5, weight: FontWeight.w700, color: _kBioCyan)),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => _copy('${firstSite.publicUrl}?source=whatsapp', 'Link WhatsApp'),
                      icon: const Icon(Icons.copy_rounded, size: 14, color: _kBioEmerald),
                      label: Text('Copiar Link p/ WhatsApp',
                          style: alnText(11.5, weight: FontWeight.w700, color: _kBioEmerald)),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: kAlnSurface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: _kBioEmerald.withValues(alpha: 0.35)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.chat_bubble_outline_rounded, size: 18, color: _kBioEmerald),
                  const SizedBox(width: 8),
                  Text('Resumo Semanal no WhatsApp (7 dias)', style: alnText(14, weight: FontWeight.w800)),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Visitas: ${_analytics.views7d}  •  Cliques: ${_analytics.clicks7d}  •  NFC/QR: ${_analytics.tags7d}',
                style: alnText(13, weight: FontWeight.w700, color: _kBioEmerald),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: () => _copy(_weeklyReportMessage(), 'Resumo semanal'),
                    icon: const Icon(Icons.copy_rounded, size: 15, color: _kBioCyan),
                    label: Text('Copiar Resumo', style: alnText(12, weight: FontWeight.w700, color: _kBioCyan)),
                  ),
                  ElevatedButton.icon(
                    onPressed: () {
                      final msg = Uri.encodeComponent(_weeklyReportMessage());
                      _openUrl('https://wa.me/?text=$msg');
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _kBioEmerald,
                      foregroundColor: Colors.black,
                    ),
                    icon: const Icon(Icons.send_rounded, size: 15),
                    label: Text('Enviar no WhatsApp',
                        style: alnText(12, weight: FontWeight.w800, color: Colors.black)),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: kAlnSurface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: kAlnBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Eventos nos últimos 30 dias', style: alnText(14, weight: FontWeight.w800)),
              const SizedBox(height: 12),
              if (_analytics.last30DaysByType.isEmpty)
                Text('Ainda sem eventos registrados.', style: alnText(12.5, color: kAlnTextSec))
              else
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: _analytics.last30DaysByType.entries
                      .map((e) => _badge('${e.key.toUpperCase()}: ${e.value}', _kBioCyan))
                      .toList(),
                ),
            ],
          ),
        ),
    ];
  }

  Widget _kpiCard(String label, String value, Color color) {
    return Container(
      width: 190,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: alnText(12, color: kAlnTextSec)),
          const SizedBox(height: 6),
          Text(value, style: alnText(22, weight: FontWeight.w800, color: color)),
        ],
      ),
    );
  }

  Widget _badge(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Text(text, style: alnText(10.5, weight: FontWeight.w700, color: color)),
    );
  }
}


InputDecoration _inputDeco(String label) {
  return InputDecoration(
    labelText: label,
    labelStyle: alnText(12, color: kAlnTextSec),
    filled: true,
    fillColor: kAlnSurfaceAlt,
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide.none,
    ),
  );
}
