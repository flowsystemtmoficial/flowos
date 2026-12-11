import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/auth/auth_service.dart';
import '../../alinhamento/presentation/alinhamento_theme.dart';
import '../data/bioflow_repository.dart';

const _kEssPurple = Color(0xFF8B5CF6);
const _kEssCyan = Color(0xFF06B6D4);
const _kEssEmerald = Color(0xFF10B981);
const _kEssAmber = Color(0xFFF59E0B);

class BioSiteEssentialScreen extends ConsumerStatefulWidget {
  final BioSite site;

  const BioSiteEssentialScreen({super.key, required this.site});

  @override
  ConsumerState<BioSiteEssentialScreen> createState() =>
      _BioSiteEssentialScreenState();
}

class _BioSiteEssentialScreenState
    extends ConsumerState<BioSiteEssentialScreen> {
  static const _templates = <String, String>{
    'comercio': 'Comércio / Restaurante',
    'cartao': 'Cartão de Visita NFC',
    'barbearia': 'Barbearia / Clínica',
    'corretor': 'Corretor / Imóveis',
  };

  final _repo = BioFlowRepository();

  late String _template;
  late TextEditingController _companyCtrl;
  late TextEditingController _titleCtrl;
  late TextEditingController _slugCtrl;
  late TextEditingController _subtitleCtrl;
  late TextEditingController _bioCtrl;
  late TextEditingController _avatarCtrl;
  late TextEditingController _phoneCtrl;
  late TextEditingController _instagramCtrl;
  late TextEditingController _googleRatingCtrl;
  late TextEditingController _googleReviewsCtrl;
  late TextEditingController _googleUrlCtrl;

  late TextEditingController _cta1LabelCtrl;
  late TextEditingController _cta1UrlCtrl;
  late TextEditingController _cta2LabelCtrl;
  late TextEditingController _cta2UrlCtrl;
  late TextEditingController _floatingWaCtrl;
  late TextEditingController _statusCtaUrlCtrl;
  late TextEditingController _statusRatingCtrl;
  late List<BioBlock> _blocks;

  bool _showAdvanced = false;
  bool _uploadingAvatar = false;
  bool _saving = false;
  String _saveStatus = 'Sincronizado';
  Timer? _autoSaveTimer;

  @override
  void initState() {
    super.initState();
    final s = widget.site;
    _template = _templates.containsKey(s.template) ? s.template : 'comercio';
    _companyCtrl = TextEditingController(text: s.title);
    _titleCtrl = TextEditingController(text: s.title);
    _slugCtrl = TextEditingController(text: s.slug);
    _subtitleCtrl = TextEditingController(text: s.subtitle ?? '');
    _bioCtrl = TextEditingController(text: s.bio ?? '');
    _avatarCtrl = TextEditingController(text: s.avatarUrl ?? '');

    final initialPhone =
        (s.floatingWhatsapp != null && s.floatingWhatsapp!.isNotEmpty)
            ? s.floatingWhatsapp!
            : (s.blocks
                    .where((b) =>
                        b.type == 'whatsapp' &&
                        (b.value ?? '').isNotEmpty &&
                        b.value != '85999999999')
                    .map((b) => b.value!)
                    .firstOrNull ??
                '');

    final initialIg =
        (s.ctaSecondaryLabel != null && s.ctaSecondaryLabel!.startsWith('@'))
            ? s.ctaSecondaryLabel!
            : (s.blocks
                    .where((b) =>
                        b.type == 'instagram' &&
                        (b.value ?? '').isNotEmpty &&
                        b.value != 'seuperfil')
                    .map((b) => '@${b.value!.replaceFirst('@', '')}')
                    .firstOrNull ??
                '');

    _phoneCtrl = TextEditingController(text: initialPhone);
    _instagramCtrl = TextEditingController(text: initialIg);

    final ratingMatch = RegExp(r'^(\d+(?:[.,]\d+)?)\s*(?:·|-)?\s*(\d+)?')
        .firstMatch((s.subtitle ?? '').trim());
    final initialGoogleUrl = s.blocks
            .where((b) =>
                b.type == 'google_review' &&
                (b.url ?? '').isNotEmpty &&
                b.url != 'https://g.page/r/')
            .map((b) => b.url!)
            .firstOrNull ??
        '';

    _googleRatingCtrl =
        TextEditingController(text: ratingMatch?.group(1) ?? '');
    _googleReviewsCtrl =
        TextEditingController(text: ratingMatch?.group(2) ?? '');
    _googleUrlCtrl = TextEditingController(text: initialGoogleUrl);

    _cta1LabelCtrl = TextEditingController(text: s.ctaPrimaryLabel ?? '');
    _cta1UrlCtrl = TextEditingController(text: s.ctaPrimaryUrl ?? '');
    _cta2LabelCtrl = TextEditingController(text: s.ctaSecondaryLabel ?? '');
    _cta2UrlCtrl = TextEditingController(text: s.ctaSecondaryUrl ?? '');
    _floatingWaCtrl = TextEditingController(text: s.floatingWhatsapp ?? '');
    _statusCtaUrlCtrl = TextEditingController(text: s.statusCtaUrl ?? '');
    _statusRatingCtrl = TextEditingController(text: s.statusRating ?? '');
    _blocks = List<BioBlock>.from(s.blocks);

    for (final c in [
      _titleCtrl,
      _slugCtrl,
      _subtitleCtrl,
      _bioCtrl,
      _avatarCtrl,
    ]) {
      c.addListener(_onTextChanged);
    }
  }

  @override
  void dispose() {
    _autoSaveTimer?.cancel();
    for (final c in [
      _companyCtrl,
      _titleCtrl,
      _slugCtrl,
      _subtitleCtrl,
      _bioCtrl,
      _avatarCtrl,
      _phoneCtrl,
      _instagramCtrl,
      _googleRatingCtrl,
      _googleReviewsCtrl,
      _googleUrlCtrl,
      _cta1LabelCtrl,
      _cta1UrlCtrl,
      _cta2LabelCtrl,
      _cta2UrlCtrl,
      _floatingWaCtrl,
      _statusCtaUrlCtrl,
      _statusRatingCtrl,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  void _onTextChanged() {
    if (!mounted) return;
    setState(() {});
    _scheduleAutoSave();
  }

  void _onCompanyChanged(String value) {
    final upper = value.toUpperCase();
    _titleCtrl.text = upper;
    setState(() {});
    _scheduleAutoSave();
  }

  void _applyPhoneAutoFill(String raw) {
    final digits = raw.replaceAll(RegExp(r'\D'), '');
    if (digits.isEmpty) {
      _scheduleAutoSave();
      return;
    }
    final waPhone = digits.startsWith('55') ? digits : '55$digits';
    final waUrl = 'https://wa.me/$waPhone';
    setState(() {
      _floatingWaCtrl.text = digits;
      if (_cta1LabelCtrl.text.trim().isEmpty ||
          _cta1LabelCtrl.text.trim() == 'Agendar pelo WhatsApp') {
        _cta1LabelCtrl.text = 'WhatsApp';
      }
      _cta1UrlCtrl.text = waUrl;
      if (_statusCtaUrlCtrl.text.trim().isEmpty ||
          _statusCtaUrlCtrl.text.contains('wa.me/')) {
        _statusCtaUrlCtrl.text = waUrl;
      }
      _blocks = _blocks
          .map((b) =>
              b.type == 'whatsapp' ? b.copyWith(value: digits, url: waUrl) : b)
          .toList();
    });
    _scheduleAutoSave();
  }

  void _applyInstagramAutoFill(String raw) {
    final clean = raw
        .trim()
        .replaceFirst(RegExp(r'^https?://(www\.)?instagram\.com/'), '')
        .split('/')
        .first
        .split('?')
        .first
        .replaceAll('@', '')
        .trim();
    if (clean.isEmpty) {
      _scheduleAutoSave();
      return;
    }
    final handle = '@$clean';
    final igUrl = 'https://instagram.com/$clean';
    setState(() {
      _cta2LabelCtrl.text = handle;
      _cta2UrlCtrl.text = igUrl;
      _blocks = _blocks
          .map((b) => b.type == 'instagram'
              ? b.copyWith(title: handle, value: clean, url: igUrl)
              : b)
          .toList();
    });
    _scheduleAutoSave();
  }

  void _applyGoogleAutoFill() {
    final rating = _googleRatingCtrl.text.trim();
    final reviews = _googleReviewsCtrl.text.trim();
    final gUrl = _googleUrlCtrl.text.trim();
    setState(() {
      if (rating.isNotEmpty || reviews.isNotEmpty) {
        final rText = rating.isNotEmpty ? rating : '5';
        _subtitleCtrl.text = reviews.isNotEmpty
            ? '$rText · $reviews avaliações no Google'
            : '$rText no Google';
        _statusRatingCtrl.text = reviews.isNotEmpty
            ? '$rText · $reviews avaliações'
            : '$rText no Google';
      }
      _blocks = _blocks.map((b) {
        if (b.type != 'google_review') return b;
        return b.copyWith(
          title: rating.isNotEmpty ? 'Nota $rating no Google' : b.title,
          url: gUrl.isNotEmpty ? gUrl : b.url,
        );
      }).toList();
    });
    _scheduleAutoSave();
  }

  void _scheduleAutoSave() {
    _autoSaveTimer?.cancel();
    if (mounted) {
      setState(() => _saveStatus = 'Alterações pendentes...');
    }
    _autoSaveTimer = Timer(const Duration(milliseconds: 850), _saveNow);
  }

  Future<void> _saveNow() async {
    if (_saving) return;
    if (_titleCtrl.text.trim().isEmpty) {
      if (mounted) {
        setState(() => _saveStatus = 'Informe o Nome da Empresa');
      }
      return;
    }
    setState(() {
      _saving = true;
      _saveStatus = 'Salvando...';
    });
    final s = widget.site;
    try {
      await _repo.saveSite(
        id: s.id,
        title: _titleCtrl.text.trim().toUpperCase(),
        slug: _slugCtrl.text.trim(),
        subtitle: _subtitleCtrl.text.trim().isEmpty
            ? null
            : _subtitleCtrl.text.trim(),
        bio: _bioCtrl.text.trim().isEmpty ? null : _bioCtrl.text.trim(),
        avatarUrl:
            _avatarCtrl.text.trim().isEmpty ? null : _avatarCtrl.text.trim(),
        template: _template,
        accentHex: s.accentHex,
        bgHex: s.bgHex,
        titleColor: s.titleColor,
        fontFamily: s.fontFamily,
        buttonStyle: s.buttonStyle,
        showVcard: s.showVcard,
        wifiSsid: s.wifiSsid,
        wifiPassword: s.wifiPassword,
        wifiSecurity: s.wifiSecurity,
        galleryUrls: s.galleryUrls,
        heroVideoUrl: s.heroVideoUrl,
        heroVideoScope: s.heroVideoScope,
        ctaPrimaryLabel: _cta1LabelCtrl.text.trim().isEmpty
            ? null
            : _cta1LabelCtrl.text.trim(),
        ctaPrimaryUrl: _cta1UrlCtrl.text.trim().isEmpty
            ? null
            : _cta1UrlCtrl.text.trim(),
        ctaSecondaryLabel: _cta2LabelCtrl.text.trim().isEmpty
            ? null
            : _cta2LabelCtrl.text.trim(),
        ctaSecondaryUrl: _cta2UrlCtrl.text.trim().isEmpty
            ? null
            : _cta2UrlCtrl.text.trim(),
        floatingWhatsapp: _floatingWaCtrl.text.trim().isEmpty
            ? null
            : _floatingWaCtrl.text.trim(),
        statusOpen: s.statusOpen,
        statusBadge: s.statusBadge,
        statusHeadline: s.statusHeadline,
        statusCtaLabel: s.statusCtaLabel,
        statusCtaUrl: _statusCtaUrlCtrl.text.trim().isEmpty
            ? null
            : _statusCtaUrlCtrl.text.trim(),
        statusRating: _statusRatingCtrl.text.trim().isEmpty
            ? null
            : _statusRatingCtrl.text.trim(),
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
        blocks: _blocks,
        directMode: s.directMode,
        directUrl: s.directUrl,
        active: s.active,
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

  Future<void> _pickAndUploadAvatar() async {
    final picker = ImagePicker();
    final file =
        await picker.pickImage(source: ImageSource.gallery, imageQuality: 90);
    if (file == null) return;
    setState(() => _uploadingAvatar = true);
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
      _avatarCtrl.text = url;
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text('Erro ao enviar logo: $e'),
            backgroundColor: Colors.redAccent),
      );
    } finally {
      if (mounted) setState(() => _uploadingAvatar = false);
    }
  }

  InputDecoration _deco(String label) => InputDecoration(
        labelText: label,
        labelStyle: alnText(11.5, color: kAlnTextSec),
        filled: true,
        fillColor: kAlnSurfaceAlt,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      );

  Widget _responsiveTwoFields(Widget first, Widget second) {
    return LayoutBuilder(
      builder: (context, c) {
        if (c.maxWidth >= 540) {
          return Row(
            children: [
              Expanded(child: first),
              const SizedBox(width: 10),
              Expanded(child: second),
            ],
          );
        }
        return Column(
          children: [
            first,
            const SizedBox(height: 10),
            second,
          ],
        );
      },
    );
  }

  Widget _cardSection(String title, IconData icon, Color color, Widget child) {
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
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 16, color: color),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(title, style: alnText(14, weight: FontWeight.w800)),
              ),
            ],
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }

  Widget _liveIdentityCard() {
    final avatar = _avatarCtrl.text.trim();
    final title = _titleCtrl.text.trim().isNotEmpty
        ? _titleCtrl.text.trim()
        : 'SUA EMPRESA';
    final sub = _subtitleCtrl.text.trim();
    final bio = _bioCtrl.text.trim();
    final phone = _phoneCtrl.text.trim();
    final ig = _instagramCtrl.text.trim();

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            _kEssPurple.withValues(alpha: 0.22),
            _kEssCyan.withValues(alpha: 0.08),
            kAlnSurface,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _kEssPurple.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ClipOval(
                child: Container(
                  width: 56,
                  height: 56,
                  color: kAlnSurfaceAlt,
                  child: avatar.isNotEmpty
                      ? Image.network(
                          avatar,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => const Icon(
                              Icons.storefront_rounded,
                              color: Colors.white54),
                        )
                      : const Icon(Icons.storefront_rounded,
                          color: Colors.white54, size: 26),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: alnText(16, weight: FontWeight.w900),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (sub.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        sub,
                        style: alnText(11.5, color: _kEssAmber, weight: FontWeight.w700),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                    const SizedBox(height: 4),
                    Text(
                      _templates[_template] ?? _template,
                      style: alnText(11, color: kAlnTextSec),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (bio.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              bio,
              style: alnText(12, color: kAlnTextSec),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
          if (phone.isNotEmpty || ig.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                if (phone.isNotEmpty)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: _kEssEmerald.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text('💬 $phone',
                        style: alnText(11,
                            color: _kEssEmerald, weight: FontWeight.w700)),
                  ),
                if (ig.isNotEmpty)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: _kEssPurple.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text('📸 $ig',
                        style: alnText(11,
                            color: _kEssPurple, weight: FontWeight.w700)),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final avatar = _avatarCtrl.text.trim();

    return Scaffold(
      backgroundColor: kAlnBackground,
      appBar: AppBar(
        backgroundColor: kAlnSurface,
        elevation: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Essencial · Identidade',
                style: alnText(16, weight: FontWeight.w900)),
            Text(
              '${widget.site.title} · $_saveStatus',
              style: alnText(11, color: _kEssCyan),
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
        actions: [
          TextButton.icon(
            onPressed: () => launchUrl(
              Uri.parse(widget.site.publicUrl),
              mode: LaunchMode.externalApplication,
            ),
            icon: const Icon(Icons.open_in_new_rounded,
                size: 16, color: _kEssCyan),
            label: Text('Abrir',
                style:
                    alnText(12, weight: FontWeight.w700, color: _kEssCyan)),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 36),
        children: [
          _liveIdentityCard(),
          const SizedBox(height: 16),

          // 1. Identidade Principal
          _cardSection(
            'Identidade da Empresa',
            Icons.badge_rounded,
            _kEssPurple,
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: _template,
                  dropdownColor: kAlnSurfaceAlt,
                  isExpanded: true,
                  style: alnText(13),
                  decoration: _deco('Template / Nicho'),
                  items: _templates.entries
                      .map((e) =>
                          DropdownMenuItem(value: e.key, child: Text(e.value)))
                      .toList(),
                  onChanged: (v) {
                    if (v == null) return;
                    setState(() => _template = v);
                    _scheduleAutoSave();
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _companyCtrl,
                  style: alnText(13),
                  textCapitalization: TextCapitalization.characters,
                  inputFormatters: [
                    TextInputFormatter.withFunction(
                      (oldValue, newValue) =>
                          newValue.copyWith(text: newValue.text.toUpperCase()),
                    ),
                  ],
                  decoration: _deco('Nome da Empresa *'),
                  onChanged: _onCompanyChanged,
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _bioCtrl,
                  maxLines: 3,
                  style: alnText(13),
                  decoration: _deco('Bio curta (opcional)'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // 2. Logo da Empresa
          _cardSection(
            'Logo da Marca',
            Icons.image_rounded,
            _kEssCyan,
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    ClipOval(
                      child: Container(
                        width: 52,
                        height: 52,
                        color: kAlnSurfaceAlt,
                        child: avatar.isNotEmpty
                            ? Image.network(
                                avatar,
                                fit: BoxFit.cover,
                                errorBuilder: (_, _, _) => const Icon(
                                    Icons.image_not_supported_outlined,
                                    color: Colors.white38),
                              )
                            : const Icon(Icons.image_outlined,
                                color: Colors.white38),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _avatarCtrl,
                        style: alnText(12.5),
                        decoration: _deco('URL da Logo (opcional)'),
                      ),
                    ),
                    if (avatar.isNotEmpty)
                      IconButton(
                        tooltip: 'Limpar logo',
                        onPressed: () => _avatarCtrl.clear(),
                        icon: const Icon(Icons.close_rounded,
                            color: Colors.redAccent, size: 18),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: _uploadingAvatar ? null : _pickAndUploadAvatar,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _kEssCyan,
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                    icon: _uploadingAvatar
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: Colors.black),
                          )
                        : const Icon(Icons.cloud_upload_rounded, size: 18),
                    label: Text(
                      _uploadingAvatar ? 'Enviando Logo...' : 'Enviar Logo',
                      style: alnText(13,
                          weight: FontWeight.w800, color: Colors.black),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // 3. Contatos Rápidos & Google
          _cardSection(
            'Contatos Rápidos & Google',
            Icons.bolt_rounded,
            _kEssEmerald,
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Ao preencher WhatsApp, Instagram ou Nota Google, os botões principais do site são atualizados automaticamente.',
                  style: alnText(12, color: kAlnTextSec),
                ),
                const SizedBox(height: 12),
                _responsiveTwoFields(
                  TextField(
                    controller: _phoneCtrl,
                    keyboardType: TextInputType.phone,
                    style: alnText(13),
                    decoration: _deco('Telefone / WhatsApp'),
                    onChanged: _applyPhoneAutoFill,
                  ),
                  TextField(
                    controller: _instagramCtrl,
                    style: alnText(13),
                    decoration: _deco('Instagram @'),
                    onChanged: _applyInstagramAutoFill,
                  ),
                ),
                const SizedBox(height: 10),
                _responsiveTwoFields(
                  TextField(
                    controller: _googleRatingCtrl,
                    style: alnText(13),
                    decoration: _deco('Nota Google (ex: 5 ou 4.9)'),
                    onChanged: (_) => _applyGoogleAutoFill(),
                  ),
                  TextField(
                    controller: _googleReviewsCtrl,
                    keyboardType: TextInputType.number,
                    style: alnText(13),
                    decoration: _deco('Qtd. Avaliações (ex: 80)'),
                    onChanged: (_) => _applyGoogleAutoFill(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _googleUrlCtrl,
                  style: alnText(13),
                  decoration: _deco('Link Google Maps / Avaliações (opcional)'),
                  onChanged: (_) => _applyGoogleAutoFill(),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // 4. Opções Avançadas
          _cardSection(
            'URL & Ajustes Manuais',
            Icons.tune_rounded,
            _kEssAmber,
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                InkWell(
                  onTap: () => setState(() => _showAdvanced = !_showAdvanced),
                  borderRadius: BorderRadius.circular(8),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        _showAdvanced
                            ? Icons.expand_less_rounded
                            : Icons.expand_more_rounded,
                        size: 18,
                        color: _kEssAmber,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        _showAdvanced
                            ? 'Ocultar ajustes manuais'
                            : 'Editar slug da URL, título manual e selo',
                        style: alnText(12,
                            weight: FontWeight.w700, color: _kEssAmber),
                      ),
                    ],
                  ),
                ),
                if (_showAdvanced) ...[
                  const SizedBox(height: 12),
                  _responsiveTwoFields(
                    TextFormField(
                      controller: _titleCtrl,
                      style: alnText(13),
                      decoration: _deco('Nome / Título (manual)'),
                    ),
                    TextFormField(
                      controller: _slugCtrl,
                      style: alnText(13),
                      decoration: _deco('Slug da URL (ex: minha-loja)'),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _subtitleCtrl,
                    style: alnText(13),
                    decoration: _deco('Destaque / Selo (manual)'),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
