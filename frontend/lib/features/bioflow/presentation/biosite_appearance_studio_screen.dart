import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/auth/auth_service.dart';
import '../../alinhamento/presentation/alinhamento_theme.dart';
import '../data/bioflow_repository.dart';

class BioSiteAppearanceStudioScreen extends ConsumerStatefulWidget {
  final BioSite site;

  const BioSiteAppearanceStudioScreen({super.key, required this.site});

  @override
  ConsumerState<BioSiteAppearanceStudioScreen> createState() =>
      _BioSiteAppearanceStudioScreenState();
}

class _BioSiteAppearanceStudioScreenState
    extends ConsumerState<BioSiteAppearanceStudioScreen> {
  final _repo = BioFlowRepository();
  late final TextEditingController _heroVideoCtrl;
  late final TextEditingController _directUrlCtrl;

  late String _accentHex;
  late String _bgHex;
  late String _titleColor;
  late String _fontFamily;
  late String _buttonStyle;
  late String _heroVideoScope;
  late bool _showVcard;
  late bool _directMode;
  late bool _active;

  Timer? _autoSaveTimer;
  bool _saving = false;
  bool _uploadingVideo = false;
  String _saveStatus = '';

  static const _accents = [
    '#8B5CF6',
    '#6366F1',
    '#3B82F6',
    '#06B6D4',
    '#14B8A6',
    '#10B981',
    '#84CC16',
    '#EAB308',
    '#F59E0B',
    '#F97316',
    '#EF4444',
    '#EC4899',
    '#D946EF',
    '#FFFFFF',
  ];

  static const _bgs = <String, String>{
    '#09090B': 'Preto Puro',
    '#111827': 'Grafite',
    '#1C1917': 'Carvão Quente',
    '#261708': 'Âmbar Escuro',
    '#0B1E3B': 'Azul Noite',
    '#1E1B4B': 'Índigo Profundo',
    '#1F1035': 'Roxo Profundo',
    '#07281D': 'Esmeralda',
    '#2A0D18': 'Bordô Escuro',
    '#2D1206': 'Bronze Escuro',
  };

  static const _presets = <({
    String name,
    String accent,
    String bg,
    String titleColor,
    String font,
    String button,
  })>[
    (
      name: 'Ouro & Luxo',
      accent: '#F59E0B',
      bg: '#09090B',
      titleColor: 'gradient',
      font: 'display',
      button: 'pill',
    ),
    (
      name: 'Neon Roxo',
      accent: '#8B5CF6',
      bg: '#1F1035',
      titleColor: '#FFFFFF',
      font: 'sans',
      button: 'glass',
    ),
    (
      name: 'Ciano Tech',
      accent: '#06B6D4',
      bg: '#0B1E3B',
      titleColor: 'gradient',
      font: 'mono',
      button: 'outline',
    ),
    (
      name: 'Esmeralda',
      accent: '#10B981',
      bg: '#07281D',
      titleColor: '#FFFFFF',
      font: 'sans',
      button: 'rounded',
    ),
    (
      name: 'Fogo & Brasa',
      accent: '#F97316',
      bg: '#261708',
      titleColor: 'gradient',
      font: 'serif',
      button: 'pill',
    ),
    (
      name: 'Minimalista',
      accent: '#FFFFFF',
      bg: '#111827',
      titleColor: '#FFFFFF',
      font: 'sans',
      button: 'outline',
    ),
  ];

  @override
  void initState() {
    super.initState();
    final s = widget.site;
    _accentHex = s.accentHex;
    final rawBg = s.bgHex.toUpperCase();
    _bgHex = rawBg == '#0B0D13' ? '#09090B' : rawBg;
    _titleColor = s.titleColor;
    _fontFamily = s.fontFamily;
    _buttonStyle = s.buttonStyle;
    _heroVideoScope = s.heroVideoScope;
    _showVcard = s.showVcard;
    _directMode = s.directMode;
    _active = s.active;
    _heroVideoCtrl = TextEditingController(text: s.heroVideoUrl ?? '');
    _directUrlCtrl = TextEditingController(text: s.directUrl ?? '');
    _heroVideoCtrl.addListener(_onTextChanged);
    _directUrlCtrl.addListener(_onTextChanged);
  }

  void _onTextChanged() {
    if (!mounted) return;
    setState(() {});
    _scheduleAutoSave();
  }

  @override
  void dispose() {
    _autoSaveTimer?.cancel();
    _heroVideoCtrl.dispose();
    _directUrlCtrl.dispose();
    super.dispose();
  }

  Color _parseHex(String hex, Color fallback) {
    try {
      final clean = hex.trim().replaceFirst('#', '');
      if (clean.length == 6) return Color(int.parse('0xFF$clean'));
    } catch (_) {}
    return fallback;
  }

  void _scheduleAutoSave() {
    _autoSaveTimer?.cancel();
    setState(() => _saveStatus = 'Salvando...');
    _autoSaveTimer = Timer(const Duration(milliseconds: 850), _persist);
  }

  Future<void> _persist() async {
    if (_saving || !mounted) return;
    _saving = true;
    final s = widget.site;
    try {
      await _repo.saveSite(
        id: s.id,
        title: s.title,
        slug: s.slug,
        subtitle: s.subtitle,
        bio: s.bio,
        avatarUrl: s.avatarUrl,
        template: s.template,
        accentHex: _accentHex,
        bgHex: _bgHex,
        titleColor: _titleColor,
        fontFamily: _fontFamily,
        buttonStyle: _buttonStyle,
        showVcard: _showVcard,
        wifiSsid: s.wifiSsid,
        wifiPassword: s.wifiPassword,
        wifiSecurity: s.wifiSecurity,
        galleryUrls: s.galleryUrls,
        heroVideoUrl: _heroVideoCtrl.text.trim().isEmpty ? null : _heroVideoCtrl.text.trim(),
        heroVideoScope: _heroVideoScope,
        ctaPrimaryLabel: s.ctaPrimaryLabel,
        ctaPrimaryUrl: s.ctaPrimaryUrl,
        ctaSecondaryLabel: s.ctaSecondaryLabel,
        ctaSecondaryUrl: s.ctaSecondaryUrl,
        floatingWhatsapp: s.floatingWhatsapp,
        statusOpen: s.statusOpen,
        statusBadge: s.statusBadge,
        statusHeadline: s.statusHeadline,
        statusCtaLabel: s.statusCtaLabel,
        statusCtaUrl: s.statusCtaUrl,
        statusRating: s.statusRating,
        statusFollowers: s.statusFollowers,
        catalogEyebrow: s.catalogEyebrow,
        catalogTitle: s.catalogTitle,
        catalogDescription: s.catalogDescription,
        catalogItems: s.catalogItems,
        hoursEyebrow: s.hoursEyebrow,
        hoursTitle: s.hoursTitle,
        hoursRows: s.hoursRows,
        testimonialsEyebrow: s.testimonialsEyebrow,
        testimonialsTitle: s.testimonialsTitle,
        testimonials: s.testimonials,
        finalCtaTitle: s.finalCtaTitle,
        finalCtaSubtitle: s.finalCtaSubtitle,
        mapAddress: s.mapAddress,
        mapEmbedUrl: s.mapEmbedUrl,
        footerCopyright: s.footerCopyright,
        orderBuilderEnabled: s.orderBuilderEnabled,
        orderBuilderMode: s.orderBuilderMode,
        orderBuilderEyebrow: s.orderBuilderEyebrow,
        orderBuilderTitle: s.orderBuilderTitle,
        orderBuilderSubtitle: s.orderBuilderSubtitle,
        orderBuilderItems: s.orderBuilderItems,
        paymentMethods: s.paymentMethods,
        storyEnabled: s.storyEnabled,
        storyEyebrow: s.storyEyebrow,
        storyTitle: s.storyTitle,
        storyBody: s.storyBody,
        storyImageUrl: s.storyImageUrl,
        storyFoundingYear: s.storyFoundingYear,
        storyFounderName: s.storyFounderName,
        storyQuote: s.storyQuote,
        storyMilestones: s.storyMilestones,
        isShowcaseModel: s.isShowcaseModel,
        blocks: s.blocks,
        directMode: _directMode,
        directUrl: _directUrlCtrl.text.trim().isEmpty ? null : _directUrlCtrl.text.trim(),
        active: _active,
      );
      if (mounted) {
        setState(() => _saveStatus = 'Salvo automaticamente');
      }
    } catch (_) {
      if (mounted) {
        setState(() => _saveStatus = 'Erro ao salvar');
      }
    } finally {
      _saving = false;
    }
  }

  Future<void> _pickCustomHex({
    required String title,
    required String currentHex,
    required ValueChanged<String> onSelected,
  }) async {
    final ctrl = TextEditingController(
      text: currentHex.startsWith('#') ? currentHex : '#FFFFFF',
    );
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          backgroundColor: kAlnSurfaceAlt,
          title: Text(title, style: alnText(15, weight: FontWeight.w800)),
          content: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: _parseHex(ctrl.text, Colors.white),
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white30, width: 1.5),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: ctrl,
                  style: alnText(13),
                  decoration: InputDecoration(
                    labelText: 'Código HEX (ex: #FFD700)',
                    labelStyle: alnText(12, color: kAlnTextSec),
                  ),
                  onChanged: (_) => setS(() {}),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
            ElevatedButton(
              onPressed: () {
                var v = ctrl.text.trim().toUpperCase();
                if (!v.startsWith('#')) v = '#$v';
                if (RegExp(r'^#[0-9A-F]{6}$').hasMatch(v)) {
                  onSelected(v);
                  Navigator.pop(ctx);
                }
              },
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF8B5CF6)),
              child: const Text('Aplicar'),
            ),
          ],
        ),
      ),
    );
    ctrl.dispose();
  }

  Future<void> _pickAndUploadVideo() async {
    final file = await ImagePicker().pickVideo(source: ImageSource.gallery);
    if (file == null) return;
    setState(() => _uploadingVideo = true);
    try {
      final bytes = await file.readAsBytes();
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_jwt_token') ?? '';
      final url = await ref.read(authServiceProvider).uploadFile(
            token: token,
            fileBytes: bytes,
            filename: file.name,
          );
      if (!mounted) return;
      _heroVideoCtrl.text = url;
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao enviar vídeo: $e'), backgroundColor: Colors.redAccent),
        );
      }
    } finally {
      if (mounted) setState(() => _uploadingVideo = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final accent = _parseHex(_accentHex, const Color(0xFF8B5CF6));
    final bg = _parseHex(_bgHex, const Color(0xFF09090B));
    final s = widget.site;
    final cta1 = s.ctaPrimaryLabel?.trim().isNotEmpty == true
        ? s.ctaPrimaryLabel!.trim()
        : 'WhatsApp';
    final cta2 = s.ctaSecondaryLabel?.trim().isNotEmpty == true
        ? s.ctaSecondaryLabel!.trim()
        : '@instagram';

    return Scaffold(
      backgroundColor: kAlnBackground,
      appBar: AppBar(
        backgroundColor: kAlnSurface,
        elevation: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Visual & Hero Studio', style: alnText(16, weight: FontWeight.w800)),
            Text(
              _saveStatus.isEmpty ? s.title : '$_saveStatus • ${s.title}',
              style: alnText(
                11,
                color: _saveStatus == 'Salvo automaticamente'
                    ? const Color(0xFF10B981)
                    : kAlnTextSec,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Abrir Site',
            icon: const Icon(Icons.open_in_new_rounded, color: Color(0xFF06B6D4)),
            onPressed: () {
              final uri = Uri.tryParse(s.publicUrl);
              if (uri != null) launchUrl(uri, mode: LaunchMode.externalApplication);
            },
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: Column(
        children: [
          // Live Epic Hero Preview Banner
          Container(
            width: double.infinity,
            margin: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 20),
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: Alignment.topCenter,
                radius: 1.25,
                colors: [accent.withValues(alpha: 0.28), bg],
              ),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: accent.withValues(alpha: 0.45)),
              boxShadow: [
                BoxShadow(
                  color: accent.withValues(alpha: 0.16),
                  blurRadius: 24,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Column(
              children: [
                if (_heroVideoCtrl.text.trim().isNotEmpty)
                  Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                    decoration: BoxDecoration(
                      color: Colors.black54,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: accent.withValues(alpha: 0.5)),
                    ),
                    child: Text(
                      _heroVideoScope == 'full'
                          ? '🌌 Vídeo em todo o fundo'
                          : '🎬 Vídeo na Hero',
                      style: alnText(10, weight: FontWeight.w700, color: accent),
                    ),
                  ),
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: accent, width: 2),
                    color: accent.withValues(alpha: 0.2),
                  ),
                  child: (s.avatarUrl != null && s.avatarUrl!.isNotEmpty)
                      ? ClipOval(
                          child: Image.network(
                            s.avatarUrl!,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => Center(
                              child: Text(
                                s.title.isNotEmpty ? s.title[0] : 'B',
                                style: alnText(20, weight: FontWeight.w900),
                              ),
                            ),
                          ),
                        )
                      : Center(
                          child: Text(
                            s.title.isNotEmpty ? s.title[0] : 'B',
                            style: alnText(20, weight: FontWeight.w900),
                          ),
                        ),
                ),
                const SizedBox(height: 10),
                if (_titleColor == 'gradient')
                  ShaderMask(
                    shaderCallback: (bounds) => LinearGradient(
                      colors: [accent, const Color(0xFFFDE68A)],
                    ).createShader(bounds),
                    child: Text(
                      s.title,
                      textAlign: TextAlign.center,
                      style: _previewTitleStyle(Colors.white),
                    ),
                  )
                else
                  Text(
                    s.title,
                    textAlign: TextAlign.center,
                    style: _previewTitleStyle(_parseHex(_titleColor, Colors.white)),
                  ),
                const SizedBox(height: 12),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(
                        gradient: (_buttonStyle == 'outline' || _buttonStyle == 'glass')
                            ? null
                            : LinearGradient(colors: [accent, const Color(0xFFFDE68A)]),
                        color: _buttonStyle == 'outline'
                            ? Colors.transparent
                            : (_buttonStyle == 'glass'
                                ? Colors.white.withValues(alpha: 0.14)
                                : null),
                        border: _buttonStyle == 'outline'
                            ? Border.all(color: accent, width: 1.5)
                            : (_buttonStyle == 'glass'
                                ? Border.all(color: Colors.white24)
                                : null),
                        borderRadius: BorderRadius.circular(_buttonStyle == 'rounded' ? 10 : 999),
                      ),
                      child: Text(
                        cta1,
                        style: alnText(
                          11,
                          weight: FontWeight.w800,
                          color: (_buttonStyle == 'outline' || _buttonStyle == 'glass')
                              ? Colors.white
                              : Colors.black87,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.black54,
                        borderRadius: BorderRadius.circular(_buttonStyle == 'rounded' ? 10 : 999),
                        border: Border.all(color: Colors.white24),
                      ),
                      child: Text(cta2, style: alnText(11, weight: FontWeight.w700)),
                    ),
                    if (_showVcard)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: Colors.white12,
                          borderRadius: BorderRadius.circular(_buttonStyle == 'rounded' ? 10 : 999),
                          border: Border.all(color: Colors.white24),
                        ),
                        child: Text('📇 Salvar Agenda', style: alnText(11, weight: FontWeight.w700)),
                      ),
                  ],
                ),
              ],
            ),
          ),

          // Scrollable Controls
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
              children: [
                _cardSection(
                  'Temas Prontos com 1 Toque',
                  SizedBox(
                    height: 74,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: _presets.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 10),
                      itemBuilder: (_, i) {
                        final p = _presets[i];
                        final pAccent = _parseHex(p.accent, Colors.amber);
                        final pBg = _parseHex(p.bg, Colors.black);
                        final selected = _accentHex.toUpperCase() == p.accent.toUpperCase() &&
                            _bgHex.toUpperCase() == p.bg.toUpperCase();
                        return InkWell(
                          onTap: () {
                            setState(() {
                              _accentHex = p.accent;
                              _bgHex = p.bg;
                              _titleColor = p.titleColor;
                              _fontFamily = p.font;
                              _buttonStyle = p.button;
                            });
                            _scheduleAutoSave();
                          },
                          borderRadius: BorderRadius.circular(14),
                          child: Container(
                            width: 118,
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [pAccent.withValues(alpha: 0.28), pBg],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: selected ? Colors.white : pAccent.withValues(alpha: 0.4),
                                width: selected ? 2 : 1,
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Container(
                                  width: 18,
                                  height: 18,
                                  decoration: BoxDecoration(color: pAccent, shape: BoxShape.circle),
                                ),
                                Text(p.name, style: alnText(11.5, weight: FontWeight.w800)),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                _cardSection(
                  'Cores & Fundo',
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Cor de destaque', style: alnText(12, color: kAlnTextSec, weight: FontWeight.w700)),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 10,
                        runSpacing: 8,
                        children: [
                          for (final hex in _accents)
                            GestureDetector(
                              onTap: () {
                                setState(() => _accentHex = hex);
                                _scheduleAutoSave();
                              },
                              child: Container(
                                width: 30,
                                height: 30,
                                decoration: BoxDecoration(
                                  color: _parseHex(hex, Colors.purple),
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: _accentHex.toUpperCase() == hex.toUpperCase()
                                        ? Colors.white
                                        : Colors.white24,
                                    width: _accentHex.toUpperCase() == hex.toUpperCase() ? 2.5 : 1,
                                  ),
                                ),
                              ),
                            ),
                          GestureDetector(
                            onTap: () => _pickCustomHex(
                              title: 'Cor de destaque HEX',
                              currentHex: _accentHex,
                              onSelected: (v) {
                                setState(() => _accentHex = v);
                                _scheduleAutoSave();
                              },
                            ),
                            child: Container(
                              width: 30,
                              height: 30,
                              decoration: BoxDecoration(
                                color: kAlnSurfaceAlt,
                                shape: BoxShape.circle,
                                border: Border.all(color: Colors.white24),
                              ),
                              child: const Icon(Icons.colorize_rounded, size: 15, color: Colors.white70),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Text('Cor do título', style: alnText(12, color: kAlnTextSec, weight: FontWeight.w700)),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 10,
                        runSpacing: 8,
                        children: [
                          GestureDetector(
                            onTap: () {
                              setState(() => _titleColor = 'gradient');
                              _scheduleAutoSave();
                            },
                            child: Container(
                              width: 30,
                              height: 30,
                              decoration: BoxDecoration(
                                gradient: LinearGradient(colors: [accent, const Color(0xFFFDE68A)]),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: _titleColor == 'gradient' ? Colors.white : Colors.transparent,
                                  width: 2.5,
                                ),
                              ),
                              child: const Icon(Icons.auto_awesome, size: 14, color: Colors.black87),
                            ),
                          ),
                          for (final hex in ['#FFFFFF', '#FDE68A', '#E4E4E7', ..._accents.where((h) => h != '#FFFFFF')])
                            GestureDetector(
                              onTap: () {
                                setState(() => _titleColor = hex);
                                _scheduleAutoSave();
                              },
                              child: Container(
                                width: 30,
                                height: 30,
                                decoration: BoxDecoration(
                                  color: _parseHex(hex, Colors.white),
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: _titleColor.toUpperCase() == hex.toUpperCase()
                                        ? const Color(0xFF06B6D4)
                                        : Colors.white24,
                                    width: _titleColor.toUpperCase() == hex.toUpperCase() ? 2.5 : 1,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Text('Fundo da página', style: alnText(12, color: kAlnTextSec, weight: FontWeight.w700)),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: _bgs.entries.map((e) {
                          final selected = _bgHex.toUpperCase() == e.key.toUpperCase();
                          return ChoiceChip(
                            selected: selected,
                            onSelected: (_) {
                              setState(() => _bgHex = e.key);
                              _scheduleAutoSave();
                            },
                            avatar: CircleAvatar(backgroundColor: _parseHex(e.key, Colors.black), radius: 8),
                            label: Text(e.value, style: alnText(12, weight: FontWeight.w600)),
                            backgroundColor: kAlnSurfaceAlt,
                            selectedColor: accent.withValues(alpha: 0.24),
                          );
                        }).toList(),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                _cardSection(
                  'Tipografia & Estilo dos Botões',
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: const [
                          ('sans', 'Moderna'),
                          ('display', 'Impacto'),
                          ('serif', 'Elegante'),
                          ('mono', 'Tech'),
                        ].map((item) {
                          return ChoiceChip(
                            selected: _fontFamily == item.$1,
                            onSelected: (_) {
                              setState(() => _fontFamily = item.$1);
                              _scheduleAutoSave();
                            },
                            label: Text(item.$2, style: alnText(12, weight: FontWeight.w600)),
                            backgroundColor: kAlnSurfaceAlt,
                            selectedColor: accent.withValues(alpha: 0.24),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: const [
                          ('pill', 'Pílula Cheia'),
                          ('rounded', 'Arredondado'),
                          ('outline', 'Contorno Neon'),
                          ('glass', 'Vidro (Glass)'),
                        ].map((item) {
                          return ChoiceChip(
                            selected: _buttonStyle == item.$1,
                            onSelected: (_) {
                              setState(() => _buttonStyle = item.$1);
                              _scheduleAutoSave();
                            },
                            label: Text(item.$2, style: alnText(12, weight: FontWeight.w600)),
                            backgroundColor: kAlnSurfaceAlt,
                            selectedColor: accent.withValues(alpha: 0.24),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 8),
                      Material(
                        type: MaterialType.transparency,
                        child: SwitchListTile.adaptive(
                          contentPadding: EdgeInsets.zero,
                          value: _showVcard,
                          activeThumbColor: const Color(0xFF06B6D4),
                          title: Text('Botão "Salvar na Agenda (.vcf)"', style: alnText(13, weight: FontWeight.w700)),
                          onChanged: (v) {
                            setState(() => _showVcard = v);
                            _scheduleAutoSave();
                          },
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                _cardSection(
                  'Vídeo de Fundo & Visibilidade',
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _heroVideoCtrl,
                              style: alnText(12.5),
                              decoration: InputDecoration(
                                labelText: 'URL do Vídeo (.mp4 opcional)',
                                labelStyle: alnText(11.5, color: kAlnTextSec),
                                filled: true,
                                fillColor: kAlnSurfaceAlt,
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide.none,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          ElevatedButton.icon(
                            onPressed: _uploadingVideo ? null : _pickAndUploadVideo,
                            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF8B5CF6)),
                            icon: const Icon(Icons.video_call_rounded, size: 16),
                            label: Text(_uploadingVideo ? 'Enviando...' : 'Enviar'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          ChoiceChip(
                            selected: _heroVideoScope == 'hero',
                            onSelected: (_) {
                              setState(() => _heroVideoScope = 'hero');
                              _scheduleAutoSave();
                            },
                            label: Text('🎬 Somente na Hero', style: alnText(12, weight: FontWeight.w600)),
                            backgroundColor: kAlnSurfaceAlt,
                            selectedColor: accent.withValues(alpha: 0.24),
                          ),
                          ChoiceChip(
                            selected: _heroVideoScope == 'full',
                            onSelected: (_) {
                              setState(() => _heroVideoScope = 'full');
                              _scheduleAutoSave();
                            },
                            label: Text('🌌 Todo o fundo da página', style: alnText(12, weight: FontWeight.w600)),
                            backgroundColor: kAlnSurfaceAlt,
                            selectedColor: const Color(0xFF06B6D4).withValues(alpha: 0.24),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Material(
                        type: MaterialType.transparency,
                        child: SwitchListTile.adaptive(
                          contentPadding: EdgeInsets.zero,
                          value: _active,
                          activeThumbColor: const Color(0xFF10B981),
                          title: Text('BioSite Ativo (no ar)', style: alnText(13, weight: FontWeight.w700)),
                          onChanged: (v) {
                            setState(() => _active = v);
                            _scheduleAutoSave();
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  TextStyle _previewTitleStyle(Color color) {
    return TextStyle(
      fontSize: 19,
      fontWeight: FontWeight.w900,
      color: color,
      fontFamily: _fontFamily == 'serif'
          ? 'serif'
          : (_fontFamily == 'mono' ? 'monospace' : null),
      letterSpacing: _fontFamily == 'display' ? 1.2 : 0.3,
    );
  }

  Widget _cardSection(String title, Widget child) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: kAlnBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: alnText(14, weight: FontWeight.w800)),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}
