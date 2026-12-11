import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/auth/auth_service.dart';
import '../../alinhamento/presentation/alinhamento_theme.dart';
import '../../alinhamento/presentation/aln_page_widgets.dart';
import '../data/bioflow_repository.dart';

const _kEdPurple = Color(0xFF8B5CF6);
const _kEdCyan = Color(0xFF06B6D4);
const _kEdEmerald = Color(0xFF10B981);
const _kEdAmber = Color(0xFFF59E0B);

/// Modo de exibição do editor:
/// - [full]: estúdio completo com abas e alternância Editar/Preview.
/// - [focused]: tela dedicada a uma única etapa ([BioSiteEditorScreen.initialStep]).
/// - [previewOnly]: tela dedicada apenas ao preview ao vivo do celular.
enum BioEditorMode { full, focused, previewOnly }

class BioSiteEditorScreen extends ConsumerStatefulWidget {
  final BioSite? site;
  final bool useAlnScaffold;
  final int initialStep;
  final BioEditorMode mode;
  final String? focusTitle;

  const BioSiteEditorScreen({
    super.key,
    this.site,
    this.useAlnScaffold = true,
    this.initialStep = 0,
    this.mode = BioEditorMode.full,
    this.focusTitle,
  });

  @override
  ConsumerState<BioSiteEditorScreen> createState() => _BioSiteEditorScreenState();
}

class _BioSiteEditorScreenState extends ConsumerState<BioSiteEditorScreen> {
  final _repo = BioFlowRepository();
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _companyCtrl;
  late final TextEditingController _titleCtrl;
  late final TextEditingController _slugCtrl;
  late final TextEditingController _subtitleCtrl;
  late final TextEditingController _bioCtrl;
  late final TextEditingController _avatarCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _instagramCtrl;
  late final TextEditingController _googleRatingCtrl;
  late final TextEditingController _googleReviewsCtrl;
  late final TextEditingController _googleUrlCtrl;
  late final TextEditingController _heroVideoCtrl;
  late final TextEditingController _cta1LabelCtrl;
  late final TextEditingController _cta1UrlCtrl;
  late final TextEditingController _cta2LabelCtrl;
  late final TextEditingController _cta2UrlCtrl;
  late final TextEditingController _floatingWaCtrl;
  late final TextEditingController _statusBadgeCtrl;
  late final TextEditingController _statusHeadlineCtrl;
  late final TextEditingController _statusCtaLabelCtrl;
  late final TextEditingController _statusCtaUrlCtrl;
  late final TextEditingController _statusRatingCtrl;
  late final TextEditingController _statusFollowersCtrl;
  late final TextEditingController _catalogEyebrowCtrl;
  late final TextEditingController _catalogTitleCtrl;
  late final TextEditingController _catalogDescCtrl;
  late final TextEditingController _hoursEyebrowCtrl;
  late final TextEditingController _hoursTitleCtrl;
  late final TextEditingController _testiEyebrowCtrl;
  late final TextEditingController _testiTitleCtrl;
  late final TextEditingController _finalCtaTitleCtrl;
  late final TextEditingController _finalCtaSubCtrl;
  late final TextEditingController _mapAddressCtrl;
  late final TextEditingController _mapEmbedCtrl;
  late final TextEditingController _footerCopyrightCtrl;
  late final TextEditingController _directUrlCtrl;
  late final TextEditingController _wifiSsidCtrl;
  late final TextEditingController _wifiPassCtrl;
  late final TextEditingController _orderEyebrowCtrl;
  late final TextEditingController _orderTitleCtrl;
  late final TextEditingController _orderSubCtrl;

  late String _template;
  late String _accentHex;
  late String _bgHex;
  late String _titleColor;
  late String _fontFamily;
  late String _buttonStyle;
  late bool _showVcard;
  late String _wifiSecurity;
  late List<String> _galleryUrls;
  late String _heroVideoScope;
  late bool _orderBuilderEnabled;
  late String _orderBuilderMode;
  late List<BioOrderItem> _orderBuilderItems;
  late List<String> _paymentMethods;
  late bool _statusOpen;
  late bool _directMode;
  late bool _active;
  late List<BioBlock> _blocks;
  late List<BioCatalogItem> _catalogItems;
  late List<BioHourItem> _hoursRows;
  late List<BioTestimonialItem> _testimonials;
  bool _saving = false;
  bool _didSave = false;
  bool _advancedMode = false;
  bool _uploadingGallery = false;
  String? _siteId;
  Timer? _autoSaveTimer;
  String _autoSaveStatus = '';
  bool _uploadingLogo = false;
  bool _uploadingVideo = false;
  int? _uploadingBlockIndex;
  int _mobileTab = 0; // 0 = Editor, 1 = Preview
  int _editorStep = 0; // 0..4 studio tabs

  static const _templates = <String, String>{
    'comercio': 'Comércio / Restaurante',
    'cartao': 'Cartão de Visita NFC',
    'barbearia': 'Barbearia / Clínica',
    'corretor': 'Corretor / Imóveis',
  };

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

  @override
  void initState() {
    super.initState();
    _editorStep = widget.initialStep.clamp(0, 4);
    final s = widget.site;
    final initialTitle = (s?.title ?? '').toUpperCase();
    _companyCtrl = TextEditingController(text: initialTitle);
    _titleCtrl = TextEditingController(text: initialTitle);
    _slugCtrl = TextEditingController(text: s?.slug ?? '');
    _subtitleCtrl = TextEditingController(text: s?.subtitle ?? '');
    _bioCtrl = TextEditingController(text: s?.bio ?? '');
    _avatarCtrl = TextEditingController(text: s?.avatarUrl ?? '');
    final initialPhone = (s?.floatingWhatsapp != null && s!.floatingWhatsapp!.isNotEmpty)
        ? s.floatingWhatsapp!
        : (s?.blocks
                .where((b) => b.type == 'whatsapp' && (b.value ?? '').isNotEmpty && b.value != '85999999999')
                .map((b) => b.value!)
                .firstOrNull ??
            '');
    final initialIg = (s?.ctaSecondaryLabel != null && s!.ctaSecondaryLabel!.startsWith('@'))
        ? s.ctaSecondaryLabel!
        : (s?.blocks
                .where((b) => b.type == 'instagram' && (b.value ?? '').isNotEmpty && b.value != 'seuperfil')
                .map((b) => '@${b.value!.replaceFirst('@', '')}')
                .firstOrNull ??
            '');
    _phoneCtrl = TextEditingController(text: initialPhone);
    _instagramCtrl = TextEditingController(text: initialIg);
    final ratingMatch = RegExp(r'^(\d+(?:[.,]\d+)?)\s*(?:·|-)?\s*(\d+)?')
        .firstMatch((s?.subtitle ?? '').trim());
    final initialGoogleUrl = s?.blocks
            .where((b) => b.type == 'google_review' && (b.url ?? '').isNotEmpty && b.url != 'https://g.page/r/')
            .map((b) => b.url!)
            .firstOrNull ??
        '';
    _googleRatingCtrl = TextEditingController(text: ratingMatch?.group(1) ?? '');
    _googleReviewsCtrl = TextEditingController(text: ratingMatch?.group(2) ?? '');
    _googleUrlCtrl = TextEditingController(text: initialGoogleUrl);
    _heroVideoCtrl = TextEditingController(text: s?.heroVideoUrl ?? '');
    _cta1LabelCtrl = TextEditingController(text: s?.ctaPrimaryLabel ?? '');
    _cta1UrlCtrl = TextEditingController(text: s?.ctaPrimaryUrl ?? '');
    _cta2LabelCtrl = TextEditingController(text: s?.ctaSecondaryLabel ?? '');
    _cta2UrlCtrl = TextEditingController(text: s?.ctaSecondaryUrl ?? '');
    _floatingWaCtrl = TextEditingController(text: s?.floatingWhatsapp ?? '');
    _statusBadgeCtrl = TextEditingController(text: s?.statusBadge ?? '');
    _statusHeadlineCtrl = TextEditingController(text: s?.statusHeadline ?? '');
    _statusCtaLabelCtrl = TextEditingController(text: s?.statusCtaLabel ?? '');
    _statusCtaUrlCtrl = TextEditingController(text: s?.statusCtaUrl ?? '');
    _statusRatingCtrl = TextEditingController(text: s?.statusRating ?? '');
    _statusFollowersCtrl = TextEditingController(text: s?.statusFollowers ?? '');
    _catalogEyebrowCtrl = TextEditingController(text: s?.catalogEyebrow ?? 'SERVIÇOS');
    _catalogTitleCtrl = TextEditingController(text: s?.catalogTitle ?? '');
    _catalogDescCtrl = TextEditingController(text: s?.catalogDescription ?? '');
    _hoursEyebrowCtrl = TextEditingController(text: s?.hoursEyebrow ?? 'FUNCIONAMENTO');
    _hoursTitleCtrl = TextEditingController(text: s?.hoursTitle ?? 'HORÁRIO DE ATENDIMENTO');
    _testiEyebrowCtrl = TextEditingController(text: s?.testimonialsEyebrow ?? 'QUEM VEM, VOLTA');
    _testiTitleCtrl = TextEditingController(text: s?.testimonialsTitle ?? 'O QUE DIZEM NO GOOGLE');
    _finalCtaTitleCtrl = TextEditingController(text: s?.finalCtaTitle ?? '');
    _finalCtaSubCtrl = TextEditingController(text: s?.finalCtaSubtitle ?? '');
    _mapAddressCtrl = TextEditingController(text: s?.mapAddress ?? '');
    _mapEmbedCtrl = TextEditingController(text: s?.mapEmbedUrl ?? '');
    final initialFooter = (s?.footerCopyright != null && s!.footerCopyright!.isNotEmpty)
        ? s.footerCopyright!
        : '© 2027 ${(s?.title != null && s!.title.isNotEmpty) ? s.title : 'Sua Empresa'}. Todos os direitos reservados.';
    _footerCopyrightCtrl = TextEditingController(text: initialFooter);
    _directUrlCtrl = TextEditingController(text: s?.directUrl ?? '');
    _wifiSsidCtrl = TextEditingController(text: s?.wifiSsid ?? '');
    _wifiPassCtrl = TextEditingController(text: s?.wifiPassword ?? '');
    _template = s?.template ?? 'comercio';
    final defaultOrderMode = s?.orderBuilderMode ?? (_template == 'barbearia' ? 'booking' : 'order');
    _orderBuilderMode = defaultOrderMode;
    _orderBuilderEnabled = s?.orderBuilderEnabled ?? false;
    _orderEyebrowCtrl = TextEditingController(
      text: s?.orderBuilderEyebrow ?? (defaultOrderMode == 'booking' ? 'AGENDE JÁ' : 'PEÇA JÁ'),
    );
    _orderTitleCtrl = TextEditingController(
      text: s?.orderBuilderTitle ?? (defaultOrderMode == 'booking' ? 'AGENDE SEU CORTE' : 'MONTE SEU PEDIDO'),
    );
    _orderSubCtrl = TextEditingController(
      text: s?.orderBuilderSubtitle ??
          (defaultOrderMode == 'booking'
              ? 'Escolha os serviços e mande seu horário preferido direto no WhatsApp.'
              : 'Escolha as quantidades e mande pronto no WhatsApp. Preços ilustrativos — o valor final é sempre confirmado por lá.'),
    );
    _orderBuilderItems = List<BioOrderItem>.from(s?.orderBuilderItems ?? const []);
    _paymentMethods = List<String>.from(s?.paymentMethods ?? const []);
    _accentHex = s?.accentHex ?? '#8B5CF6';
    final rawBg = (s?.bgHex ?? '#09090B').toUpperCase();
    _bgHex = rawBg == '#0B0D13' ? '#09090B' : rawBg;
    _titleColor = s?.titleColor ?? '#FFFFFF';
    _fontFamily = s?.fontFamily ?? 'sans';
    _buttonStyle = s?.buttonStyle ?? 'pill';
    _showVcard = s?.showVcard ?? (_template == 'cartao' || _template == 'corretor');
    _wifiSecurity = s?.wifiSecurity ?? 'WPA';
    _galleryUrls = List<String>.from(s?.galleryUrls ?? const []);
    _heroVideoScope = s?.heroVideoScope ?? 'hero';
    _statusOpen = s?.statusOpen ?? false;
    _directMode = s?.directMode ?? false;
    _active = s?.active ?? true;
    _blocks = List<BioBlock>.from(s?.blocks ?? defaultBlocksForTemplate(_template));
    _catalogItems = List<BioCatalogItem>.from(s?.catalogItems ?? const []);
    _hoursRows = List<BioHourItem>.from(s?.hoursRows ?? const []);
    _testimonials = List<BioTestimonialItem>.from(s?.testimonials ?? const []);

    _siteId = s?.id;
    for (final c in [
      _titleCtrl,
      _slugCtrl,
      _subtitleCtrl,
      _bioCtrl,
      _avatarCtrl,
      _heroVideoCtrl,
      _cta1LabelCtrl,
      _cta1UrlCtrl,
      _cta2LabelCtrl,
      _cta2UrlCtrl,
      _floatingWaCtrl,
      _statusBadgeCtrl,
      _statusHeadlineCtrl,
      _statusCtaLabelCtrl,
      _statusCtaUrlCtrl,
      _statusRatingCtrl,
      _statusFollowersCtrl,
      _catalogEyebrowCtrl,
      _catalogTitleCtrl,
      _catalogDescCtrl,
      _hoursEyebrowCtrl,
      _hoursTitleCtrl,
      _testiEyebrowCtrl,
      _testiTitleCtrl,
      _finalCtaTitleCtrl,
      _finalCtaSubCtrl,
      _mapAddressCtrl,
      _mapEmbedCtrl,
      _footerCopyrightCtrl,
      _directUrlCtrl,
      _wifiSsidCtrl,
      _wifiPassCtrl,
      _orderEyebrowCtrl,
      _orderTitleCtrl,
      _orderSubCtrl,
    ]) {
      c.addListener(() {
        if (!mounted) return;
        setState(() {});
        _scheduleAutoSave();
      });
    }
  }

  void _scheduleAutoSave() {
    if (_titleCtrl.text.trim().isEmpty) return;
    _autoSaveTimer?.cancel();
    if (_autoSaveStatus != 'Alterações pendentes...') {
      setState(() => _autoSaveStatus = 'Alterações pendentes...');
    }
    _autoSaveTimer = Timer(const Duration(milliseconds: 900), () {
      if (mounted && !_saving) {
        _save(auto: true);
      }
    });
  }

  @override
  void dispose() {
    _autoSaveTimer?.cancel();
    _companyCtrl.dispose();
    _titleCtrl.dispose();
    _slugCtrl.dispose();
    _subtitleCtrl.dispose();
    _bioCtrl.dispose();
    _avatarCtrl.dispose();
    _phoneCtrl.dispose();
    _instagramCtrl.dispose();
    _googleRatingCtrl.dispose();
    _googleReviewsCtrl.dispose();
    _googleUrlCtrl.dispose();
    _heroVideoCtrl.dispose();
    _cta1LabelCtrl.dispose();
    _cta1UrlCtrl.dispose();
    _cta2LabelCtrl.dispose();
    _cta2UrlCtrl.dispose();
    _floatingWaCtrl.dispose();
    _statusBadgeCtrl.dispose();
    _statusHeadlineCtrl.dispose();
    _statusCtaLabelCtrl.dispose();
    _statusCtaUrlCtrl.dispose();
    _statusRatingCtrl.dispose();
    _statusFollowersCtrl.dispose();
    _catalogEyebrowCtrl.dispose();
    _catalogTitleCtrl.dispose();
    _catalogDescCtrl.dispose();
    _hoursEyebrowCtrl.dispose();
    _hoursTitleCtrl.dispose();
    _testiEyebrowCtrl.dispose();
    _testiTitleCtrl.dispose();
    _finalCtaTitleCtrl.dispose();
    _finalCtaSubCtrl.dispose();
    _mapAddressCtrl.dispose();
    _mapEmbedCtrl.dispose();
    _footerCopyrightCtrl.dispose();
    _directUrlCtrl.dispose();
    _wifiSsidCtrl.dispose();
    _wifiPassCtrl.dispose();
    _orderEyebrowCtrl.dispose();
    _orderTitleCtrl.dispose();
    _orderSubCtrl.dispose();
    super.dispose();
  }

  String _slugifyCompany(String input) {
    const accents = 'áàâãäéèêëíìîïóòôõöúùûüçñ';
    const plain = 'aaaaaeeeeiiiiooooouuuucn';
    var out = input.trim().toLowerCase();
    for (var i = 0; i < accents.length; i++) {
      out = out.replaceAll(accents[i], plain[i]);
    }
    out = out.replaceAll(RegExp(r'[^a-z0-9]+'), '-');
    out = out.replaceAll(RegExp(r'^-+|-+$'), '');
    return out;
  }

  void _onCompanyChanged(String value) {
    final clean = value.trim().toUpperCase();
    _titleCtrl.text = clean;
    _slugCtrl.text = _slugifyCompany(clean);
    final footer = _footerCopyrightCtrl.text.trim();
    if (footer.isEmpty ||
        (footer.startsWith('© 2027 ') && footer.endsWith('. Todos os direitos reservados.'))) {
      _footerCopyrightCtrl.text =
          '© 2027 ${clean.isNotEmpty ? clean : 'Sua Empresa'}. Todos os direitos reservados.';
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
        builder: (ctx, setS) {
          final preview = _parseHex(ctrl.text, Colors.white);
          return AlertDialog(
            backgroundColor: kAlnSurfaceAlt,
            title: Text(title, style: alnText(15, weight: FontWeight.w800)),
            content: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: preview,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white30, width: 1.5),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: ctrl,
                    style: alnText(13),
                    decoration: _deco('Código HEX (ex: #FFD700)'),
                    onChanged: (_) => setS(() {}),
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: Text('Cancelar', style: alnText(13, color: kAlnTextSec)),
              ),
              ElevatedButton(
                onPressed: () {
                  var v = ctrl.text.trim().toUpperCase();
                  if (!v.startsWith('#')) v = '#$v';
                  if (RegExp(r'^#[0-9A-F]{6}$').hasMatch(v)) {
                    onSelected(v);
                    Navigator.of(ctx).pop();
                  }
                },
                style: ElevatedButton.styleFrom(backgroundColor: _kEdPurple),
                child: Text('Aplicar', style: alnText(13, weight: FontWeight.w700)),
              ),
            ],
          );
        },
      ),
    );
    ctrl.dispose();
  }

  void _applyNichePreset(String template) {
    setState(() {
      _template = template;
      switch (template) {
        case 'barbearia':
          _accentHex = '#F59E0B';
          _titleColor = 'gradient';
          _fontFamily = 'display';
          _buttonStyle = 'pill';
          _showVcard = false;
          if (_bioCtrl.text.trim().isEmpty) {
            _bioCtrl.text = 'Estilo, precisão e atenção nos detalhes. Agende seu horário.';
          }
          if (_catalogTitleCtrl.text.trim().isEmpty) _catalogTitleCtrl.text = 'NOSSOS SERVIÇOS';
          if (_catalogItems.isEmpty) {
            _catalogItems = const [
              BioCatalogItem(title: 'Corte Masculino', description: 'Visagismo e acabamento na navalha', price: 'R\$ 45'),
              BioCatalogItem(title: 'Barba Completa', description: 'Toalha quente e hidratação', price: 'R\$ 35'),
              BioCatalogItem(title: 'Combo Corte + Barba', description: 'Pacote completo de cuidados', price: 'R\$ 70'),
            ];
          }
          if (_finalCtaTitleCtrl.text.trim().isEmpty) _finalCtaTitleCtrl.text = 'Garanta seu horário';
          break;
        case 'cartao':
          _accentHex = '#8B5CF6';
          _titleColor = '#FFFFFF';
          _fontFamily = 'sans';
          _buttonStyle = 'glass';
          _showVcard = true;
          if (_bioCtrl.text.trim().isEmpty) {
            _bioCtrl.text = 'Conecte-se comigo com 1 toque. Salve meu contato direto na agenda.';
          }
          if (_catalogTitleCtrl.text.trim().isEmpty) _catalogTitleCtrl.text = 'ESPECIALIDADES';
          if (_finalCtaTitleCtrl.text.trim().isEmpty) _finalCtaTitleCtrl.text = 'Vamos conversar?';
          break;
        case 'corretor':
          _accentHex = '#06B6D4';
          _titleColor = 'gradient';
          _fontFamily = 'serif';
          _buttonStyle = 'rounded';
          _showVcard = true;
          if (_bioCtrl.text.trim().isEmpty) {
            _bioCtrl.text = 'Consultoria imobiliária personalizada. Imóveis selecionados para morar ou investir.';
          }
          if (_catalogTitleCtrl.text.trim().isEmpty) _catalogTitleCtrl.text = 'IMÓVEIS EM DESTAQUE';
          if (_finalCtaTitleCtrl.text.trim().isEmpty) _finalCtaTitleCtrl.text = 'Agende uma visita';
          break;
        default:
          _accentHex = '#F59E0B';
          _titleColor = 'gradient';
          _fontFamily = 'sans';
          _buttonStyle = 'pill';
          _showVcard = false;
          if (_bioCtrl.text.trim().isEmpty) {
            _bioCtrl.text = 'Qualidade, atendimento rápido e produtos selecionados para você.';
          }
          if (_catalogTitleCtrl.text.trim().isEmpty) _catalogTitleCtrl.text = 'NOSSOS DESTAQUES';
          if (_finalCtaTitleCtrl.text.trim().isEmpty) _finalCtaTitleCtrl.text = 'Faça seu pedido agora';
      }
      if (widget.site == null) {
        _blocks = defaultBlocksForTemplate(template);
      }
    });
    _scheduleAutoSave();
  }

  Future<void> _pickAndUploadGalleryImage() async {
    final file = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 88);
    if (file == null) return;
    setState(() => _uploadingGallery = true);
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
      setState(() {
        _galleryUrls = [..._galleryUrls, url];
      });
      _scheduleAutoSave();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erro ao enviar foto: $e'), backgroundColor: Colors.redAccent),
      );
    } finally {
      if (mounted) setState(() => _uploadingGallery = false);
    }
  }

  Color _parseHex(String hex, Color fallback) {
    try {
      final clean = hex.trim().replaceFirst('#', '');
      if (clean.length == 6) return Color(int.parse('0xFF$clean'));
    } catch (_) {}
    return fallback;
  }

  Future<void> _openBlockDialog({BioBlock? existing, int? index}) async {
    final titleCtrl = TextEditingController(text: existing?.title ?? '');
    final subCtrl = TextEditingController(text: existing?.subtitle ?? '');
    final valCtrl = TextEditingController(text: existing?.value ?? '');
    final urlCtrl = TextEditingController(text: existing?.url ?? '');
    final imgCtrl = TextEditingController(text: existing?.imageUrl ?? '');
    String type = existing?.type ?? 'link';

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          backgroundColor: kAlnSurfaceAlt,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: Text(
            existing == null ? 'Adicionar Bloco' : 'Editar Bloco',
            style: alnText(15, weight: FontWeight.w800),
          ),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<String>(
                    initialValue: type,
                    dropdownColor: kAlnSurface,
                    isExpanded: true,
                    style: alnText(13),
                    decoration: _deco('Tipo do bloco'),
                    items: const [
                      DropdownMenuItem(value: 'whatsapp', child: Text('💬 WhatsApp')),
                      DropdownMenuItem(value: 'pix', child: Text('💠 Pix Copia e Cola')),
                      DropdownMenuItem(value: 'google_review', child: Text('⭐ Avaliação Google')),
                      DropdownMenuItem(value: 'vcard', child: Text('👤 Salvar Contato (vCard)')),
                      DropdownMenuItem(value: 'wifi', child: Text('📶 Senha do Wi-Fi')),
                      DropdownMenuItem(value: 'instagram', child: Text('📸 Instagram')),
                      DropdownMenuItem(value: 'maps', child: Text('📍 Localização Maps')),
                      DropdownMenuItem(value: 'video', child: Text('🎬 Vídeo')),
                      DropdownMenuItem(value: 'email', child: Text('✉️ E-mail')),
                      DropdownMenuItem(value: 'link', child: Text('🔗 Link Personalizado')),
                    ],
                    onChanged: (v) => setS(() => type = v ?? 'link'),
                  ),
                  const SizedBox(height: 10),
                  TextField(controller: titleCtrl, style: alnText(13), decoration: _deco('Título do botão *')),
                  const SizedBox(height: 8),
                  TextField(controller: subCtrl, style: alnText(13), decoration: _deco('Subtítulo (opcional)')),
                  const SizedBox(height: 8),
                  TextField(
                    controller: valCtrl,
                    style: alnText(13),
                    decoration: _deco('Valor (telefone, chave Pix, senha Wi-Fi, @)'),
                  ),
                  const SizedBox(height: 8),
                  TextField(controller: urlCtrl, style: alnText(13), decoration: _deco('URL (quando aplicável)')),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: imgCtrl,
                          style: alnText(13),
                          decoration: _deco('URL da imagem do card (opcional)'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton.icon(
                        onPressed: () async {
                          final picker = ImagePicker();
                          final file = await picker.pickImage(
                            source: ImageSource.gallery,
                            imageQuality: 90,
                          );
                          if (file == null) return;
                          final bytes = await file.readAsBytes();
                          final prefs = await SharedPreferences.getInstance();
                          final token = prefs.getString('auth_jwt_token') ?? '';
                          final url = await ref.read(authServiceProvider).uploadFile(
                                token: token,
                                fileBytes: bytes,
                                filename: file.name,
                              );
                          setS(() => imgCtrl.text = url);
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _kEdCyan,
                          foregroundColor: Colors.black,
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        icon: const Icon(Icons.cloud_upload_rounded, size: 16),
                        label: Text('Enviar', style: alnText(12, weight: FontWeight.w800, color: Colors.black)),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text('Cancelar', style: alnText(13, color: kAlnTextSec)),
            ),
            ElevatedButton(
              onPressed: () {
                if (titleCtrl.text.trim().isEmpty) return;
                final updated = BioBlock(
                  id: existing?.id ?? 'b_${DateTime.now().millisecondsSinceEpoch}',
                  type: type,
                  title: titleCtrl.text.trim(),
                  subtitle: subCtrl.text.trim().isEmpty ? null : subCtrl.text.trim(),
                  value: valCtrl.text.trim().isEmpty ? null : valCtrl.text.trim(),
                  url: urlCtrl.text.trim().isEmpty ? null : urlCtrl.text.trim(),
                  imageUrl: imgCtrl.text.trim().isEmpty ? null : imgCtrl.text.trim(),
                  enabled: existing?.enabled ?? true,
                );
                setState(() {
                  if (index != null) {
                    _blocks[index] = updated;
                  } else {
                    _blocks.add(updated);
                  }
                });
                _scheduleAutoSave();
                Navigator.of(ctx).pop();
              },
              style: ElevatedButton.styleFrom(backgroundColor: _kEdPurple),
              child: Text(existing == null ? 'Adicionar' : 'Aplicar',
                  style: alnText(13, weight: FontWeight.w700)),
            ),
          ],
        ),
      ),
    );
    titleCtrl.dispose();
    subCtrl.dispose();
    valCtrl.dispose();
    urlCtrl.dispose();
    imgCtrl.dispose();
  }

  void _applyPhoneAutoFill(String raw) {
    final digits = raw.replaceAll(RegExp(r'\D'), '');
    if (digits.isEmpty) return;
    final waPhone = digits.startsWith('55') ? digits : '55$digits';
    final waUrl = 'https://wa.me/$waPhone';
    setState(() {
      _floatingWaCtrl.text = digits;
      if (_cta1LabelCtrl.text.trim().isEmpty ||
          _cta1LabelCtrl.text.trim() == 'Agendar pelo WhatsApp') {
        _cta1LabelCtrl.text = 'WhatsApp';
      }
      _cta1UrlCtrl.text = waUrl;
      if (_statusCtaUrlCtrl.text.trim().isEmpty || _statusCtaUrlCtrl.text.contains('wa.me/')) {
        _statusCtaUrlCtrl.text = waUrl;
      }
      _blocks = _blocks
          .map((b) => b.type == 'whatsapp' ? b.copyWith(value: digits, url: waUrl) : b)
          .toList();
    });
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
    if (clean.isEmpty) return;
    final handle = '@$clean';
    final igUrl = 'https://instagram.com/$clean';
    setState(() {
      _cta2LabelCtrl.text = handle;
      _cta2UrlCtrl.text = igUrl;
      _blocks = _blocks
          .map((b) => b.type == 'instagram' ? b.copyWith(title: handle, value: clean, url: igUrl) : b)
          .toList();
    });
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
  }

  void _moveBlock(int index, int delta) {
    final target = index + delta;
    if (target < 0 || target >= _blocks.length) return;
    setState(() {
      final item = _blocks.removeAt(index);
      _blocks.insert(target, item);
    });
    _scheduleAutoSave();
  }

  Future<void> _save({bool auto = false}) async {
    _autoSaveTimer?.cancel();
    if (_titleCtrl.text.trim().isEmpty) {
      if (auto) return;
      setState(() => _editorStep = 0);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Informe o Nome / Título do BioSite na aba Essencial.'),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }
    setState(() {
      _saving = true;
      _autoSaveStatus = 'Salvando...';
    });
    try {
      final saved = await _repo.saveSite(
        id: _siteId,
        title: _titleCtrl.text.trim().toUpperCase(),
        slug: _slugCtrl.text.trim(),
        subtitle: _subtitleCtrl.text.trim().isEmpty ? null : _subtitleCtrl.text.trim(),
        bio: _bioCtrl.text.trim().isEmpty ? null : _bioCtrl.text.trim(),
        avatarUrl: _avatarCtrl.text.trim().isEmpty ? null : _avatarCtrl.text.trim(),
        template: _template,
        accentHex: _accentHex,
        bgHex: _bgHex,
        titleColor: _titleColor,
        fontFamily: _fontFamily,
        buttonStyle: _buttonStyle,
        showVcard: _showVcard,
        wifiSsid: _wifiSsidCtrl.text.trim().isEmpty ? null : _wifiSsidCtrl.text.trim(),
        wifiPassword: _wifiPassCtrl.text.trim().isEmpty ? null : _wifiPassCtrl.text.trim(),
        wifiSecurity: _wifiSecurity,
        galleryUrls: _galleryUrls,
        heroVideoUrl: _heroVideoCtrl.text.trim().isEmpty ? null : _heroVideoCtrl.text.trim(),
        heroVideoScope: _heroVideoScope,
        ctaPrimaryLabel: _cta1LabelCtrl.text.trim().isEmpty ? null : _cta1LabelCtrl.text.trim(),
        ctaPrimaryUrl: _cta1UrlCtrl.text.trim().isEmpty ? null : _cta1UrlCtrl.text.trim(),
        ctaSecondaryLabel: _cta2LabelCtrl.text.trim().isEmpty ? null : _cta2LabelCtrl.text.trim(),
        ctaSecondaryUrl: _cta2UrlCtrl.text.trim().isEmpty ? null : _cta2UrlCtrl.text.trim(),
        floatingWhatsapp: _floatingWaCtrl.text.trim().isEmpty ? null : _floatingWaCtrl.text.trim(),
        statusOpen: _statusOpen,
        statusBadge: _statusBadgeCtrl.text.trim().isEmpty ? null : _statusBadgeCtrl.text.trim(),
        statusHeadline: _statusHeadlineCtrl.text.trim().isEmpty ? null : _statusHeadlineCtrl.text.trim(),
        statusCtaLabel: _statusCtaLabelCtrl.text.trim().isEmpty ? null : _statusCtaLabelCtrl.text.trim(),
        statusCtaUrl: _statusCtaUrlCtrl.text.trim().isEmpty ? null : _statusCtaUrlCtrl.text.trim(),
        statusRating: _statusRatingCtrl.text.trim().isEmpty ? null : _statusRatingCtrl.text.trim(),
        statusFollowers: _statusFollowersCtrl.text.trim().isEmpty ? null : _statusFollowersCtrl.text.trim(),
        catalogEyebrow: _catalogEyebrowCtrl.text.trim().isEmpty ? null : _catalogEyebrowCtrl.text.trim(),
        catalogTitle: _catalogTitleCtrl.text.trim().isEmpty ? null : _catalogTitleCtrl.text.trim(),
        catalogDescription: _catalogDescCtrl.text.trim().isEmpty ? null : _catalogDescCtrl.text.trim(),
        catalogItems: _catalogItems,
        hoursEyebrow: _hoursEyebrowCtrl.text.trim().isEmpty ? null : _hoursEyebrowCtrl.text.trim(),
        hoursTitle: _hoursTitleCtrl.text.trim().isEmpty ? null : _hoursTitleCtrl.text.trim(),
        hoursRows: _hoursRows,
        testimonialsEyebrow: _testiEyebrowCtrl.text.trim().isEmpty ? null : _testiEyebrowCtrl.text.trim(),
        testimonialsTitle: _testiTitleCtrl.text.trim().isEmpty ? null : _testiTitleCtrl.text.trim(),
        testimonials: _testimonials,
        finalCtaTitle: _finalCtaTitleCtrl.text.trim().isEmpty ? null : _finalCtaTitleCtrl.text.trim(),
        finalCtaSubtitle: _finalCtaSubCtrl.text.trim().isEmpty ? null : _finalCtaSubCtrl.text.trim(),
        mapAddress: _mapAddressCtrl.text.trim().isEmpty ? null : _mapAddressCtrl.text.trim(),
        mapEmbedUrl: _mapEmbedCtrl.text.trim().isEmpty ? null : _mapEmbedCtrl.text.trim(),
        footerCopyright: _footerCopyrightCtrl.text.trim().isEmpty ? null : _footerCopyrightCtrl.text.trim(),
        orderBuilderEnabled: _orderBuilderEnabled,
        orderBuilderMode: _orderBuilderMode,
        orderBuilderEyebrow: _orderEyebrowCtrl.text.trim().isEmpty ? null : _orderEyebrowCtrl.text.trim(),
        orderBuilderTitle: _orderTitleCtrl.text.trim().isEmpty ? null : _orderTitleCtrl.text.trim(),
        orderBuilderSubtitle: _orderSubCtrl.text.trim().isEmpty ? null : _orderSubCtrl.text.trim(),
        orderBuilderItems: _orderBuilderItems,
        paymentMethods: _paymentMethods,
        storyEnabled: widget.site?.storyEnabled ?? false,
        storyEyebrow: widget.site?.storyEyebrow,
        storyTitle: widget.site?.storyTitle,
        storyBody: widget.site?.storyBody,
        storyImageUrl: widget.site?.storyImageUrl,
        storyFoundingYear: widget.site?.storyFoundingYear,
        storyFounderName: widget.site?.storyFounderName,
        storyQuote: widget.site?.storyQuote,
        storyMilestones: widget.site?.storyMilestones ?? const [],
        isShowcaseModel: widget.site?.isShowcaseModel ?? false,
        blocks: _blocks,
        directMode: _directMode,
        directUrl: _directUrlCtrl.text.trim().isEmpty ? null : _directUrlCtrl.text.trim(),
        active: _active,
      );
      if (!mounted) return;
      _siteId = saved.id;
      _didSave = true;
      setState(() {
        _saving = false;
        _autoSaveStatus = 'Salvo automaticamente';
      });
      if (!auto) {
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _autoSaveStatus = 'Erro ao salvar';
      });
      if (!auto) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString().replaceFirst('Exception: ', ''), style: alnText(13)),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final slugPreview = _slugCtrl.text.trim().isEmpty
        ? 'seu-slug'
        : _slugCtrl.text.trim().toLowerCase().replaceAll(RegExp(r'[^a-z0-9-]+'), '-');

    final body = Column(
      children: [
        _buildTopBar(slugPreview),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth >= 940;
              if (widget.mode == BioEditorMode.previewOnly) {
                return Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 480),
                    child: _buildPreviewPane(slugPreview),
                  ),
                );
              }
              if (widget.mode == BioEditorMode.focused && !wide) {
                return _buildEditorForm();
              }
              if (wide) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(flex: 3, child: _buildEditorForm()),
                    Container(width: 1, color: kAlnBorder),
                    SizedBox(width: 400, child: _buildPreviewPane(slugPreview)),
                  ],
                );
              }
              return Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                    child: SegmentedButton<int>(
                      selected: {_mobileTab},
                      onSelectionChanged: (s) => setState(() => _mobileTab = s.first),
                      segments: const [
                        ButtonSegment(value: 0, icon: Icon(Icons.edit_outlined), label: Text('Editar')),
                        ButtonSegment(value: 1, icon: Icon(Icons.phone_iphone_rounded), label: Text('Preview')),
                      ],
                    ),
                  ),
                  Expanded(
                    child: _mobileTab == 0 ? _buildEditorForm() : _buildPreviewPane(slugPreview),
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );

    if (widget.useAlnScaffold) {
      return AlnScaffold(
        navIndex: AlnBottomNav.plataformas,
        mostrarAssistente: false,
        body: body,
      );
    }

    return Scaffold(
      backgroundColor: kAlnBackground,
      body: SafeArea(child: body),
    );
  }

  Widget _buildTopBar(String slugPreview) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 20, 12),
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
                onPressed: () => Navigator.of(context).pop(_didSave),
                icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
              ),
              const SizedBox(width: 4),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.focusTitle ??
                          (widget.site == null ? 'Novo BioSite' : 'Editar BioSite · ${widget.site!.title}'),
                      style: alnText(17, weight: FontWeight.w800),
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      '$kBioFlowPublicBase/bio/$slugPreview',
                      style: alnText(11.5, color: _kEdCyan),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
          Wrap(
            spacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (_autoSaveStatus.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: (_autoSaveStatus == 'Salvo automaticamente'
                            ? _kEdEmerald
                            : _autoSaveStatus == 'Erro ao salvar'
                                ? Colors.redAccent
                                : _kEdCyan)
                        .withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: (_autoSaveStatus == 'Salvo automaticamente'
                              ? _kEdEmerald
                              : _autoSaveStatus == 'Erro ao salvar'
                                  ? Colors.redAccent
                                  : _kEdCyan)
                          .withValues(alpha: 0.4),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        _autoSaveStatus == 'Salvo automaticamente'
                            ? Icons.cloud_done_rounded
                            : _autoSaveStatus == 'Erro ao salvar'
                                ? Icons.error_outline_rounded
                                : Icons.sync_rounded,
                        size: 14,
                        color: _autoSaveStatus == 'Salvo automaticamente'
                            ? _kEdEmerald
                            : _autoSaveStatus == 'Erro ao salvar'
                                ? Colors.redAccent
                                : _kEdCyan,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        _autoSaveStatus,
                        style: alnText(
                          11,
                          weight: FontWeight.w700,
                          color: _autoSaveStatus == 'Salvo automaticamente'
                              ? _kEdEmerald
                              : _autoSaveStatus == 'Erro ao salvar'
                                  ? Colors.redAccent
                                  : _kEdCyan,
                        ),
                      ),
                    ],
                  ),
                ),
              if (_siteId != null)
                OutlinedButton.icon(
                  onPressed: () async {
                    final uri = Uri.tryParse('$kBioFlowPublicBase/bio/$slugPreview');
                    if (uri != null) {
                      await launchUrl(uri, mode: LaunchMode.externalApplication);
                    }
                  },
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _kEdCyan,
                    side: BorderSide(color: _kEdCyan.withValues(alpha: 0.45)),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  icon: const Icon(Icons.open_in_new_rounded, size: 16),
                  label: Text('Abrir Site', style: alnText(12.5, weight: FontWeight.w700, color: _kEdCyan)),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStudioTabsHeader() {
    final checks = [
      _titleCtrl.text.trim().isNotEmpty,
      _avatarCtrl.text.trim().isNotEmpty,
      _phoneCtrl.text.trim().isNotEmpty || _floatingWaCtrl.text.trim().isNotEmpty,
      _instagramCtrl.text.trim().isNotEmpty,
      _catalogItems.isNotEmpty,
      _hoursRows.isNotEmpty,
      _mapAddressCtrl.text.trim().isNotEmpty,
    ];
    final doneCount = checks.where((c) => c).length;
    final pct = doneCount / checks.length;

    const tabs = <({String label, IconData icon})>[
      (label: '1. Essencial', icon: Icons.badge_outlined),
      (label: '2. Visual & Hero', icon: Icons.palette_outlined),
      (label: '3. Links & Status', icon: Icons.link_rounded),
      (label: '4. Serviços & Horários', icon: Icons.storefront_outlined),
      (label: '5. Provas & Mapa', icon: Icons.location_on_outlined),
    ];

    return Container(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 12),
      decoration: const BoxDecoration(
        color: kAlnBackground,
        border: Border(bottom: BorderSide(color: kAlnBorder)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          'Prontidão do BioSite · ${(pct * 100).round()}%',
                          style: alnText(11.5, weight: FontWeight.w700, color: kAlnTextSec),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '($doneCount/${checks.length} itens)',
                          style: alnText(11, color: _kEdCyan),
                        ),
                        const Spacer(),
                        InkWell(
                          onTap: () => setState(() => _advancedMode = !_advancedMode),
                          borderRadius: BorderRadius.circular(999),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: _advancedMode
                                  ? _kEdPurple.withValues(alpha: 0.22)
                                  : kAlnSurfaceAlt,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: _advancedMode ? _kEdPurple : kAlnBorder,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.tune_rounded,
                                  size: 13,
                                  color: _advancedMode ? _kEdPurple : kAlnTextSec,
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  _advancedMode ? 'Avançado: ON' : 'Avançado',
                                  style: alnText(
                                    11,
                                    weight: FontWeight.w700,
                                    color: _advancedMode ? Colors.white : kAlnTextSec,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(99),
                      child: LinearProgressIndicator(
                        value: pct,
                        minHeight: 5,
                        backgroundColor: kAlnSurfaceAlt,
                        color: pct >= 0.85 ? _kEdEmerald : _kEdPurple,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (var i = 0; i < tabs.length; i++) ...[
                  ChoiceChip(
                    selected: _editorStep == i,
                    onSelected: (_) => setState(() => _editorStep = i),
                    avatar: Icon(
                      tabs[i].icon,
                      size: 15,
                      color: _editorStep == i ? _kEdPurple : kAlnTextSec,
                    ),
                    label: Text(
                      tabs[i].label,
                      style: alnText(
                        12,
                        weight: _editorStep == i ? FontWeight.w800 : FontWeight.w600,
                        color: _editorStep == i ? Colors.white : kAlnTextSec,
                      ),
                    ),
                    backgroundColor: kAlnSurface,
                    selectedColor: _kEdPurple.withValues(alpha: 0.22),
                    side: BorderSide(
                      color: _editorStep == i ? _kEdPurple : kAlnBorder,
                    ),
                  ),
                  if (i < tabs.length - 1) const SizedBox(width: 8),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEditorForm() {
    return Form(
      key: _formKey,
      child: Column(
        children: [
          if (widget.mode == BioEditorMode.full) _buildStudioTabsHeader(),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                if (_editorStep == 0) ...[
                  _sectionBox(
                    'Identidade & Contatos Rápidos',
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: _templates.containsKey(_template) ? _template : 'comercio',
                        dropdownColor: kAlnSurfaceAlt,
                        isExpanded: true,
                        style: alnText(13),
                        decoration: _deco('Template / Nicho'),
                        items: _templates.entries
                            .map((e) => DropdownMenuItem(value: e.key, child: Text(e.value)))
                            .toList(),
                        onChanged: (v) {
                          if (v == null) return;
                          if (widget.site == null) {
                            _applyNichePreset(v);
                          } else {
                            setState(() => _template = v);
                            _scheduleAutoSave();
                          }
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    OutlinedButton.icon(
                      onPressed: () => _applyNichePreset(_template),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                        side: BorderSide(color: _kEdAmber.withValues(alpha: 0.5)),
                      ),
                      icon: const Icon(Icons.auto_fix_high_rounded, size: 15, color: _kEdAmber),
                      label: Text('Preset', style: alnText(12, weight: FontWeight.w700, color: _kEdAmber)),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _companyCtrl,
                  style: alnText(13),
                  textCapitalization: TextCapitalization.characters,
                  inputFormatters: [
                    TextInputFormatter.withFunction(
                      (oldValue, newValue) => newValue.copyWith(text: newValue.text.toUpperCase()),
                    ),
                  ],
                  decoration: _deco('Nome da Empresa *'),
                  validator: (v) => (v == null || v.trim().isEmpty) ? 'Informe o nome da empresa' : null,
                  onChanged: _onCompanyChanged,
                ),
                if (_advancedMode) ...[
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _titleCtrl,
                          style: alnText(13),
                          decoration: _deco('Nome / Título (manual)'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextFormField(
                          controller: _slugCtrl,
                          style: alnText(13),
                          decoration: _deco('Slug da URL (ex: minha-loja)'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _subtitleCtrl,
                    style: alnText(13),
                    decoration: _deco('Destaque / Selo (manual)'),
                  ),
                ],
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _phoneCtrl,
                        keyboardType: TextInputType.phone,
                        style: alnText(13),
                        decoration: _deco('Telefone / WhatsApp (preenche automático)'),
                        onChanged: _applyPhoneAutoFill,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextField(
                        controller: _instagramCtrl,
                        style: alnText(13),
                        decoration: _deco('Instagram @ (preenche automático)'),
                        onChanged: _applyInstagramAutoFill,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _googleRatingCtrl,
                        style: alnText(13),
                        decoration: _deco('Nota Google (ex: 5 ou 4.9)'),
                        onChanged: (_) => _applyGoogleAutoFill(),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _googleReviewsCtrl,
                        keyboardType: TextInputType.number,
                        style: alnText(13),
                        decoration: _deco('Qtd. Avaliações (ex: 9)'),
                        onChanged: (_) => _applyGoogleAutoFill(),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: TextField(
                        controller: _googleUrlCtrl,
                        style: alnText(13),
                        decoration: _deco('Link Google Maps / Avaliações (opcional)'),
                        onChanged: (_) => _applyGoogleAutoFill(),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                _buildLogoPickerRow(),
                const SizedBox(height: 12),
                TextField(
                  controller: _bioCtrl,
                  maxLines: 3,
                  style: alnText(13),
                  decoration: _deco('Bio curta (opcional)'),
                ),
                const SizedBox(height: 12),
                _buildVideoPickerRow(),
              ],
            ),
          ),
                ],
                if (_editorStep == 1) ...[
                  if (_advancedMode) ...[
                    _sectionBox(
                      'Botões de Ação da Hero & WhatsApp Flutuante (Avançado)',
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _cta1LabelCtrl,
                                  style: alnText(13),
                                  decoration: _deco('Botão 1 (ex: WhatsApp)'),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: TextField(
                                  controller: _cta1UrlCtrl,
                                  style: alnText(13),
                                  decoration: _deco('Link do Botão 1 (https://...)'),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _cta2LabelCtrl,
                                  style: alnText(13),
                                  decoration: _deco('Botão 2 (ex: @perfil)'),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: TextField(
                                  controller: _cta2UrlCtrl,
                                  style: alnText(13),
                                  decoration: _deco('Link do Botão 2 (https://...)'),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            controller: _floatingWaCtrl,
                            style: alnText(13),
                            decoration: _deco('WhatsApp Flutuante (ex: 85999999999)'),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                  _sectionBox(
            'Aparência & Redirecionamento',
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Cor de destaque', style: alnText(12, color: kAlnTextSec, weight: FontWeight.w700)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  children: [
                    ..._accents.map((hex) {
                      final color = _parseHex(hex, _kEdPurple);
                      final selected = _accentHex.toUpperCase() == hex.toUpperCase();
                      return GestureDetector(
                        onTap: () {
                          setState(() => _accentHex = hex);
                          _scheduleAutoSave();
                        },
                        child: Container(
                          width: 30,
                          height: 30,
                          decoration: BoxDecoration(
                            color: color,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: selected ? Colors.white : Colors.white24,
                              width: selected ? 2.5 : 1,
                            ),
                          ),
                        ),
                      );
                    }),
                    GestureDetector(
                      onTap: () => _pickCustomHex(
                        title: 'Cor de destaque personalizada',
                        currentHex: _accentHex,
                        onSelected: (v) {
                          setState(() => _accentHex = v);
                          _scheduleAutoSave();
                        },
                      ),
                      child: Tooltip(
                        message: 'Cor HEX personalizada',
                        child: Container(
                          width: 30,
                          height: 30,
                          decoration: BoxDecoration(
                            color: kAlnSurfaceAlt,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: !_accents.any((h) => h.toUpperCase() == _accentHex.toUpperCase())
                                  ? Colors.white
                                  : Colors.white24,
                              width: 1.5,
                            ),
                          ),
                          child: const Icon(Icons.colorize_rounded, size: 15, color: Colors.white70),
                        ),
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
                      child: Tooltip(
                        message: 'Degradê Destaque',
                        child: Container(
                          width: 30,
                          height: 30,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                _parseHex(_accentHex, _kEdPurple),
                                const Color(0xFFFDE68A),
                              ],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: _titleColor == 'gradient' ? Colors.white : Colors.transparent,
                              width: 2.5,
                            ),
                          ),
                          child: const Icon(Icons.auto_awesome, size: 14, color: Colors.black87),
                        ),
                      ),
                    ),
                    ...['#FFFFFF', '#FDE68A', '#E4E4E7', ..._accents.where((h) => h != '#FFFFFF')].map((hex) {
                      final color = _parseHex(hex, Colors.white);
                      final selected = _titleColor.toUpperCase() == hex.toUpperCase();
                      return GestureDetector(
                        onTap: () {
                          setState(() => _titleColor = hex);
                          _scheduleAutoSave();
                        },
                        child: Container(
                          width: 30,
                          height: 30,
                          decoration: BoxDecoration(
                            color: color,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: selected ? _kEdCyan : Colors.white24,
                              width: selected ? 2.5 : 1,
                            ),
                          ),
                        ),
                      );
                    }),
                    GestureDetector(
                      onTap: () => _pickCustomHex(
                        title: 'Cor do título personalizada',
                        currentHex: _titleColor == 'gradient' ? '#FFFFFF' : _titleColor,
                        onSelected: (v) {
                          setState(() => _titleColor = v);
                          _scheduleAutoSave();
                        },
                      ),
                      child: Tooltip(
                        message: 'Cor HEX personalizada',
                        child: Container(
                          width: 30,
                          height: 30,
                          decoration: BoxDecoration(
                            color: kAlnSurfaceAlt,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white24, width: 1.5),
                          ),
                          child: const Icon(Icons.colorize_rounded, size: 15, color: Colors.white70),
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
                      avatar: CircleAvatar(backgroundColor: _parseHex(e.key, kAlnBackground), radius: 8),
                      label: Text(e.value, style: alnText(12, weight: FontWeight.w600)),
                      backgroundColor: kAlnSurfaceAlt,
                      selectedColor: _kEdPurple.withValues(alpha: 0.2),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 14),
                Text('Tipografia (Fonte)', style: alnText(12, color: kAlnTextSec, weight: FontWeight.w700)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: const [
                    ('sans', 'Moderna (Sans)'),
                    ('display', 'Impacto (Display)'),
                    ('serif', 'Elegante (Serif)'),
                    ('mono', 'Tech (Mono)'),
                  ].map((item) {
                    final selected = _fontFamily == item.$1;
                    return ChoiceChip(
                      selected: selected,
                      onSelected: (_) {
                        setState(() => _fontFamily = item.$1);
                        _scheduleAutoSave();
                      },
                      label: Text(item.$2, style: alnText(12, weight: FontWeight.w600)),
                      backgroundColor: kAlnSurfaceAlt,
                      selectedColor: _kEdPurple.withValues(alpha: 0.2),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 14),
                Text('Estilo dos Botões', style: alnText(12, color: kAlnTextSec, weight: FontWeight.w700)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: const [
                    ('pill', 'Pílula Cheia'),
                    ('rounded', 'Arredondado'),
                    ('outline', 'Contorno Neon'),
                    ('glass', 'Vidro (Glass)'),
                  ].map((item) {
                    final selected = _buttonStyle == item.$1;
                    return ChoiceChip(
                      selected: selected,
                      onSelected: (_) {
                        setState(() => _buttonStyle = item.$1);
                        _scheduleAutoSave();
                      },
                      label: Text(item.$2, style: alnText(12, weight: FontWeight.w600)),
                      backgroundColor: kAlnSurfaceAlt,
                      selectedColor: _kEdPurple.withValues(alpha: 0.2),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 12),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  value: _showVcard,
                  activeThumbColor: _kEdCyan,
                  title: Text('Botão "Salvar na Agenda (.vcf)"', style: alnText(13, weight: FontWeight.w700)),
                  subtitle: Text(
                    'Exibe botão para o cliente baixar seu contato direto no celular',
                    style: alnText(11.5, color: kAlnTextSec),
                  ),
                  onChanged: (v) {
                    setState(() => _showVcard = v);
                    _scheduleAutoSave();
                  },
                ),
                const SizedBox(height: 6),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  value: _directMode,
                  activeThumbColor: _kEdAmber,
                  title: Text('Modo Link Direto na Plaquinha', style: alnText(13, weight: FontWeight.w700)),
                  subtitle: Text(
                    'Redireciona direto para a URL abaixo em vez de abrir o BioSite',
                    style: alnText(11.5, color: kAlnTextSec),
                  ),
                  onChanged: (v) {
                    setState(() => _directMode = v);
                    _scheduleAutoSave();
                  },
                ),
                if (_directMode) ...[
                  const SizedBox(height: 6),
                  TextField(
                    controller: _directUrlCtrl,
                    style: alnText(13),
                    decoration: _deco('URL de redirecionamento direto (https://...)'),
                  ),
                ],
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  value: _active,
                  activeThumbColor: _kEdEmerald,
                  title: Text('BioSite Ativo', style: alnText(13, weight: FontWeight.w700)),
                  onChanged: (v) {
                    setState(() => _active = v);
                    _scheduleAutoSave();
                  },
                ),
              ],
            ),
          ),
                ],
                if (_editorStep == 2) ...[
                  _sectionBox(
                    'Card de Status / Horário & Prova Social',
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SwitchListTile.adaptive(
                          contentPadding: EdgeInsets.zero,
                          value: _statusOpen,
                          activeThumbColor: _kEdEmerald,
                          title: Text('Status Aberto Agora (manual)', style: alnText(13, weight: FontWeight.w700)),
                          subtitle: Text(
                            'Se preencher os Horários de Funcionamento na aba 4 e deixar Etiqueta/Destaque vazios, calcula automático!',
                            style: alnText(11.5, color: kAlnTextSec),
                          ),
                          onChanged: (v) => setState(() => _statusOpen = v),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _statusBadgeCtrl,
                                style: alnText(13),
                                decoration: _deco('Etiqueta (opcional, auto se vazio)'),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: TextField(
                                controller: _statusHeadlineCtrl,
                                style: alnText(13),
                                decoration: _deco('Destaque (opcional, auto se vazio)'),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _statusCtaLabelCtrl,
                                style: alnText(13),
                                decoration: _deco('Botão do card (ex: Reservar meu horário)'),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: TextField(
                                controller: _statusFollowersCtrl,
                                style: alnText(13),
                                decoration: _deco('Seguidores (ex: 659 seguidores)'),
                              ),
                            ),
                          ],
                        ),
                        if (_advancedMode) ...[
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _statusCtaUrlCtrl,
                                  style: alnText(13),
                                  decoration: _deco('Link do botão (manual)'),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: TextField(
                                  controller: _statusRatingCtrl,
                                  style: alnText(13),
                                  decoration: _deco('Avaliações do card (manual)'),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  _sectionBox(
                    'Wi-Fi da Loja (Opcional)',
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Permite que quem encostar na plaquinha veja o nome e copie a senha do Wi-Fi com 1 toque.',
                          style: alnText(11.5, color: kAlnTextSec),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _wifiSsidCtrl,
                                style: alnText(13),
                                decoration: _deco('Nome da Rede Wi-Fi (SSID)'),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: TextField(
                                controller: _wifiPassCtrl,
                                style: alnText(13),
                                decoration: _deco('Senha do Wi-Fi'),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          children: const [
                            ('WPA', 'WPA/WPA2'),
                            ('WEP', 'WEP'),
                            ('nopass', 'Rede Aberta'),
                          ].map((s) {
                            return ChoiceChip(
                              selected: _wifiSecurity == s.$1,
                              onSelected: (_) {
                                setState(() => _wifiSecurity = s.$1);
                                _scheduleAutoSave();
                              },
                              label: Text(s.$2, style: alnText(12, weight: FontWeight.w600)),
                              backgroundColor: kAlnSurfaceAlt,
                              selectedColor: _kEdCyan.withValues(alpha: 0.2),
                            );
                          }).toList(),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  _sectionBox(
                    'Blocos & Botões (${_blocks.length})',
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      'Reordene, edite ou ative/desative cada bloco em tempo real',
                      style: alnText(12, color: kAlnTextSec),
                    ),
                    ElevatedButton.icon(
                      onPressed: () => _openBlockDialog(),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _kEdCyan,
                        foregroundColor: Colors.black,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      icon: const Icon(Icons.add_rounded, size: 16),
                      label: Text('Adicionar Bloco',
                          style: alnText(12, weight: FontWeight.w800, color: Colors.black)),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (_blocks.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 18),
                    child: Center(
                      child: Text('Nenhum bloco ainda. Clique em "Adicionar Bloco".',
                          style: alnText(12.5, color: kAlnTextSec)),
                    ),
                  )
                else
                  for (var i = 0; i < _blocks.length; i++) ...[
                    _blockEditorRow(_blocks[i], i),
                    if (i < _blocks.length - 1) const SizedBox(height: 8),
                  ],
              ],
            ),
          ),
                ],
                if (_editorStep == 3) ...[
                  _sectionBox(
                    'Catálogo / Serviços (${_catalogItems.length})',
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _catalogEyebrowCtrl,
                        style: alnText(13),
                        decoration: _deco('Etiqueta (ex: SERVIÇOS)'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _catalogTitleCtrl,
                        style: alnText(13),
                        decoration: _deco('Título (ex: FEITO PARA O SEU ESTILO)'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _catalogDescCtrl,
                  maxLines: 2,
                  style: alnText(13),
                  decoration: _deco('Descrição curta do catálogo (opcional)'),
                ),
                const SizedBox(height: 10),
                Align(
                  alignment: Alignment.centerRight,
                  child: ElevatedButton.icon(
                    onPressed: _openCatalogItemDialog,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _kEdCyan,
                      foregroundColor: Colors.black,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    icon: const Icon(Icons.add_photo_alternate_outlined, size: 16),
                    label: Text('Adicionar Serviço/Item',
                        style: alnText(12, weight: FontWeight.w800, color: Colors.black)),
                  ),
                ),
                if (_catalogItems.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  for (var i = 0; i < _catalogItems.length; i++)
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: (_catalogItems[i].imageUrl != null && _catalogItems[i].imageUrl!.isNotEmpty)
                          ? ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: Image.network(_catalogItems[i].imageUrl!,
                                  width: 36, height: 36, fit: BoxFit.cover,
                                  errorBuilder: (_, _, _) => const Icon(Icons.image_outlined)),
                            )
                          : const Icon(Icons.auto_awesome_outlined, color: _kEdCyan),
                      title: Text(_catalogItems[i].title, style: alnText(13, weight: FontWeight.w700)),
                      subtitle: (_catalogItems[i].description != null || _catalogItems[i].price != null)
                          ? Text(
                              [
                                if (_catalogItems[i].price != null) _catalogItems[i].price!,
                                if (_catalogItems[i].description != null) _catalogItems[i].description!,
                              ].join(' · '),
                              style: alnText(11.5, color: _kEdEmerald),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            )
                          : null,
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: 'Enviar imagem',
                            icon: Icon(
                              Icons.add_photo_alternate_outlined,
                              size: 17,
                              color: (_catalogItems[i].imageUrl != null &&
                                      _catalogItems[i].imageUrl!.isNotEmpty)
                                  ? _kEdEmerald
                                  : _kEdAmber,
                            ),
                            onPressed: () => _pickAndUploadCatalogImage(i),
                          ),
                          IconButton(
                            tooltip: 'Editar serviço',
                            icon: const Icon(Icons.edit_outlined, size: 17, color: _kEdCyan),
                            onPressed: () => _openCatalogItemDialog(
                              existing: _catalogItems[i],
                              index: i,
                            ),
                          ),
                          IconButton(
                            tooltip: 'Remover',
                            icon: const Icon(Icons.delete_outline_rounded,
                                size: 17, color: Colors.redAccent),
                            onPressed: () => setState(() => _catalogItems.removeAt(i)),
                          ),
                        ],
                      ),
                    ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          _sectionBox(
            'Horário de Funcionamento (${_hoursRows.length})',
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _hoursEyebrowCtrl,
                        style: alnText(13),
                        decoration: _deco('Etiqueta (ex: FUNCIONAMENTO)'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _hoursTitleCtrl,
                        style: alnText(13),
                        decoration: _deco('Título (ex: HORÁRIO DE ATENDIMENTO)'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () {
                        setState(() {
                          _hoursRows = const [
                            BioHourItem(day: 'Segunda-feira', time: '08:30 – 18:30'),
                            BioHourItem(day: 'Terça-feira', time: '08:30 – 18:30'),
                            BioHourItem(day: 'Quarta-feira', time: '08:30 – 18:30'),
                            BioHourItem(day: 'Quinta-feira', time: '08:30 – 18:30'),
                            BioHourItem(day: 'Sexta-feira', time: '08:30 – 19:00'),
                            BioHourItem(day: 'Sábado', time: '08:30 – 17:00'),
                          ];
                        });
                        _scheduleAutoSave();
                      },
                      icon: const Icon(Icons.auto_fix_high_rounded, size: 15, color: _kEdAmber),
                      label: Text('Preencher Seg–Sáb padrão',
                          style: alnText(12, weight: FontWeight.w700, color: _kEdAmber)),
                    ),
                    if (_hoursRows.isNotEmpty)
                      OutlinedButton.icon(
                        onPressed: () {
                          final baseTime = _hoursRows.first.time;
                          final sat = _hoursRows.where((h) => h.day.toLowerCase().contains('sáb') || h.day.toLowerCase().contains('sab')).toList();
                          final sun = _hoursRows.where((h) => h.day.toLowerCase().contains('dom')).toList();
                          setState(() {
                            _hoursRows = [
                              BioHourItem(day: 'Segunda-feira', time: baseTime),
                              BioHourItem(day: 'Terça-feira', time: baseTime),
                              BioHourItem(day: 'Quarta-feira', time: baseTime),
                              BioHourItem(day: 'Quinta-feira', time: baseTime),
                              BioHourItem(day: 'Sexta-feira', time: baseTime),
                              ...sat,
                              ...sun,
                            ];
                          });
                          _scheduleAutoSave();
                        },
                        icon: const Icon(Icons.copy_all_rounded, size: 15, color: _kEdPurple),
                        label: Text('Copiar 1º para Seg–Sex',
                            style: alnText(12, weight: FontWeight.w700, color: _kEdPurple)),
                      ),
                    ElevatedButton.icon(
                      onPressed: _openHourDialog,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _kEdCyan,
                        foregroundColor: Colors.black,
                      ),
                      icon: const Icon(Icons.add_rounded, size: 16),
                      label: Text('Adicionar Dia',
                          style: alnText(12, weight: FontWeight.w800, color: Colors.black)),
                    ),
                  ],
                ),
                if (_hoursRows.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  for (var i = 0; i < _hoursRows.length; i++)
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(_hoursRows[i].day, style: alnText(13, weight: FontWeight.w600)),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(_hoursRows[i].time, style: alnText(12.5, weight: FontWeight.w700, color: _kEdCyan)),
                          IconButton(
                            icon: const Icon(Icons.delete_outline_rounded, size: 17, color: Colors.redAccent),
                            onPressed: () {
                              setState(() => _hoursRows.removeAt(i));
                              _scheduleAutoSave();
                            },
                          ),
                        ],
                      ),
                    ),
                ],
              ],
            ),
          ),
                  const SizedBox(height: 16),
                  _sectionBox(
                    'Galeria / Portfólio (${_galleryUrls.length})',
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Fotos em carrossel automático (cortes, pratos, imóveis ou resultados)',
                                style: alnText(12, color: kAlnTextSec),
                              ),
                            ),
                            ElevatedButton.icon(
                              onPressed: _uploadingGallery ? null : _pickAndUploadGalleryImage,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: _kEdPurple,
                                foregroundColor: Colors.white,
                              ),
                              icon: _uploadingGallery
                                  ? const SizedBox(
                                      width: 14,
                                      height: 14,
                                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                    )
                                  : const Icon(Icons.add_photo_alternate_rounded, size: 16),
                              label: Text(
                                _uploadingGallery ? 'Enviando...' : 'Adicionar Foto',
                                style: alnText(12, weight: FontWeight.w800),
                              ),
                            ),
                          ],
                        ),
                        if (_galleryUrls.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          SizedBox(
                            height: 92,
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              itemCount: _galleryUrls.length,
                              separatorBuilder: (_, _) => const SizedBox(width: 10),
                              itemBuilder: (_, idx) => Stack(
                                children: [
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(12),
                                    child: Image.network(
                                      _galleryUrls[idx],
                                      width: 92,
                                      height: 92,
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, _, _) => Container(
                                        width: 92,
                                        height: 92,
                                        color: kAlnSurfaceAlt,
                                        child: const Icon(Icons.broken_image_outlined, color: kAlnTextSec),
                                      ),
                                    ),
                                  ),
                                  Positioned(
                                    top: 4,
                                    right: 4,
                                    child: InkWell(
                                      onTap: () {
                                        setState(() => _galleryUrls.removeAt(idx));
                                        _scheduleAutoSave();
                                      },
                                      child: Container(
                                        padding: const EdgeInsets.all(4),
                                        decoration: const BoxDecoration(
                                          color: Colors.black87,
                                          shape: BoxShape.circle,
                                        ),
                                        child: const Icon(Icons.close, size: 13, color: Colors.white),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  _sectionBox(
                    _orderBuilderMode == 'booking'
                        ? 'Agende seu Corte — Barbearia (${_orderBuilderItems.length} itens)'
                        : 'Monte seu Pedido — Restaurante (${_orderBuilderItems.length} itens)',
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SwitchListTile.adaptive(
                          contentPadding: EdgeInsets.zero,
                          value: _orderBuilderEnabled,
                          activeThumbColor: _kEdAmber,
                          title: Text('Ativar bloco interativo no WhatsApp',
                              style: alnText(13, weight: FontWeight.w700)),
                          subtitle: Text(
                            'O cliente escolhe os itens/quantidades e envia o resumo pronto para o seu WhatsApp.',
                            style: alnText(11.5, color: kAlnTextSec),
                          ),
                          onChanged: (v) {
                            setState(() => _orderBuilderEnabled = v);
                            _scheduleAutoSave();
                          },
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            ChoiceChip(
                              selected: _orderBuilderMode == 'order',
                              onSelected: (_) {
                                setState(() {
                                  _orderBuilderMode = 'order';
                                  if (_orderEyebrowCtrl.text.trim() == 'AGENDE JÁ') {
                                    _orderEyebrowCtrl.text = 'PEÇA JÁ';
                                  }
                                  if (_orderTitleCtrl.text.trim() == 'AGENDE SEU CORTE') {
                                    _orderTitleCtrl.text = 'MONTE SEU PEDIDO';
                                  }
                                  _orderSubCtrl.text =
                                      'Escolha as quantidades e mande pronto no WhatsApp. Preços ilustrativos — o valor final é sempre confirmado por lá.';
                                });
                                _scheduleAutoSave();
                              },
                              label: Text('🍔 Restaurante (Monte seu Pedido)',
                                  style: alnText(12, weight: FontWeight.w700)),
                              backgroundColor: kAlnSurfaceAlt,
                              selectedColor: _kEdAmber.withValues(alpha: 0.22),
                            ),
                            ChoiceChip(
                              selected: _orderBuilderMode == 'booking',
                              onSelected: (_) {
                                setState(() {
                                  _orderBuilderMode = 'booking';
                                  if (_orderEyebrowCtrl.text.trim() == 'PEÇA JÁ') {
                                    _orderEyebrowCtrl.text = 'AGENDE JÁ';
                                  }
                                  if (_orderTitleCtrl.text.trim() == 'MONTE SEU PEDIDO') {
                                    _orderTitleCtrl.text = 'AGENDE SEU CORTE';
                                  }
                                  _orderSubCtrl.text =
                                      'Escolha os serviços e mande seu horário preferido direto no WhatsApp.';
                                });
                                _scheduleAutoSave();
                              },
                              label: Text('✂️ Barbearia (Agende seu Corte)',
                                  style: alnText(12, weight: FontWeight.w700)),
                              backgroundColor: kAlnSurfaceAlt,
                              selectedColor: _kEdPurple.withValues(alpha: 0.22),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _orderEyebrowCtrl,
                                style: alnText(13),
                                decoration: _deco('Etiqueta (ex: PEÇA JÁ)'),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: TextField(
                                controller: _orderTitleCtrl,
                                style: alnText(13),
                                decoration: _deco('Título (ex: MONTE SEU PEDIDO)'),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: _orderSubCtrl,
                          maxLines: 2,
                          style: alnText(13),
                          decoration: _deco('Descrição curta'),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            OutlinedButton.icon(
                              onPressed: () {
                                setState(() {
                                  _orderBuilderEnabled = true;
                                  _orderBuilderItems = _orderBuilderMode == 'booking'
                                      ? const [
                                          BioOrderItem(category: 'Cortes', name: 'Corte Masculino', price: 'R\$ 45,00'),
                                          BioOrderItem(category: 'Cortes', name: 'Corte + Sobrancelha', price: 'R\$ 55,00'),
                                          BioOrderItem(category: 'Barba', name: 'Barba Completa', price: 'R\$ 35,00'),
                                          BioOrderItem(category: 'Combos', name: 'Combo Corte + Barba', price: 'R\$ 70,00'),
                                        ]
                                      : const [
                                          BioOrderItem(category: 'Salgateria', name: 'Coxinha', price: 'R\$ 6,00'),
                                          BioOrderItem(category: 'Salgateria', name: 'Risole de carne', price: 'R\$ 6,00'),
                                          BioOrderItem(category: 'Salgateria', name: 'Bolinha de queijo', price: 'R\$ 6,00'),
                                          BioOrderItem(category: 'Boleria', name: 'Fatia de Bolo', price: 'R\$ 12,00'),
                                          BioOrderItem(category: 'Açaiteria', name: 'Açaí 300ml', price: 'R\$ 16,00'),
                                        ];
                                });
                                _scheduleAutoSave();
                              },
                              icon: const Icon(Icons.auto_fix_high_rounded, size: 15, color: _kEdAmber),
                              label: Text('Preencher Exemplo',
                                  style: alnText(12, weight: FontWeight.w700, color: _kEdAmber)),
                            ),
                            ElevatedButton.icon(
                              onPressed: _openOrderItemDialog,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: _kEdCyan,
                                foregroundColor: Colors.black,
                              ),
                              icon: const Icon(Icons.add_rounded, size: 16),
                              label: Text('Adicionar Item',
                                  style: alnText(12, weight: FontWeight.w800, color: Colors.black)),
                            ),
                          ],
                        ),
                        if (_orderBuilderItems.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          for (var i = 0; i < _orderBuilderItems.length; i++)
                            ListTile(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              title: Text(
                                '${_orderBuilderItems[i].name}${_orderBuilderItems[i].price != null ? ' · ${_orderBuilderItems[i].price}' : ''}',
                                style: alnText(13, weight: FontWeight.w600),
                              ),
                              subtitle: Text(
                                _orderBuilderItems[i].category,
                                style: alnText(11, color: _kEdCyan),
                              ),
                              trailing: IconButton(
                                icon: const Icon(Icons.delete_outline_rounded, size: 17, color: Colors.redAccent),
                                onPressed: () {
                                  setState(() => _orderBuilderItems.removeAt(i));
                                  _scheduleAutoSave();
                                },
                              ),
                            ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  _sectionBox(
                    'Formas de Pagamento (${_paymentMethods.length})',
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Selecione as formas aceitas para exibir o bloco no BioSite.',
                          style: alnText(12, color: kAlnTextSec),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: const [
                            'Pix',
                            'Dinheiro',
                            'Cartão de crédito',
                            'Cartão de débito',
                            'Vale-alimentação',
                            'Link de pagamento',
                          ].map((m) {
                            final selected = _paymentMethods.contains(m);
                            return FilterChip(
                              selected: selected,
                              onSelected: (v) {
                                setState(() {
                                  if (v) {
                                    _paymentMethods = [..._paymentMethods, m];
                                  } else {
                                    _paymentMethods = _paymentMethods.where((x) => x != m).toList();
                                  }
                                });
                                _scheduleAutoSave();
                              },
                              label: Text(m, style: alnText(12, weight: FontWeight.w600)),
                              backgroundColor: kAlnSurfaceAlt,
                              selectedColor: _kEdAmber.withValues(alpha: 0.22),
                              checkmarkColor: _kEdAmber,
                            );
                          }).toList(),
                        ),
                      ],
                    ),
                  ),
                ],
                if (_editorStep == 4) ...[
                  _sectionBox(
                    'Depoimentos (${_testimonials.length})',
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _testiEyebrowCtrl,
                        style: alnText(13),
                        decoration: _deco('Etiqueta (ex: QUEM VEM, VOLTA)'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _testiTitleCtrl,
                        style: alnText(13),
                        decoration: _deco('Título (ex: O QUE DIZEM NO GOOGLE)'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Align(
                  alignment: Alignment.centerRight,
                  child: ElevatedButton.icon(
                    onPressed: _openTestimonialDialog,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _kEdCyan,
                      foregroundColor: Colors.black,
                    ),
                    icon: const Icon(Icons.format_quote_rounded, size: 16),
                    label: Text('Adicionar Depoimento',
                        style: alnText(12, weight: FontWeight.w800, color: Colors.black)),
                  ),
                ),
                if (_testimonials.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  for (var i = 0; i < _testimonials.length; i++)
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text('${_testimonials[i].author} (${_testimonials[i].source ?? 'Google'})',
                          style: alnText(13, weight: FontWeight.w700)),
                      subtitle: Text(_testimonials[i].quote,
                          style: alnText(11.5, color: kAlnTextSec), maxLines: 2, overflow: TextOverflow.ellipsis),
                      trailing: IconButton(
                        icon: const Icon(Icons.delete_outline_rounded, size: 17, color: Colors.redAccent),
                        onPressed: () => setState(() => _testimonials.removeAt(i)),
                      ),
                    ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          _sectionBox(
            'Seção Final, Google Maps & Rodapé',
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _finalCtaTitleCtrl,
                        style: alnText(13),
                        decoration: _deco('Título Final (ex: BORA RENOVAR O VISUAL?)'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _finalCtaSubCtrl,
                        style: alnText(13),
                        decoration: _deco('Subtítulo Final (ex: Chame no WhatsApp...)'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _mapAddressCtrl,
                  style: alnText(13),
                  decoration: _deco('Endereço para Google Maps & Rodapé (ex: Rua X, 799 - Centro)'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _mapEmbedCtrl,
                  style: alnText(13),
                  decoration: _deco('URL Embed do Google Maps (opcional, gera automático pelo endereço)'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _footerCopyrightCtrl,
                  style: alnText(13),
                  decoration: _deco('Texto do Rodapé (padrão 2027)'),
                ),
              ],
            ),
          ),
                ],
                const SizedBox(height: 18),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    if (_editorStep > 0)
                      OutlinedButton.icon(
                        onPressed: () => setState(() => _editorStep -= 1),
                        icon: const Icon(Icons.arrow_back_rounded, size: 16),
                        label: const Text('Etapa anterior'),
                      )
                    else
                      const SizedBox.shrink(),
                    if (_editorStep < 4)
                      ElevatedButton.icon(
                        onPressed: () => setState(() => _editorStep += 1),
                        style: ElevatedButton.styleFrom(backgroundColor: _kEdCyan, foregroundColor: Colors.black),
                        icon: const Icon(Icons.arrow_forward_rounded, size: 16),
                        label: Text('Próxima etapa', style: alnText(12.5, weight: FontWeight.w800, color: Colors.black)),
                      )
                    else
                      const SizedBox.shrink(),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _blockEditorRow(BioBlock b, int index) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: kAlnSurfaceAlt,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: b.enabled ? Colors.white.withValues(alpha: 0.08) : Colors.white.withValues(alpha: 0.03),
        ),
      ),
      child: Row(
        children: [
          if (b.imageUrl != null && b.imageUrl!.isNotEmpty)
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.network(
                b.imageUrl!,
                width: 32,
                height: 32,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) =>
                    Text(_emojiForType(b.type), style: const TextStyle(fontSize: 18)),
              ),
            )
          else
            Text(_emojiForType(b.type), style: const TextStyle(fontSize: 18)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  b.title,
                  style: alnText(
                    13,
                    weight: FontWeight.w700,
                    color: b.enabled ? Colors.white : kAlnTextSec,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  '${b.type}${b.subtitle != null ? ' · ${b.subtitle}' : ''}${(b.value ?? b.url) != null ? ' · ${b.value ?? b.url}' : ''}',
                  style: alnText(11, color: kAlnTextSec),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Subir',
            onPressed: index > 0 ? () => _moveBlock(index, -1) : null,
            icon: const Icon(Icons.arrow_upward_rounded, size: 16),
          ),
          IconButton(
            tooltip: 'Descer',
            onPressed: index < _blocks.length - 1 ? () => _moveBlock(index, 1) : null,
            icon: const Icon(Icons.arrow_downward_rounded, size: 16),
          ),
          Switch.adaptive(
            value: b.enabled,
            activeThumbColor: _kEdEmerald,
            onChanged: (v) {
              setState(() => _blocks[index] = b.copyWith(enabled: v));
              _scheduleAutoSave();
            },
          ),
          IconButton(
            tooltip: 'Enviar imagem do card',
            onPressed: _uploadingBlockIndex == index ? null : () => _pickAndUploadBlockImage(index),
            icon: _uploadingBlockIndex == index
                ? const SizedBox(
                    width: 15,
                    height: 15,
                    child: CircularProgressIndicator(strokeWidth: 2, color: _kEdAmber),
                  )
                : Icon(
                    Icons.add_photo_alternate_outlined,
                    size: 18,
                    color: (b.imageUrl != null && b.imageUrl!.isNotEmpty) ? _kEdEmerald : _kEdAmber,
                  ),
          ),
          IconButton(
            tooltip: 'Editar bloco',
            icon: const Icon(Icons.edit_outlined, size: 17, color: _kEdCyan),
            onPressed: () => _openBlockDialog(existing: b, index: index),
          ),
          IconButton(
            tooltip: 'Remover',
            icon: const Icon(Icons.delete_outline_rounded, size: 17, color: Colors.redAccent),
            onPressed: () {
              setState(() => _blocks.removeAt(index));
              _scheduleAutoSave();
            },
          ),
        ],
      ),
    );
  }

  ({bool isOpen, String badge, String headline})? _computeAutoStatus() {
    if (_hoursRows.isEmpty) return null;
    final dayMatchers = <RegExp, int>{
      RegExp(r'seg', caseSensitive: false): DateTime.monday,
      RegExp(r'ter', caseSensitive: false): DateTime.tuesday,
      RegExp(r'qua', caseSensitive: false): DateTime.wednesday,
      RegExp(r'qui', caseSensitive: false): DateTime.thursday,
      RegExp(r'sex', caseSensitive: false): DateTime.friday,
      RegExp(r's[aá]b', caseSensitive: false): DateTime.saturday,
      RegExp(r'dom', caseSensitive: false): DateTime.sunday,
    };
    const dayNames = <int, String>{
      DateTime.monday: 'SEGUNDA',
      DateTime.tuesday: 'TERÇA',
      DateTime.wednesday: 'QUARTA',
      DateTime.thursday: 'QUINTA',
      DateTime.friday: 'SEXTA',
      DateTime.saturday: 'SÁBADO',
      DateTime.sunday: 'DOMINGO',
    };

    int? parseMins(String s) {
      final m = RegExp(r'(\d{1,2})[:h](\d{2})').firstMatch(s);
      if (m == null) return null;
      return int.parse(m.group(1)!) * 60 + int.parse(m.group(2)!);
    }

    String fmt(int mins) =>
        '${(mins ~/ 60).toString().padLeft(2, '0')}:${(mins % 60).toString().padLeft(2, '0')}';

    final byDay = <int, List<(int start, int end)>>{};
    for (final row in _hoursRows) {
      int? dayIdx;
      for (final e in dayMatchers.entries) {
        if (e.key.hasMatch(row.day)) {
          dayIdx = e.value;
          break;
        }
      }
      if (dayIdx == null || RegExp(r'fechad', caseSensitive: false).hasMatch(row.time)) continue;
      final parts = row.time.split(RegExp(r'[-–—]|às|ate|até', caseSensitive: false));
      if (parts.length < 2) continue;
      final s = parseMins(parts[0]);
      final e = parseMins(parts[1]);
      if (s == null || e == null) continue;
      byDay.putIfAbsent(dayIdx, () => []).add((s, e));
    }
    if (byDay.isEmpty) return null;

    final now = DateTime.now();
    final nowMin = now.hour * 60 + now.minute;
    final todayRanges = (byDay[now.weekday] ?? [])..sort((a, b) => a.$1.compareTo(b.$1));
    for (final r in todayRanges) {
      if (nowMin >= r.$1 && nowMin < r.$2) {
        return (isOpen: true, badge: 'ABERTO AGORA', headline: 'FECHA ÀS ${fmt(r.$2)}');
      }
    }
    for (final r in todayRanges) {
      if (r.$1 > nowMin) {
        return (isOpen: false, badge: 'FECHADO NO MOMENTO', headline: 'ABRE HOJE ÀS ${fmt(r.$1)}');
      }
    }
    for (var offset = 1; offset <= 7; offset++) {
      final nextDay = ((now.weekday - 1 + offset) % 7) + 1;
      final ranges = (byDay[nextDay] ?? [])..sort((a, b) => a.$1.compareTo(b.$1));
      if (ranges.isNotEmpty) {
        final label = offset == 1 ? 'AMANHÃ' : (dayNames[nextDay] ?? '');
        return (
          isOpen: false,
          badge: 'FECHADO NO MOMENTO',
          headline: 'ABRE $label ÀS ${fmt(ranges.first.$1)}',
        );
      }
    }
    return null;
  }

  Widget _buildPreviewPane(String slugPreview) {
    final accent = _parseHex(_accentHex, _kEdPurple);
    final bg = _parseHex(_bgHex, const Color(0xFF0B0D13));
    final title = _titleCtrl.text.trim().isEmpty ? 'Seu Nome / Empresa' : _titleCtrl.text.trim();
    final subtitle = _subtitleCtrl.text.trim();
    final bio = _bioCtrl.text.trim();
    final avatar = _avatarCtrl.text.trim();
    final enabledBlocks = _blocks.where((b) => b.enabled).toList();
    final initials = title
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .take(2)
        .map((p) => p[0].toUpperCase())
        .join();

    return Container(
      color: const Color(0xFF0A0B10),
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.visibility_outlined, size: 16, color: _kEdCyan),
              const SizedBox(width: 6),
              Text('Preview ao Vivo (Celular)', style: alnText(12.5, weight: FontWeight.w700, color: _kEdCyan)),
            ],
          ),
          const SizedBox(height: 12),
          Expanded(
            child: Center(
              child: Container(
                width: 320,
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: BorderRadius.circular(36),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.16), width: 4),
                  boxShadow: [
                    BoxShadow(
                      color: accent.withValues(alpha: 0.18),
                      blurRadius: 32,
                      spreadRadius: 2,
                    ),
                  ],
                ),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    // Notch + fake browser bar
                    Container(
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                      color: Colors.black.withValues(alpha: 0.35),
                      child: Column(
                        children: [
                          Container(
                            width: 64,
                            height: 5,
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.25),
                              borderRadius: BorderRadius.circular(99),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.06),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              'sites.fgaos.com.br/bio/$slugPreview',
                              style: alnText(10, color: kAlnTextSec),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (_directMode)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        color: _kEdAmber.withValues(alpha: 0.16),
                        child: Text(
                          '⚡ Modo Link Direto ativo → redireciona direto ao encostar na plaquinha',
                          style: alnText(10.5, weight: FontWeight.w700, color: _kEdAmber),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    Expanded(
                      child: Stack(
                        children: [
                          Container(
                            width: double.infinity,
                            decoration: BoxDecoration(
                              gradient: RadialGradient(
                                center: Alignment.topCenter,
                                radius: 1.15,
                                colors: [accent.withValues(alpha: 0.18), bg],
                              ),
                            ),
                            child: ListView(
                              padding: const EdgeInsets.fromLTRB(16, 22, 16, 72),
                              children: [
                                if (_heroVideoCtrl.text.trim().isNotEmpty) ...[
                                  Center(
                                    child: Container(
                                      margin: const EdgeInsets.only(bottom: 10),
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: Colors.black.withValues(alpha: 0.55),
                                        borderRadius: BorderRadius.circular(999),
                                        border: Border.all(color: _kEdCyan.withValues(alpha: 0.45)),
                                      ),
                                      child: Text(
                                        '🎬 Vídeo de fundo ativo',
                                        style: alnText(9.5, weight: FontWeight.w700, color: _kEdCyan),
                                      ),
                                    ),
                                  ),
                                ],
                                Center(
                              child: Container(
                                width: 72,
                                height: 72,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: accent.withValues(alpha: 0.16),
                                  border: Border.all(color: accent, width: 2),
                                ),
                                clipBehavior: Clip.antiAlias,
                                child: avatar.isNotEmpty
                                    ? Image.network(
                                        avatar,
                                        fit: BoxFit.cover,
                                        errorBuilder: (_, _, _) => Center(
                                          child: Text(initials.isEmpty ? 'BF' : initials,
                                              style: alnText(20, weight: FontWeight.w800)),
                                        ),
                                      )
                                    : Center(
                                        child: Text(initials.isEmpty ? 'BF' : initials,
                                            style: alnText(20, weight: FontWeight.w800)),
                                      ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            if (_titleColor == 'gradient')
                              ShaderMask(
                                shaderCallback: (bounds) => LinearGradient(
                                  colors: [accent, const Color(0xFFFDE68A)],
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                ).createShader(bounds),
                                child: Text(
                                  title,
                                  textAlign: TextAlign.center,
                                  style: alnText(17, color: Colors.white, weight: FontWeight.w800),
                                ),
                              )
                            else
                              Text(
                                title,
                                textAlign: TextAlign.center,
                                style: alnText(
                                  17,
                                  color: _parseHex(_titleColor, Colors.white),
                                  weight: FontWeight.w800,
                                ),
                              ),
                            if (subtitle.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Center(
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.48),
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(
                                      color: const Color(0xFFF5C542).withValues(alpha: 0.38),
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(
                                        Icons.star_rounded,
                                        size: 14,
                                        color: Color(0xFFF5C542),
                                      ),
                                      const SizedBox(width: 6),
                                      Flexible(
                                        child: Text(
                                          subtitle,
                                          textAlign: TextAlign.center,
                                          style: alnText(
                                            11.5,
                                            weight: FontWeight.w500,
                                            color: Colors.white.withValues(alpha: 0.9),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                            if (bio.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Text(
                                bio,
                                textAlign: TextAlign.center,
                                style: alnText(11.5, color: Colors.white70),
                              ),
                            ],
                            if (_cta1LabelCtrl.text.trim().isNotEmpty ||
                                _cta2LabelCtrl.text.trim().isNotEmpty ||
                                _showVcard) ...[
                              const SizedBox(height: 12),
                              Wrap(
                                alignment: WrapAlignment.center,
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  if (_cta1LabelCtrl.text.trim().isNotEmpty)
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                                      decoration: BoxDecoration(
                                        gradient: (_buttonStyle == 'outline' || _buttonStyle == 'glass')
                                            ? null
                                            : LinearGradient(
                                                colors: [accent, const Color(0xFFFDE68A)],
                                              ),
                                        color: _buttonStyle == 'outline'
                                            ? Colors.transparent
                                            : (_buttonStyle == 'glass'
                                                ? Colors.white.withValues(alpha: 0.12)
                                                : null),
                                        border: _buttonStyle == 'outline'
                                            ? Border.all(color: accent, width: 1.5)
                                            : (_buttonStyle == 'glass'
                                                ? Border.all(color: Colors.white.withValues(alpha: 0.25))
                                                : null),
                                        borderRadius: BorderRadius.circular(
                                            _buttonStyle == 'rounded' ? 12 : 999),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Image.asset(
                                            'assets/icons/whatsapp-circle.png',
                                            width: 14,
                                            height: 14,
                                          ),
                                          const SizedBox(width: 5),
                                          Text(
                                            _cta1LabelCtrl.text.trim(),
                                            style: alnText(
                                              11,
                                              weight: FontWeight.w800,
                                              color: (_buttonStyle == 'outline' || _buttonStyle == 'glass')
                                                  ? Colors.white
                                                  : Colors.black87,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  if (_cta2LabelCtrl.text.trim().isNotEmpty)
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                                      decoration: BoxDecoration(
                                        color: Colors.black.withValues(alpha: 0.55),
                                        borderRadius: BorderRadius.circular(
                                            _buttonStyle == 'rounded' ? 12 : 999),
                                        border: Border.all(
                                          color: Colors.white.withValues(alpha: 0.16),
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Image.asset(
                                            'assets/icons/instagram-circle.png',
                                            width: 14,
                                            height: 14,
                                          ),
                                          const SizedBox(width: 5),
                                          Text(
                                            _cta2LabelCtrl.text.trim(),
                                            style: alnText(11,
                                                weight: FontWeight.w700, color: Colors.white),
                                          ),
                                        ],
                                      ),
                                    ),
                                  if (_showVcard)
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                                      decoration: BoxDecoration(
                                        color: Colors.white.withValues(alpha: 0.10),
                                        borderRadius: BorderRadius.circular(
                                            _buttonStyle == 'rounded' ? 12 : 999),
                                        border: Border.all(
                                          color: Colors.white.withValues(alpha: 0.22),
                                        ),
                                      ),
                                      child: Text(
                                        '📇 Salvar na Agenda',
                                        style: alnText(11, weight: FontWeight.w700, color: Colors.white),
                                      ),
                                    ),
                                ],
                              ),
                            ],
                            Builder(builder: (_) {
                              final auto = _computeAutoStatus();
                              final effectiveOpen = auto != null ? auto.isOpen : _statusOpen;
                              final effectiveBadge = _statusBadgeCtrl.text.trim().isNotEmpty
                                  ? _statusBadgeCtrl.text.trim()
                                  : (auto?.badge ?? '');
                              final effectiveHeadline = _statusHeadlineCtrl.text.trim().isNotEmpty
                                  ? _statusHeadlineCtrl.text.trim()
                                  : (auto?.headline ?? '');
                              final showCard = effectiveBadge.isNotEmpty ||
                                  effectiveHeadline.isNotEmpty ||
                                  _statusCtaLabelCtrl.text.trim().isNotEmpty;
                              if (!showCard) return const SizedBox.shrink();

                              return Column(
                                children: [
                                  const SizedBox(height: 14),
                                  Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF0F0D0B).withValues(alpha: 0.88),
                                      borderRadius: BorderRadius.circular(18),
                                      border: Border.all(
                                        color: const Color(0xFFF5C542).withValues(alpha: 0.28),
                                      ),
                                    ),
                                    child: Column(
                                      children: [
                                        if (effectiveBadge.isNotEmpty)
                                          Row(
                                            mainAxisAlignment: MainAxisAlignment.center,
                                            children: [
                                              Container(
                                                width: 6,
                                                height: 6,
                                                decoration: BoxDecoration(
                                                  shape: BoxShape.circle,
                                                  color: effectiveOpen
                                                      ? _kEdEmerald
                                                      : const Color(0xFFD4AF37),
                                                ),
                                              ),
                                              const SizedBox(width: 6),
                                              Text(
                                                effectiveBadge.toUpperCase(),
                                                style: alnText(9,
                                                    weight: FontWeight.w700,
                                                    color: Colors.white70,
                                                    spacing: 1.4),
                                              ),
                                            ],
                                          ),
                                        if (effectiveHeadline.isNotEmpty) ...[
                                          const SizedBox(height: 6),
                                          Text(
                                            effectiveHeadline.toUpperCase(),
                                            textAlign: TextAlign.center,
                                            style: alnText(15, weight: FontWeight.w900),
                                          ),
                                        ],
                                        if (_statusCtaLabelCtrl.text.trim().isNotEmpty) ...[
                                          const SizedBox(height: 10),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 16, vertical: 8),
                                            decoration: BoxDecoration(
                                              gradient: LinearGradient(
                                                colors: [accent, const Color(0xFFFDE68A)],
                                              ),
                                              borderRadius: BorderRadius.circular(999),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                const Icon(Icons.chat_bubble_outline_rounded,
                                                    size: 13, color: Colors.black87),
                                                const SizedBox(width: 6),
                                                Text(
                                                  _statusCtaLabelCtrl.text.trim(),
                                                  style: alnText(11,
                                                      weight: FontWeight.w800,
                                                      color: Colors.black87),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                        if (_statusRatingCtrl.text.trim().isNotEmpty ||
                                            _statusFollowersCtrl.text.trim().isNotEmpty) ...[
                                          const SizedBox(height: 10),
                                          Wrap(
                                            alignment: WrapAlignment.center,
                                            spacing: 12,
                                            children: [
                                              if (_statusRatingCtrl.text.trim().isNotEmpty)
                                                Row(
                                                  mainAxisSize: MainAxisSize.min,
                                                  children: [
                                                    const Icon(Icons.star_rounded,
                                                        size: 12, color: Color(0xFFF5C542)),
                                                    const SizedBox(width: 4),
                                                    Text(_statusRatingCtrl.text.trim(),
                                                        style: alnText(10, color: kAlnTextSec)),
                                                  ],
                                                ),
                                              if (_statusFollowersCtrl.text.trim().isNotEmpty)
                                                Row(
                                                  mainAxisSize: MainAxisSize.min,
                                                  children: [
                                                    const Icon(Icons.camera_alt_outlined,
                                                        size: 11, color: Color(0xFFD4AF37)),
                                                    const SizedBox(width: 4),
                                                    Text(_statusFollowersCtrl.text.trim(),
                                                        style: alnText(10, color: kAlnTextSec)),
                                                  ],
                                                ),
                                            ],
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ],
                              );
                            }),
                            if (_wifiSsidCtrl.text.trim().isNotEmpty) ...[
                              const SizedBox(height: 14),
                              Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.5),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 34,
                                      height: 34,
                                      decoration: BoxDecoration(
                                        color: accent.withValues(alpha: 0.2),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: const Center(child: Text('📶', style: TextStyle(fontSize: 16))),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text('WI-FI DA LOJA',
                                              style: alnText(8.5, weight: FontWeight.w700, color: kAlnTextSec)),
                                          Text(_wifiSsidCtrl.text.trim(),
                                              style: alnText(11.5, weight: FontWeight.w800)),
                                          if (_wifiPassCtrl.text.trim().isNotEmpty)
                                            Text('Senha: ${_wifiPassCtrl.text.trim()}',
                                                style: alnText(9.5, color: Colors.white70)),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                            const SizedBox(height: 18),
                            for (final b in enabledBlocks) ...[
                              _buildPreviewBlockCard(b, accent),
                              const SizedBox(height: 8),
                            ],
                            if (_galleryUrls.isNotEmpty) ...[
                              const SizedBox(height: 14),
                              Text('GALERIA & PORTFÓLIO',
                                  style: alnText(9, weight: FontWeight.w700, color: accent, spacing: 1.3)),
                              const SizedBox(height: 8),
                              SizedBox(
                                height: 90,
                                child: ListView.separated(
                                  scrollDirection: Axis.horizontal,
                                  itemCount: _galleryUrls.length,
                                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                                  itemBuilder: (_, idx) => ClipRRect(
                                    borderRadius: BorderRadius.circular(10),
                                    child: Image.network(
                                      _galleryUrls[idx],
                                      width: 90,
                                      height: 90,
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, _, _) => Container(
                                        width: 90,
                                        height: 90,
                                        color: accent.withValues(alpha: 0.14),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                            if (_catalogItems.isNotEmpty || _editorStep == 3) ...[
                              const SizedBox(height: 14),
                              if (_catalogEyebrowCtrl.text.trim().isNotEmpty)
                                Text(_catalogEyebrowCtrl.text.trim().toUpperCase(),
                                    style: alnText(9, weight: FontWeight.w700, color: accent, spacing: 1.3)),
                              Text(
                                _catalogTitleCtrl.text.trim().isEmpty
                                    ? 'NOSSOS SERVIÇOS'
                                    : _catalogTitleCtrl.text.trim().toUpperCase(),
                                style: alnText(13, weight: FontWeight.w900),
                              ),
                              const SizedBox(height: 8),
                              if (_catalogItems.isEmpty)
                                Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.04),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
                                  ),
                                  child: Text(
                                    'Adicione itens no Catálogo / Serviços para aparecerem aqui.',
                                    textAlign: TextAlign.center,
                                    style: alnText(10, color: kAlnTextSec),
                                  ),
                                )
                              else
                                SizedBox(
                                height: 142,
                                child: ListView.separated(
                                  scrollDirection: Axis.horizontal,
                                  itemCount: _catalogItems.length,
                                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                                  itemBuilder: (_, idx) {
                                    final item = _catalogItems[idx];
                                    return Container(
                                      width: 126,
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF12100E),
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
                                      ),
                                      clipBehavior: Clip.antiAlias,
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Expanded(
                                            child: Stack(
                                              fit: StackFit.expand,
                                              children: [
                                                if (item.imageUrl != null && item.imageUrl!.isNotEmpty)
                                                  Image.network(item.imageUrl!,
                                                      width: double.infinity, fit: BoxFit.cover,
                                                      errorBuilder: (_, _, _) => Container(color: accent.withValues(alpha: 0.14)))
                                                else
                                                  Container(
                                                    color: accent.withValues(alpha: 0.14),
                                                    child: Center(child: Icon(Icons.auto_awesome, color: accent, size: 20)),
                                                  ),
                                                Container(
                                                  decoration: const BoxDecoration(
                                                    gradient: LinearGradient(
                                                      begin: Alignment.topCenter,
                                                      end: Alignment.bottomCenter,
                                                      colors: [Colors.transparent, Color(0xFF12100E)],
                                                    ),
                                                  ),
                                                ),
                                                Positioned(
                                                  left: 8,
                                                  right: 8,
                                                  bottom: 6,
                                                  child: Text(
                                                    item.title.toUpperCase(),
                                                    style: alnText(9.5, weight: FontWeight.w900),
                                                    maxLines: 2,
                                                    overflow: TextOverflow.ellipsis,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          if (item.description != null && item.description!.isNotEmpty)
                                            Padding(
                                              padding: const EdgeInsets.fromLTRB(8, 2, 8, 8),
                                              child: Text(
                                                item.description!,
                                                style: alnText(8.5, color: kAlnTextSec),
                                                maxLines: 2,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                        ],
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ],
                            if (widget.site?.storyEnabled == true &&
                                (widget.site?.storyBody?.trim().isNotEmpty == true ||
                                    widget.site?.storyTitle?.trim().isNotEmpty == true)) ...[
                              const SizedBox(height: 16),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.04),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(color: accent.withValues(alpha: 0.3)),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      (widget.site?.storyEyebrow ?? 'CONHEÇA NOSSA HISTÓRIA').toUpperCase(),
                                      style: alnText(8.5, weight: FontWeight.w800, color: accent),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      widget.site?.storyTitle ?? 'Nossa História',
                                      style: alnText(12, weight: FontWeight.w900),
                                    ),
                                    if (widget.site?.storyImageUrl?.isNotEmpty == true) ...[
                                      const SizedBox(height: 8),
                                      ClipRRect(
                                        borderRadius: BorderRadius.circular(10),
                                        child: Image.network(
                                          widget.site!.storyImageUrl!,
                                          height: 90,
                                          width: double.infinity,
                                          fit: BoxFit.cover,
                                          errorBuilder: (_, _, _) => const SizedBox.shrink(),
                                        ),
                                      ),
                                    ],
                                    if (widget.site?.storyBody?.isNotEmpty == true) ...[
                                      const SizedBox(height: 8),
                                      Text(
                                        widget.site!.storyBody!,
                                        style: alnText(9.5, color: kAlnTextSec),
                                        maxLines: 4,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                    if (widget.site?.storyQuote?.isNotEmpty == true) ...[
                                      const SizedBox(height: 6),
                                      Text(
                                        '“${widget.site!.storyQuote!}”',
                                        style: alnText(9.5, weight: FontWeight.w700, color: accent)
                                            .copyWith(fontStyle: FontStyle.italic),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ],
                            if (_hoursRows.isNotEmpty || _editorStep == 3) ...[
                              const SizedBox(height: 16),
                              Text(
                                _hoursTitleCtrl.text.trim().isEmpty
                                    ? 'HORÁRIO DE ATENDIMENTO'
                                    : _hoursTitleCtrl.text.trim().toUpperCase(),
                                textAlign: TextAlign.center,
                                style: alnText(12.5, weight: FontWeight.w900),
                              ),
                              const SizedBox(height: 8),
                              Container(
                                decoration: BoxDecoration(
                                  color: const Color(0xFF0E0D0B),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
                                ),
                                child: _hoursRows.isEmpty
                                    ? Padding(
                                        padding: const EdgeInsets.all(12),
                                        child: Text(
                                          'Preencha os horários ao lado para exibir esta seção.',
                                          textAlign: TextAlign.center,
                                          style: alnText(10, color: kAlnTextSec),
                                        ),
                                      )
                                    : Column(
                                  children: [
                                    for (final row in _hoursRows)
                                      Padding(
                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                        child: Row(
                                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                          children: [
                                            Text(row.day, style: alnText(10, color: kAlnTextSec)),
                                            Text(row.time, style: alnText(10, weight: FontWeight.w700)),
                                          ],
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ],
                            if (_testimonials.isNotEmpty) ...[
                              const SizedBox(height: 16),
                              Text(
                                _testiTitleCtrl.text.trim().isEmpty
                                    ? 'O QUE DIZEM NO GOOGLE'
                                    : _testiTitleCtrl.text.trim().toUpperCase(),
                                style: alnText(12.5, weight: FontWeight.w900),
                              ),
                              const SizedBox(height: 8),
                              for (final t in _testimonials.take(2))
                                Container(
                                  margin: const EdgeInsets.only(bottom: 6),
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF100E0C),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text('❞  ${t.quote}', style: alnText(10, color: Colors.white70)),
                                      const SizedBox(height: 4),
                                      Text('${t.author} · ${t.source ?? 'Google'}',
                                          style: alnText(9.5, weight: FontWeight.w700, color: accent)),
                                    ],
                                  ),
                                ),
                            ],
                            if (_finalCtaTitleCtrl.text.trim().isNotEmpty) ...[
                              const SizedBox(height: 16),
                              Text(
                                _finalCtaTitleCtrl.text.trim().toUpperCase(),
                                textAlign: TextAlign.center,
                                style: alnText(14, weight: FontWeight.w900, color: accent),
                              ),
                              if (_finalCtaSubCtrl.text.trim().isNotEmpty) ...[
                                const SizedBox(height: 4),
                                Text(_finalCtaSubCtrl.text.trim(),
                                    textAlign: TextAlign.center,
                                    style: alnText(10, color: kAlnTextSec)),
                              ],
                            ],
                            if (_mapAddressCtrl.text.trim().isNotEmpty ||
                                _mapEmbedCtrl.text.trim().isNotEmpty) ...[
                              const SizedBox(height: 12),
                              Container(
                                height: 68,
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.06),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
                                ),
                                child: Center(
                                  child: Text(
                                    '📍 Google Maps · ${_mapAddressCtrl.text.trim().isNotEmpty ? _mapAddressCtrl.text.trim() : 'Mapa incorporado'}',
                                    style: alnText(10, color: _kEdCyan),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ),
                            ],
                            if (_orderBuilderEnabled && _orderBuilderItems.isNotEmpty) ...[
                              const SizedBox(height: 16),
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF0E0D0B),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      _orderEyebrowCtrl.text.trim().toUpperCase(),
                                      style: alnText(8.5, weight: FontWeight.w800, color: accent),
                                    ),
                                    Text(
                                      _orderTitleCtrl.text.trim().toUpperCase(),
                                      style: alnText(13, weight: FontWeight.w900),
                                    ),
                                    const SizedBox(height: 8),
                                    for (final item in _orderBuilderItems.take(3))
                                      Padding(
                                        padding: const EdgeInsets.symmetric(vertical: 4),
                                        child: Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                '${item.name}${item.price != null ? ' · ${item.price}' : ''}',
                                                style: alnText(10.5, weight: FontWeight.w600),
                                              ),
                                            ),
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                              decoration: BoxDecoration(
                                                color: accent,
                                                borderRadius: BorderRadius.circular(99),
                                              ),
                                              child: Text('+ 0 -',
                                                  style: alnText(9.5, weight: FontWeight.w800, color: Colors.black)),
                                            ),
                                          ],
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ],
                            if (_paymentMethods.isNotEmpty) ...[
                              const SizedBox(height: 12),
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF0E0D0B),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('FORMAS DE PAGAMENTO',
                                        style: alnText(9, weight: FontWeight.w800, color: accent, spacing: 1.2)),
                                    const SizedBox(height: 8),
                                    Wrap(
                                      spacing: 6,
                                      runSpacing: 6,
                                      children: [
                                        for (final m in _paymentMethods)
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                                            decoration: BoxDecoration(
                                              color: Colors.white.withValues(alpha: 0.08),
                                              borderRadius: BorderRadius.circular(99),
                                            ),
                                            child: Text(m, style: alnText(9.5, weight: FontWeight.w600)),
                                          ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ],
                            const SizedBox(height: 14),
                            Text(
                              _footerCopyrightCtrl.text.trim().isNotEmpty
                                  ? _footerCopyrightCtrl.text.trim()
                                  : 'Feito com BioFlow · Plaquinhas NFC',
                              textAlign: TextAlign.center,
                              style: alnText(10, color: kAlnTextSec),
                            ),
                          ],
                        ),
                      ),
                          if (_floatingWaCtrl.text.trim().isNotEmpty)
                            Positioned(
                              right: 14,
                              bottom: 14,
                              child: Container(
                                width: 42,
                                height: 42,
                                decoration: BoxDecoration(
                                  color: const Color(0xFF25D366),
                                  shape: BoxShape.circle,
                                  boxShadow: [
                                    BoxShadow(
                                      color: const Color(0xFF25D366).withValues(alpha: 0.4),
                                      blurRadius: 12,
                                    ),
                                  ],
                                ),
                                child: const Icon(Icons.chat_rounded, color: Colors.white, size: 22),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPreviewBlockCard(BioBlock b, Color accent) {
    final isFeatured = b.type == 'whatsapp' ||
        b.type == 'instagram' ||
        b.type == 'google_review' ||
        (b.imageUrl != null && b.imageUrl!.isNotEmpty);

    if (isFeatured) {
      final tileColors = switch (b.type) {
        'whatsapp' => const [Color(0xFF059669), Color(0xFF25D366)],
        'instagram' => const [Color(0xFF833AB4), Color(0xFFFD1D1D), Color(0xFFFCAF45)],
        _ => const [Color(0xFF1D4ED8), Color(0xFF059669)],
      };
      final tileIcon = switch (b.type) {
        'whatsapp' => Icons.chat_rounded,
        'instagram' => Icons.camera_alt_rounded,
        _ => Icons.location_on_rounded,
      };
      return Container(
        height: 58,
        decoration: BoxDecoration(
          color: const Color(0xFF100E0C),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
        ),
        clipBehavior: Clip.antiAlias,
        child: Row(
          children: [
            Container(
              width: 58,
              height: double.infinity,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: tileColors,
                ),
              ),
              child: (b.imageUrl != null && b.imageUrl!.isNotEmpty)
                  ? Image.network(
                      b.imageUrl!,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => Icon(tileIcon, color: Colors.white, size: 26),
                    )
                  : Icon(tileIcon, color: Colors.white, size: 26),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(b.title,
                      style: alnText(12, weight: FontWeight.w700),
                      overflow: TextOverflow.ellipsis),
                  if (b.subtitle != null && b.subtitle!.isNotEmpty)
                    Text(b.subtitle!,
                        style: alnText(10, color: kAlnTextSec),
                        overflow: TextOverflow.ellipsis),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Text('→', style: alnText(12, weight: FontWeight.w700, color: accent)),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
      ),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(9),
            ),
            alignment: Alignment.center,
            child: Text(_emojiForType(b.type), style: const TextStyle(fontSize: 15)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(b.title,
                    style: alnText(12, weight: FontWeight.w700),
                    overflow: TextOverflow.ellipsis),
                if (b.subtitle != null && b.subtitle!.isNotEmpty)
                  Text(b.subtitle!,
                      style: alnText(10, color: kAlnTextSec),
                      overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
          Text(
            (b.type == 'pix' || b.type == 'wifi') ? 'Copiar' : '→',
            style: alnText(10.5, weight: FontWeight.w700, color: accent),
          ),
        ],
      ),
    );
  }

  String _emojiForType(String type) => switch (type) {
        'whatsapp' => '💬',
        'pix' => '💠',
        'google_review' => '⭐',
        'vcard' => '👤',
        'wifi' => '📶',
        'maps' => '📍',
        'instagram' => '📸',
        'video' => '🎬',
        'email' => '✉️',
        _ => '🔗',
      };

  Future<void> _pickAndUploadCatalogImage(int index) async {
    final file = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 90);
    if (file == null) return;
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
      final cur = _catalogItems[index];
      setState(() {
        _catalogItems[index] = BioCatalogItem(
          title: cur.title,
          description: cur.description,
          price: cur.price,
          imageUrl: url,
        );
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erro ao enviar imagem: $e'), backgroundColor: Colors.redAccent),
      );
    }
  }

  Future<void> _openCatalogItemDialog({BioCatalogItem? existing, int? index}) async {
    final titleCtrl = TextEditingController(text: existing?.title ?? '');
    final descCtrl = TextEditingController(text: existing?.description ?? '');
    final priceCtrl = TextEditingController(text: existing?.price ?? '');
    final imgCtrl = TextEditingController(text: existing?.imageUrl ?? '');
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          backgroundColor: kAlnSurfaceAlt,
          title: Text(
            existing == null ? 'Adicionar Serviço / Item' : 'Editar Serviço / Item',
            style: alnText(15, weight: FontWeight.w800),
          ),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: titleCtrl, style: alnText(13), decoration: _deco('Nome (ex: Fade Americano) *')),
                const SizedBox(height: 8),
                TextField(
                  controller: descCtrl,
                  maxLines: 2,
                  style: alnText(13),
                  decoration: _deco('Descrição curta (ex: Skin fade nas laterais com textura leve...)'),
                ),
                const SizedBox(height: 8),
                TextField(controller: priceCtrl, style: alnText(13), decoration: _deco('Preço / Detalhe (opcional)')),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(controller: imgCtrl, style: alnText(13), decoration: _deco('URL da Foto')),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton.icon(
                      onPressed: () async {
                        final file = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 90);
                        if (file == null) return;
                        final bytes = await file.readAsBytes();
                        final prefs = await SharedPreferences.getInstance();
                        final token = prefs.getString('auth_jwt_token') ?? '';
                        final url = await ref.read(authServiceProvider).uploadFile(
                              token: token,
                              fileBytes: bytes,
                              filename: file.name,
                            );
                        setS(() => imgCtrl.text = url);
                      },
                      style: ElevatedButton.styleFrom(backgroundColor: _kEdCyan, foregroundColor: Colors.black),
                      icon: const Icon(Icons.cloud_upload_rounded, size: 16),
                      label: const Text('Enviar'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: _kEdPurple),
              onPressed: () {
                if (titleCtrl.text.trim().isEmpty) return;
                final item = BioCatalogItem(
                  title: titleCtrl.text.trim(),
                  description: descCtrl.text.trim().isEmpty ? null : descCtrl.text.trim(),
                  price: priceCtrl.text.trim().isEmpty ? null : priceCtrl.text.trim(),
                  imageUrl: imgCtrl.text.trim().isEmpty ? null : imgCtrl.text.trim(),
                );
                setState(() {
                  if (index != null) {
                    _catalogItems[index] = item;
                  } else {
                    _catalogItems.add(item);
                  }
                });
                _scheduleAutoSave();
                Navigator.pop(ctx);
              },
              child: Text(existing == null ? 'Adicionar' : 'Salvar'),
            ),
          ],
        ),
      ),
    );
    titleCtrl.dispose();
    descCtrl.dispose();
    priceCtrl.dispose();
    imgCtrl.dispose();
  }

  Future<void> _openHourDialog() async {
    final dayCtrl = TextEditingController();
    final timeCtrl = TextEditingController(text: '08:30 – 18:30');
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kAlnSurfaceAlt,
        title: Text('Adicionar Horário', style: alnText(15, weight: FontWeight.w800)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: dayCtrl, style: alnText(13), decoration: _deco('Dia (ex: Domingo) *')),
            const SizedBox(height: 8),
            TextField(controller: timeCtrl, style: alnText(13), decoration: _deco('Horário (ex: 08:30 – 18:30) *')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: _kEdPurple),
            onPressed: () {
              if (dayCtrl.text.trim().isEmpty || timeCtrl.text.trim().isEmpty) return;
              setState(() => _hoursRows.add(BioHourItem(day: dayCtrl.text.trim(), time: timeCtrl.text.trim())));
              _scheduleAutoSave();
              Navigator.pop(ctx);
            },
            child: const Text('Adicionar'),
          ),
        ],
      ),
    );
    dayCtrl.dispose();
    timeCtrl.dispose();
  }

  Future<void> _openTestimonialDialog() async {
    final authorCtrl = TextEditingController();
    final sourceCtrl = TextEditingController(text: 'Avaliação no Google');
    final quoteCtrl = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kAlnSurfaceAlt,
        title: Text('Adicionar Depoimento', style: alnText(15, weight: FontWeight.w800)),
        content: SizedBox(
          width: 400,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: authorCtrl, style: alnText(13), decoration: _deco('Nome do cliente *')),
              const SizedBox(height: 8),
              TextField(controller: sourceCtrl, style: alnText(13), decoration: _deco('Origem (ex: Avaliação no Google)')),
              const SizedBox(height: 8),
              TextField(controller: quoteCtrl, maxLines: 3, style: alnText(13), decoration: _deco('Depoimento *')),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: _kEdPurple),
            onPressed: () {
              if (authorCtrl.text.trim().isEmpty || quoteCtrl.text.trim().isEmpty) return;
              setState(() => _testimonials.add(BioTestimonialItem(
                    author: authorCtrl.text.trim(),
                    source: sourceCtrl.text.trim().isEmpty ? null : sourceCtrl.text.trim(),
                    quote: quoteCtrl.text.trim(),
                  )));
              _scheduleAutoSave();
              Navigator.pop(ctx);
            },
            child: const Text('Adicionar'),
          ),
        ],
      ),
    );
    authorCtrl.dispose();
    sourceCtrl.dispose();
    quoteCtrl.dispose();
  }

  Future<void> _openOrderItemDialog() async {
    final catCtrl = TextEditingController(
      text: _orderBuilderMode == 'booking' ? 'Cortes' : 'Cardápio',
    );
    final nameCtrl = TextEditingController();
    final priceCtrl = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kAlnSurfaceAlt,
        title: Text(
          _orderBuilderMode == 'booking' ? 'Adicionar Serviço (Agendamento)' : 'Adicionar Item ao Pedido',
          style: alnText(15, weight: FontWeight.w800),
        ),
        content: SizedBox(
          width: 400,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: catCtrl,
                style: alnText(13),
                decoration: _deco(_orderBuilderMode == 'booking'
                    ? 'Categoria (ex: Cortes, Barba, Combos) *'
                    : 'Categoria (ex: Salgateria, Boleria, Açaiteria) *'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: nameCtrl,
                style: alnText(13),
                decoration: _deco(_orderBuilderMode == 'booking'
                    ? 'Serviço (ex: Corte Masculino) *'
                    : 'Nome do item (ex: Coxinha) *'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: priceCtrl,
                style: alnText(13),
                decoration: _deco('Preço (ex: R\$ 6,00)'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: _kEdPurple),
            onPressed: () {
              if (nameCtrl.text.trim().isEmpty) return;
              setState(() {
                _orderBuilderItems.add(BioOrderItem(
                  category: catCtrl.text.trim().isEmpty ? 'Geral' : catCtrl.text.trim(),
                  name: nameCtrl.text.trim(),
                  price: priceCtrl.text.trim().isEmpty ? null : priceCtrl.text.trim(),
                ));
              });
              _scheduleAutoSave();
              Navigator.pop(ctx);
            },
            child: const Text('Adicionar'),
          ),
        ],
      ),
    );
    catCtrl.dispose();
    nameCtrl.dispose();
    priceCtrl.dispose();
  }

  Future<void> _pickAndUploadBlockImage(int index) async {
    final picker = ImagePicker();
    final file = await picker.pickImage(source: ImageSource.gallery, imageQuality: 90);
    if (file == null) return;

    setState(() => _uploadingBlockIndex = index);
    try {
      final bytes = await file.readAsBytes();
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_jwt_token') ?? '';

      final uploadedUrl = await ref.read(authServiceProvider).uploadFile(
            token: token,
            fileBytes: bytes,
            filename: file.name,
          );

      if (!mounted) return;
      setState(() {
        _blocks[index] = _blocks[index].copyWith(imageUrl: uploadedUrl);
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Imagem do bloco enviada!'),
          backgroundColor: _kEdEmerald,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Erro ao enviar imagem: $e'),
          backgroundColor: Colors.redAccent,
        ),
      );
    } finally {
      if (mounted) setState(() => _uploadingBlockIndex = null);
    }
  }

  Future<void> _pickAndUploadVideo() async {
    final picker = ImagePicker();
    final file = await picker.pickVideo(source: ImageSource.gallery);
    if (file == null) return;

    setState(() => _uploadingVideo = true);
    try {
      final bytes = await file.readAsBytes();
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_jwt_token') ?? '';

      final uploadedUrl = await ref.read(authServiceProvider).uploadFile(
            token: token,
            fileBytes: bytes,
            filename: file.name,
          );

      if (!mounted) return;
      setState(() {
        _heroVideoCtrl.text = uploadedUrl;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Vídeo de fundo enviado com sucesso!'),
          backgroundColor: _kEdEmerald,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Erro ao enviar vídeo: $e'),
          backgroundColor: Colors.redAccent,
        ),
      );
    } finally {
      if (mounted) setState(() => _uploadingVideo = false);
    }
  }

  Widget _buildVideoPickerRow() {
    final videoUrl = _heroVideoCtrl.text.trim();
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: kAlnSurfaceAlt,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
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
                  borderRadius: BorderRadius.circular(10),
                  color: _kEdPurple.withValues(alpha: 0.16),
                ),
                child: const Icon(Icons.movie_creation_outlined, color: _kEdPurple),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: _heroVideoCtrl,
                  style: alnText(12.5),
                  decoration: InputDecoration(
                    labelText: 'Vídeo de Fundo (.mp4 opcional)',
                    labelStyle: alnText(11.5, color: kAlnTextSec),
                    border: InputBorder.none,
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              if (videoUrl.isNotEmpty)
                IconButton(
                  tooltip: 'Remover vídeo',
                  onPressed: () => setState(() => _heroVideoCtrl.clear()),
                  icon: const Icon(Icons.close_rounded, size: 18, color: Colors.redAccent),
                ),
              ElevatedButton.icon(
                onPressed: _uploadingVideo ? null : _pickAndUploadVideo,
                style: ElevatedButton.styleFrom(
                  backgroundColor: _kEdPurple,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                icon: _uploadingVideo
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : const Icon(Icons.video_call_rounded, size: 16),
                label: Text(
                  _uploadingVideo ? 'Enviando...' : 'Enviar Vídeo',
                  style: alnText(12, weight: FontWeight.w700),
                ),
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
                label: Text('🎬 Somente na Hero', style: alnText(11.5, weight: FontWeight.w600)),
                backgroundColor: kAlnSurface,
                selectedColor: _kEdPurple.withValues(alpha: 0.22),
              ),
              ChoiceChip(
                selected: _heroVideoScope == 'full',
                onSelected: (_) {
                  setState(() => _heroVideoScope = 'full');
                  _scheduleAutoSave();
                },
                label: Text('🌌 Todo o fundo da página', style: alnText(11.5, weight: FontWeight.w600)),
                backgroundColor: kAlnSurface,
                selectedColor: _kEdCyan.withValues(alpha: 0.22),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _pickAndUploadLogo() async {
    final picker = ImagePicker();
    final file = await picker.pickImage(source: ImageSource.gallery, imageQuality: 90);
    if (file == null) return;

    setState(() => _uploadingLogo = true);
    try {
      final bytes = await file.readAsBytes();
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_jwt_token') ?? '';

      final uploadedUrl = await ref.read(authServiceProvider).uploadFile(
            token: token,
            fileBytes: bytes,
            filename: file.name,
          );

      if (!mounted) return;
      setState(() {
        _avatarCtrl.text = uploadedUrl;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Logo da empresa enviada com sucesso!'),
          backgroundColor: _kEdEmerald,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Erro ao enviar logo: $e'),
          backgroundColor: Colors.redAccent,
        ),
      );
    } finally {
      if (mounted) setState(() => _uploadingLogo = false);
    }
  }

  Widget _buildLogoPickerRow() {
    final logoUrl = _avatarCtrl.text.trim();
    final accent = _parseHex(_accentHex, _kEdPurple);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: kAlnSurfaceAlt,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
      ),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: accent.withValues(alpha: 0.16),
              border: Border.all(color: accent, width: 1.5),
            ),
            clipBehavior: Clip.antiAlias,
            child: logoUrl.isNotEmpty
                ? Image.network(
                    logoUrl,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => const Icon(Icons.business_rounded, color: Colors.white70),
                  )
                : const Icon(Icons.business_rounded, color: Colors.white70),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: TextField(
              controller: _avatarCtrl,
              style: alnText(12.5),
              decoration: InputDecoration(
                labelText: 'Logo da Empresa (envie ou cole a URL)',
                labelStyle: alnText(11.5, color: kAlnTextSec),
                border: InputBorder.none,
                isDense: true,
              ),
            ),
          ),
          const SizedBox(width: 8),
          if (logoUrl.isNotEmpty)
            IconButton(
              tooltip: 'Remover logo',
              onPressed: () => setState(() => _avatarCtrl.clear()),
              icon: const Icon(Icons.close_rounded, size: 18, color: Colors.redAccent),
            ),
          ElevatedButton.icon(
            onPressed: _uploadingLogo ? null : _pickAndUploadLogo,
            style: ElevatedButton.styleFrom(
              backgroundColor: _kEdCyan,
              foregroundColor: Colors.black,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            icon: _uploadingLogo
                ? const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black),
                  )
                : const Icon(Icons.cloud_upload_rounded, size: 16),
            label: Text(
              _uploadingLogo ? 'Enviando...' : 'Enviar Logo',
              style: alnText(12, weight: FontWeight.w800, color: Colors.black),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionBox(String title, Widget child) {
    return Material(
      color: kAlnSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: kAlnBorder),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: alnText(14, weight: FontWeight.w800)),
            const SizedBox(height: 12),
            child,
          ],
        ),
      ),
    );
  }
}

InputDecoration _deco(String label) {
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
