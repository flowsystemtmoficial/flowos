import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

const String kBioFlowApiBase = 'https://api.fgaos.com.br';
const String kBioFlowPublicBase = 'https://sites.fgaos.com.br';

class BioBlock {
  final String id;
  final String type;
  final String title;
  final String? subtitle;
  final String? value;
  final String? url;
  final String? imageUrl;
  final bool enabled;

  const BioBlock({
    required this.id,
    required this.type,
    required this.title,
    this.subtitle,
    this.value,
    this.url,
    this.imageUrl,
    this.enabled = true,
  });

  factory BioBlock.fromJson(Map<String, dynamic> j) => BioBlock(
        id: (j['id'] ?? '').toString(),
        type: (j['type'] ?? 'link').toString(),
        title: (j['title'] ?? '').toString(),
        subtitle: j['subtitle']?.toString(),
        value: j['value']?.toString(),
        url: j['url']?.toString(),
        imageUrl: j['imageUrl']?.toString(),
        enabled: j['enabled'] != false,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type,
        'title': title,
        if (subtitle != null && subtitle!.isNotEmpty) 'subtitle': subtitle,
        if (value != null && value!.isNotEmpty) 'value': value,
        if (url != null && url!.isNotEmpty) 'url': url,
        if (imageUrl != null && imageUrl!.isNotEmpty) 'imageUrl': imageUrl,
        'enabled': enabled,
      };

  BioBlock copyWith({
    String? type,
    String? title,
    String? subtitle,
    String? value,
    String? url,
    String? imageUrl,
    bool? enabled,
  }) =>
      BioBlock(
        id: id,
        type: type ?? this.type,
        title: title ?? this.title,
        subtitle: subtitle ?? this.subtitle,
        value: value ?? this.value,
        url: url ?? this.url,
        imageUrl: imageUrl ?? this.imageUrl,
        enabled: enabled ?? this.enabled,
      );
}

class BioCatalogItem {
  final String title;
  final String? description;
  final String? price;
  final String? imageUrl;

  const BioCatalogItem({
    required this.title,
    this.description,
    this.price,
    this.imageUrl,
  });

  factory BioCatalogItem.fromJson(Map<String, dynamic> j) => BioCatalogItem(
        title: (j['title'] ?? '').toString(),
        description: j['description']?.toString(),
        price: j['price']?.toString(),
        imageUrl: j['imageUrl']?.toString(),
      );

  Map<String, dynamic> toJson() => {
        'title': title,
        if (description != null && description!.isNotEmpty) 'description': description,
        if (price != null && price!.isNotEmpty) 'price': price,
        if (imageUrl != null && imageUrl!.isNotEmpty) 'imageUrl': imageUrl,
      };
}

class BioHourItem {
  final String day;
  final String time;

  const BioHourItem({required this.day, required this.time});

  factory BioHourItem.fromJson(Map<String, dynamic> j) => BioHourItem(
        day: (j['day'] ?? '').toString(),
        time: (j['time'] ?? '').toString(),
      );

  Map<String, dynamic> toJson() => {'day': day, 'time': time};
}

class BioStoryMilestone {
  final String year;
  final String title;

  const BioStoryMilestone({required this.year, required this.title});

  factory BioStoryMilestone.fromJson(Map<String, dynamic> j) => BioStoryMilestone(
        year: (j['year'] ?? '').toString(),
        title: (j['title'] ?? '').toString(),
      );

  Map<String, dynamic> toJson() => {'year': year, 'title': title};
}

class BioTestimonialItem {
  final String author;
  final String? source;
  final String quote;

  const BioTestimonialItem({
    required this.author,
    this.source,
    required this.quote,
  });

  factory BioTestimonialItem.fromJson(Map<String, dynamic> j) => BioTestimonialItem(
        author: (j['author'] ?? '').toString(),
        source: j['source']?.toString(),
        quote: (j['quote'] ?? '').toString(),
      );

  Map<String, dynamic> toJson() => {
        'author': author,
        if (source != null && source!.isNotEmpty) 'source': source,
        'quote': quote,
      };
}

class BioOrderItem {
  final String category;
  final String name;
  final String? price;

  const BioOrderItem({
    required this.category,
    required this.name,
    this.price,
  });

  factory BioOrderItem.fromJson(Map<String, dynamic> j) => BioOrderItem(
        category: (j['category'] ?? 'Geral').toString(),
        name: (j['name'] ?? '').toString(),
        price: j['price']?.toString(),
      );

  Map<String, dynamic> toJson() => {
        'category': category,
        'name': name,
        if (price != null && price!.isNotEmpty) 'price': price,
      };
}

class BioSite {
  final String id;
  final String ownerEmail;
  final String slug;
  final String title;
  final String? subtitle;
  final String? bio;
  final String? avatarUrl;
  final String template;
  final String accentHex;
  final String bgHex;
  final String titleColor;
  final String fontFamily;
  final String buttonStyle;
  final bool showVcard;
  final String? wifiSsid;
  final String? wifiPassword;
  final String wifiSecurity;
  final List<String> galleryUrls;
  final String? heroVideoUrl;
  final String heroVideoScope;
  final String? ctaPrimaryLabel;
  final String? ctaPrimaryUrl;
  final String? ctaSecondaryLabel;
  final String? ctaSecondaryUrl;
  final String? floatingWhatsapp;
  final bool statusOpen;
  final String? statusBadge;
  final String? statusHeadline;
  final String? statusCtaLabel;
  final String? statusCtaUrl;
  final String? statusRating;
  final String? statusFollowers;
  final String? catalogEyebrow;
  final String? catalogTitle;
  final String? catalogDescription;
  final List<BioCatalogItem> catalogItems;
  final String? hoursEyebrow;
  final String? hoursTitle;
  final List<BioHourItem> hoursRows;
  final String? testimonialsEyebrow;
  final String? testimonialsTitle;
  final List<BioTestimonialItem> testimonials;
  final String? finalCtaTitle;
  final String? finalCtaSubtitle;
  final String? mapAddress;
  final String? mapEmbedUrl;
  final String? footerCopyright;
  final bool orderBuilderEnabled;
  final String orderBuilderMode;
  final String? orderBuilderEyebrow;
  final String? orderBuilderTitle;
  final String? orderBuilderSubtitle;
  final List<BioOrderItem> orderBuilderItems;
  final List<String> paymentMethods;
  final bool storyEnabled;
  final String? storyEyebrow;
  final String? storyTitle;
  final String? storyBody;
  final String? storyImageUrl;
  final String? storyFoundingYear;
  final String? storyFounderName;
  final String? storyQuote;
  final List<BioStoryMilestone> storyMilestones;
  final bool isShowcaseModel;
  final List<BioBlock> blocks;
  final bool directMode;
  final String? directUrl;
  final bool active;
  final int viewsCount;
  final int clicksCount;

  const BioSite({
    required this.id,
    required this.ownerEmail,
    required this.slug,
    required this.title,
    this.subtitle,
    this.bio,
    this.avatarUrl,
    this.template = 'comercio',
    this.accentHex = '#8B5CF6',
    this.bgHex = '#0B0D13',
    this.titleColor = '#FFFFFF',
    this.fontFamily = 'sans',
    this.buttonStyle = 'pill',
    this.showVcard = false,
    this.wifiSsid,
    this.wifiPassword,
    this.wifiSecurity = 'WPA',
    this.galleryUrls = const [],
    this.heroVideoUrl,
    this.heroVideoScope = 'hero',
    this.ctaPrimaryLabel,
    this.ctaPrimaryUrl,
    this.ctaSecondaryLabel,
    this.ctaSecondaryUrl,
    this.floatingWhatsapp,
    this.statusOpen = false,
    this.statusBadge,
    this.statusHeadline,
    this.statusCtaLabel,
    this.statusCtaUrl,
    this.statusRating,
    this.statusFollowers,
    this.catalogEyebrow,
    this.catalogTitle,
    this.catalogDescription,
    this.catalogItems = const [],
    this.hoursEyebrow,
    this.hoursTitle,
    this.hoursRows = const [],
    this.testimonialsEyebrow,
    this.testimonialsTitle,
    this.testimonials = const [],
    this.finalCtaTitle,
    this.finalCtaSubtitle,
    this.mapAddress,
    this.mapEmbedUrl,
    this.footerCopyright,
    this.orderBuilderEnabled = false,
    this.orderBuilderMode = 'order',
    this.orderBuilderEyebrow,
    this.orderBuilderTitle,
    this.orderBuilderSubtitle,
    this.orderBuilderItems = const [],
    this.paymentMethods = const [],
    this.storyEnabled = false,
    this.storyEyebrow,
    this.storyTitle,
    this.storyBody,
    this.storyImageUrl,
    this.storyFoundingYear,
    this.storyFounderName,
    this.storyQuote,
    this.storyMilestones = const [],
    this.isShowcaseModel = false,
    this.blocks = const [],
    this.directMode = false,
    this.directUrl,
    this.active = true,
    this.viewsCount = 0,
    this.clicksCount = 0,
  });

  String get publicUrl => '$kBioFlowPublicBase/bio/$slug';

  factory BioSite.fromJson(Map<String, dynamic> j) {
    final theme = j['theme_json'] is Map
        ? Map<String, dynamic>.from(j['theme_json'] as Map)
        : <String, dynamic>{};
    final rawBlocks = j['blocks_json'] is List ? j['blocks_json'] as List : const [];
    return BioSite(
      id: (j['id'] ?? '').toString(),
      ownerEmail: (j['owner_email'] ?? '').toString(),
      slug: (j['slug'] ?? '').toString(),
      title: (j['title'] ?? '').toString(),
      subtitle: j['subtitle']?.toString(),
      bio: j['bio']?.toString(),
      avatarUrl: j['avatar_url']?.toString(),
      template: (j['template'] ?? 'comercio').toString(),
      accentHex: (theme['accent'] ?? '#8B5CF6').toString(),
      bgHex: (theme['bg'] ?? '#0B0D13').toString(),
      titleColor: (theme['titleColor'] ?? '#FFFFFF').toString(),
      fontFamily: (theme['fontFamily'] ?? 'sans').toString(),
      buttonStyle: (theme['buttonStyle'] ?? 'pill').toString(),
      showVcard: theme['showVcard'] == true,
      wifiSsid: theme['wifiSsid']?.toString(),
      wifiPassword: theme['wifiPassword']?.toString(),
      wifiSecurity: (theme['wifiSecurity'] ?? 'WPA').toString(),
      galleryUrls: (theme['galleryUrls'] as List? ?? const [])
          .map((e) => e.toString())
          .where((e) => e.trim().isNotEmpty)
          .toList(),
      heroVideoUrl: theme['heroVideoUrl']?.toString(),
      heroVideoScope: (theme['heroVideoScope'] ?? 'hero').toString(),
      ctaPrimaryLabel: theme['ctaPrimaryLabel']?.toString(),
      ctaPrimaryUrl: theme['ctaPrimaryUrl']?.toString(),
      ctaSecondaryLabel: theme['ctaSecondaryLabel']?.toString(),
      ctaSecondaryUrl: theme['ctaSecondaryUrl']?.toString(),
      floatingWhatsapp: theme['floatingWhatsapp']?.toString(),
      statusOpen: theme['statusOpen'] == true,
      statusBadge: theme['statusBadge']?.toString(),
      statusHeadline: theme['statusHeadline']?.toString(),
      statusCtaLabel: theme['statusCtaLabel']?.toString(),
      statusCtaUrl: theme['statusCtaUrl']?.toString(),
      statusRating: theme['statusRating']?.toString(),
      statusFollowers: theme['statusFollowers']?.toString(),
      catalogEyebrow: theme['catalogEyebrow']?.toString(),
      catalogTitle: theme['catalogTitle']?.toString(),
      catalogDescription: theme['catalogDescription']?.toString(),
      catalogItems: (theme['catalogItems'] as List? ?? const [])
          .whereType<Map>()
          .map((e) => BioCatalogItem.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      hoursEyebrow: theme['hoursEyebrow']?.toString(),
      hoursTitle: theme['hoursTitle']?.toString(),
      hoursRows: (theme['hoursRows'] as List? ?? const [])
          .whereType<Map>()
          .map((e) => BioHourItem.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      testimonialsEyebrow: theme['testimonialsEyebrow']?.toString(),
      testimonialsTitle: theme['testimonialsTitle']?.toString(),
      testimonials: (theme['testimonials'] as List? ?? const [])
          .whereType<Map>()
          .map((e) => BioTestimonialItem.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      finalCtaTitle: theme['finalCtaTitle']?.toString(),
      finalCtaSubtitle: theme['finalCtaSubtitle']?.toString(),
      mapAddress: theme['mapAddress']?.toString(),
      mapEmbedUrl: theme['mapEmbedUrl']?.toString(),
      footerCopyright: theme['footerCopyright']?.toString(),
      orderBuilderEnabled: theme['orderBuilderEnabled'] == true,
      orderBuilderMode: (theme['orderBuilderMode'] ?? 'order').toString(),
      orderBuilderEyebrow: theme['orderBuilderEyebrow']?.toString(),
      orderBuilderTitle: theme['orderBuilderTitle']?.toString(),
      orderBuilderSubtitle: theme['orderBuilderSubtitle']?.toString(),
      orderBuilderItems: (theme['orderBuilderItems'] as List? ?? const [])
          .whereType<Map>()
          .map((e) => BioOrderItem.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      paymentMethods: (theme['paymentMethods'] as List? ?? const [])
          .map((e) => e.toString())
          .where((e) => e.trim().isNotEmpty)
          .toList(),
      storyEnabled: theme['storyEnabled'] == true,
      storyEyebrow: theme['storyEyebrow']?.toString(),
      storyTitle: theme['storyTitle']?.toString(),
      storyBody: theme['storyBody']?.toString(),
      storyImageUrl: theme['storyImageUrl']?.toString(),
      storyFoundingYear: theme['storyFoundingYear']?.toString(),
      storyFounderName: theme['storyFounderName']?.toString(),
      storyQuote: theme['storyQuote']?.toString(),
      storyMilestones: (theme['storyMilestones'] as List? ?? const [])
          .whereType<Map>()
          .map((e) => BioStoryMilestone.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      isShowcaseModel: theme['isShowcaseModel'] == true,
      blocks: rawBlocks
          .whereType<Map>()
          .map((e) => BioBlock.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      directMode: j['direct_mode'] == true,
      directUrl: j['direct_url']?.toString(),
      active: j['active'] != false,
      viewsCount: (j['views_count'] as num?)?.toInt() ?? 0,
      clicksCount: (j['clicks_count'] as num?)?.toInt() ?? 0,
    );
  }
}

class BioTag {
  final String id;
  final String code;
  final String? label;
  final String? ownerEmail;
  final String? siteId;
  final String? siteSlug;
  final String? siteTitle;
  final String status;
  final int tapCount;
  final String? lastTapAt;

  const BioTag({
    required this.id,
    required this.code,
    this.label,
    this.ownerEmail,
    this.siteId,
    this.siteSlug,
    this.siteTitle,
    this.status = 'stock',
    this.tapCount = 0,
    this.lastTapAt,
  });

  String get nfcUrl => '$kBioFlowPublicBase/t/$code';

  factory BioTag.fromJson(Map<String, dynamic> j) => BioTag(
        id: (j['id'] ?? '').toString(),
        code: (j['code'] ?? '').toString(),
        label: j['label']?.toString(),
        ownerEmail: j['owner_email']?.toString(),
        siteId: j['site_id']?.toString(),
        siteSlug: j['site_slug']?.toString(),
        siteTitle: j['site_title']?.toString(),
        status: (j['status'] ?? 'stock').toString(),
        tapCount: (j['tap_count'] as num?)?.toInt() ?? 0,
        lastTapAt: j['last_tap_at']?.toString(),
      );
}

class BioAnalytics {
  final int totalSites;
  final int totalTags;
  final int totalTaps;
  final int totalViews;
  final int totalClicks;
  final Map<String, int> last30DaysByType;
  final Map<String, int> last30DaysBySource;
  final int views7d;
  final int clicks7d;
  final int tags7d;

  const BioAnalytics({
    this.totalSites = 0,
    this.totalTags = 0,
    this.totalTaps = 0,
    this.totalViews = 0,
    this.totalClicks = 0,
    this.last30DaysByType = const {},
    this.last30DaysBySource = const {},
    this.views7d = 0,
    this.clicks7d = 0,
    this.tags7d = 0,
  });

  factory BioAnalytics.fromJson(Map<String, dynamic> j) {
    final s = j['summary'] is Map
        ? Map<String, dynamic>.from(j['summary'] as Map)
        : <String, dynamic>{};
    final rows = j['last30DaysByType'] is List ? j['last30DaysByType'] as List : const [];
    final byType = <String, int>{};
    for (final r in rows) {
      if (r is Map) {
        final key = (r['event_type'] ?? '').toString();
        if (key.isNotEmpty) {
          byType[key] = (r['total'] as num?)?.toInt() ?? 0;
        }
      }
    }
    final srcRows = j['last30DaysBySource'] is List ? j['last30DaysBySource'] as List : const [];
    final bySource = <String, int>{};
    for (final r in srcRows) {
      if (r is Map) {
        final key = (r['source'] ?? '').toString();
        if (key.isNotEmpty) {
          bySource[key] = (r['total'] as num?)?.toInt() ?? 0;
        }
      }
    }
    final weekly = j['weekly'] is Map
        ? Map<String, dynamic>.from(j['weekly'] as Map)
        : <String, dynamic>{};
    return BioAnalytics(
      totalSites: (s['total_sites'] as num?)?.toInt() ?? 0,
      totalTags: (s['total_tags'] as num?)?.toInt() ?? 0,
      totalTaps: (s['total_taps'] as num?)?.toInt() ?? 0,
      totalViews: (s['total_views'] as num?)?.toInt() ?? 0,
      totalClicks: (s['total_clicks'] as num?)?.toInt() ?? 0,
      last30DaysByType: byType,
      last30DaysBySource: bySource,
      views7d: (weekly['views_7d'] as num?)?.toInt() ?? 0,
      clicks7d: (weekly['clicks_7d'] as num?)?.toInt() ?? 0,
      tags7d: (weekly['tags_7d'] as num?)?.toInt() ?? 0,
    );
  }
}

List<BioBlock> defaultBlocksForTemplate(String template) {
  final ts = DateTime.now().millisecondsSinceEpoch;
  switch (template) {
    case 'cartao':
      return [
        BioBlock(
          id: 'b_${ts}_1',
          type: 'vcard',
          title: 'Salvar meu contato na agenda',
          subtitle: 'Adicionar número e informações com 1 toque',
        ),
        BioBlock(
          id: 'b_${ts}_2',
          type: 'whatsapp',
          title: 'Falar no WhatsApp',
          subtitle: 'Atendimento rápido',
          value: '85999999999',
        ),
        BioBlock(
          id: 'b_${ts}_3',
          type: 'pix',
          title: 'Chave Pix (Copia e Cola)',
          subtitle: 'Toque para copiar',
          value: 'seuemail@exemplo.com',
        ),
        BioBlock(
          id: 'b_${ts}_4',
          type: 'instagram',
          title: 'Instagram',
          subtitle: '@seuperfil',
          value: 'seuperfil',
        ),
      ];
    case 'barbearia':
      return [
        BioBlock(
          id: 'b_${ts}_1',
          type: 'link',
          title: 'Agendar Horário Online',
          subtitle: 'Escolha o serviço e horário',
          url: 'https://sites.fgaos.com.br/agenda',
        ),
        BioBlock(
          id: 'b_${ts}_2',
          type: 'google_review',
          title: 'Avaliar no Google (5 estrelas)',
          subtitle: 'Sua opinião ajuda muito!',
          url: 'https://g.page/r/',
        ),
        BioBlock(
          id: 'b_${ts}_3',
          type: 'whatsapp',
          title: 'Chamar no WhatsApp',
          value: '85999999999',
        ),
        BioBlock(
          id: 'b_${ts}_4',
          type: 'maps',
          title: 'Como chegar (Google Maps)',
          url: 'https://maps.google.com',
        ),
      ];
    case 'corretor':
      return [
        BioBlock(
          id: 'b_${ts}_1',
          type: 'whatsapp',
          title: 'Falar com Corretor no WhatsApp',
          subtitle: 'Simulação e visitas',
          value: '85999999999',
        ),
        BioBlock(
          id: 'b_${ts}_2',
          type: 'vcard',
          title: 'Salvar Contato do Corretor',
          subtitle: 'Agenda do celular',
        ),
        BioBlock(
          id: 'b_${ts}_3',
          type: 'link',
          title: 'Ver Imóveis Disponíveis',
          url: 'https://triforce.fgaos.com.br',
        ),
      ];
    default: // comercio
      return [
        BioBlock(
          id: 'b_${ts}_1',
          type: 'whatsapp',
          title: 'Pedir / Falar no WhatsApp',
          subtitle: 'Atendimento direto',
          value: '85999999999',
        ),
        BioBlock(
          id: 'b_${ts}_2',
          type: 'google_review',
          title: 'Avalie nossa empresa no Google',
          subtitle: 'Leva 10 segundos',
          url: 'https://g.page/r/',
        ),
        BioBlock(
          id: 'b_${ts}_3',
          type: 'wifi',
          title: 'Senha do Wi-Fi',
          subtitle: 'Toque para copiar a senha',
          value: 'wifi1234',
        ),
        BioBlock(
          id: 'b_${ts}_4',
          type: 'pix',
          title: 'Pagar com Pix',
          subtitle: 'Toque para copiar a chave',
          value: '00.000.000/0001-00',
        ),
      ];
  }
}

class BioFlowRepository {
  Future<Map<String, String>> _headers() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('auth_jwt_token') ?? '';
    return {
      'Content-Type': 'application/json',
      if (token.isNotEmpty) 'Authorization': 'Bearer $token',
    };
  }

  T _decode<T>(http.Response res, T Function(Map<String, dynamic>) mapFn) {
    final body = jsonDecode(res.body);
    if (res.statusCode < 200 || res.statusCode >= 300) {
      final msg = body is Map ? (body['error'] ?? 'Erro ${res.statusCode}') : 'Erro ${res.statusCode}';
      throw Exception(msg.toString());
    }
    return mapFn(Map<String, dynamic>.from(body as Map));
  }

  Future<List<BioSite>> listSites() async {
    final res = await http.get(
      Uri.parse('$kBioFlowApiBase/api/bioflow/sites'),
      headers: await _headers(),
    );
    return _decode(res, (j) {
      final list = j['sites'] as List? ?? const [];
      return list
          .whereType<Map>()
          .map((e) => BioSite.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    });
  }

  Future<BioSite> saveSite({
    String? id,
    required String title,
    required String slug,
    String? subtitle,
    String? bio,
    String? avatarUrl,
    required String template,
    required String accentHex,
    required String bgHex,
    String titleColor = '#FFFFFF',
    String fontFamily = 'sans',
    String buttonStyle = 'pill',
    bool showVcard = false,
    String? wifiSsid,
    String? wifiPassword,
    String wifiSecurity = 'WPA',
    List<String> galleryUrls = const [],
    String? heroVideoUrl,
    String heroVideoScope = 'hero',
    String? ctaPrimaryLabel,
    String? ctaPrimaryUrl,
    String? ctaSecondaryLabel,
    String? ctaSecondaryUrl,
    String? floatingWhatsapp,
    bool statusOpen = false,
    String? statusBadge,
    String? statusHeadline,
    String? statusCtaLabel,
    String? statusCtaUrl,
    String? statusRating,
    String? statusFollowers,
    String? catalogEyebrow,
    String? catalogTitle,
    String? catalogDescription,
    List<BioCatalogItem> catalogItems = const [],
    String? hoursEyebrow,
    String? hoursTitle,
    List<BioHourItem> hoursRows = const [],
    String? testimonialsEyebrow,
    String? testimonialsTitle,
    List<BioTestimonialItem> testimonials = const [],
    String? finalCtaTitle,
    String? finalCtaSubtitle,
    String? mapAddress,
    String? mapEmbedUrl,
    String? footerCopyright,
    bool orderBuilderEnabled = false,
    String orderBuilderMode = 'order',
    String? orderBuilderEyebrow,
    String? orderBuilderTitle,
    String? orderBuilderSubtitle,
    List<BioOrderItem> orderBuilderItems = const [],
    List<String> paymentMethods = const [],
    bool storyEnabled = false,
    String? storyEyebrow,
    String? storyTitle,
    String? storyBody,
    String? storyImageUrl,
    String? storyFoundingYear,
    String? storyFounderName,
    String? storyQuote,
    List<BioStoryMilestone> storyMilestones = const [],
    bool isShowcaseModel = false,
    required List<BioBlock> blocks,
    required bool directMode,
    String? directUrl,
    required bool active,
  }) async {
    final payload = jsonEncode({
      'title': title,
      'slug': slug,
      'subtitle': subtitle,
      'bio': bio,
      'avatarUrl': avatarUrl,
      'template': template,
      'theme': {
        'bg': bgHex,
        'accent': accentHex,
        'titleColor': titleColor,
        'fontFamily': fontFamily,
        'buttonStyle': buttonStyle,
        'showVcard': showVcard,
        if (wifiSsid != null && wifiSsid.isNotEmpty) 'wifiSsid': wifiSsid,
        if (wifiPassword != null && wifiPassword.isNotEmpty) 'wifiPassword': wifiPassword,
        'wifiSecurity': wifiSecurity,
        if (galleryUrls.isNotEmpty) 'galleryUrls': galleryUrls,
        'cardStyle': 'glass',
        if (heroVideoUrl != null && heroVideoUrl.isNotEmpty) 'heroVideoUrl': heroVideoUrl,
        'heroVideoScope': heroVideoScope,
        if (ctaPrimaryLabel != null && ctaPrimaryLabel.isNotEmpty) 'ctaPrimaryLabel': ctaPrimaryLabel,
        if (ctaPrimaryUrl != null && ctaPrimaryUrl.isNotEmpty) 'ctaPrimaryUrl': ctaPrimaryUrl,
        if (ctaSecondaryLabel != null && ctaSecondaryLabel.isNotEmpty) 'ctaSecondaryLabel': ctaSecondaryLabel,
        if (ctaSecondaryUrl != null && ctaSecondaryUrl.isNotEmpty) 'ctaSecondaryUrl': ctaSecondaryUrl,
        if (floatingWhatsapp != null && floatingWhatsapp.isNotEmpty) 'floatingWhatsapp': floatingWhatsapp,
        'statusOpen': statusOpen,
        if (statusBadge != null && statusBadge.isNotEmpty) 'statusBadge': statusBadge,
        if (statusHeadline != null && statusHeadline.isNotEmpty) 'statusHeadline': statusHeadline,
        if (statusCtaLabel != null && statusCtaLabel.isNotEmpty) 'statusCtaLabel': statusCtaLabel,
        if (statusCtaUrl != null && statusCtaUrl.isNotEmpty) 'statusCtaUrl': statusCtaUrl,
        if (statusRating != null && statusRating.isNotEmpty) 'statusRating': statusRating,
        if (statusFollowers != null && statusFollowers.isNotEmpty) 'statusFollowers': statusFollowers,
        if (catalogEyebrow != null && catalogEyebrow.isNotEmpty) 'catalogEyebrow': catalogEyebrow,
        if (catalogTitle != null && catalogTitle.isNotEmpty) 'catalogTitle': catalogTitle,
        if (catalogDescription != null && catalogDescription.isNotEmpty) 'catalogDescription': catalogDescription,
        if (catalogItems.isNotEmpty) 'catalogItems': catalogItems.map((e) => e.toJson()).toList(),
        if (hoursEyebrow != null && hoursEyebrow.isNotEmpty) 'hoursEyebrow': hoursEyebrow,
        if (hoursTitle != null && hoursTitle.isNotEmpty) 'hoursTitle': hoursTitle,
        if (hoursRows.isNotEmpty) 'hoursRows': hoursRows.map((e) => e.toJson()).toList(),
        if (testimonialsEyebrow != null && testimonialsEyebrow.isNotEmpty) 'testimonialsEyebrow': testimonialsEyebrow,
        if (testimonialsTitle != null && testimonialsTitle.isNotEmpty) 'testimonialsTitle': testimonialsTitle,
        if (testimonials.isNotEmpty) 'testimonials': testimonials.map((e) => e.toJson()).toList(),
        if (finalCtaTitle != null && finalCtaTitle.isNotEmpty) 'finalCtaTitle': finalCtaTitle,
        if (finalCtaSubtitle != null && finalCtaSubtitle.isNotEmpty) 'finalCtaSubtitle': finalCtaSubtitle,
        if (mapAddress != null && mapAddress.isNotEmpty) 'mapAddress': mapAddress,
        if (mapEmbedUrl != null && mapEmbedUrl.isNotEmpty) 'mapEmbedUrl': mapEmbedUrl,
        if (footerCopyright != null && footerCopyright.isNotEmpty) 'footerCopyright': footerCopyright,
        'orderBuilderEnabled': orderBuilderEnabled,
        'orderBuilderMode': orderBuilderMode,
        if (orderBuilderEyebrow != null && orderBuilderEyebrow.isNotEmpty) 'orderBuilderEyebrow': orderBuilderEyebrow,
        if (orderBuilderTitle != null && orderBuilderTitle.isNotEmpty) 'orderBuilderTitle': orderBuilderTitle,
        if (orderBuilderSubtitle != null && orderBuilderSubtitle.isNotEmpty) 'orderBuilderSubtitle': orderBuilderSubtitle,
        if (orderBuilderItems.isNotEmpty) 'orderBuilderItems': orderBuilderItems.map((e) => e.toJson()).toList(),
        if (paymentMethods.isNotEmpty) 'paymentMethods': paymentMethods,
        'storyEnabled': storyEnabled,
        if (storyEyebrow != null && storyEyebrow.isNotEmpty) 'storyEyebrow': storyEyebrow,
        if (storyTitle != null && storyTitle.isNotEmpty) 'storyTitle': storyTitle,
        if (storyBody != null && storyBody.isNotEmpty) 'storyBody': storyBody,
        if (storyImageUrl != null && storyImageUrl.isNotEmpty) 'storyImageUrl': storyImageUrl,
        if (storyFoundingYear != null && storyFoundingYear.isNotEmpty) 'storyFoundingYear': storyFoundingYear,
        if (storyFounderName != null && storyFounderName.isNotEmpty) 'storyFounderName': storyFounderName,
        if (storyQuote != null && storyQuote.isNotEmpty) 'storyQuote': storyQuote,
        if (storyMilestones.isNotEmpty) 'storyMilestones': storyMilestones.map((e) => e.toJson()).toList(),
        'isShowcaseModel': isShowcaseModel,
      },
      'blocks': blocks.map((b) => b.toJson()).toList(),
      'directMode': directMode,
      'directUrl': directUrl,
      'active': active,
    });
    final uri = id == null
        ? Uri.parse('$kBioFlowApiBase/api/bioflow/sites')
        : Uri.parse('$kBioFlowApiBase/api/bioflow/sites/$id');
    final res = id == null
        ? await http.post(uri, headers: await _headers(), body: payload)
        : await http.put(uri, headers: await _headers(), body: payload);
    return _decode(res, (j) => BioSite.fromJson(Map<String, dynamic>.from(j['site'] as Map)));
  }

  Future<BioSite> setShowcaseModel(BioSite s, bool value) => saveSite(
        id: s.id,
        title: s.title,
        slug: s.slug,
        subtitle: s.subtitle,
        bio: s.bio,
        avatarUrl: s.avatarUrl,
        template: s.template,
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
        isShowcaseModel: value,
        blocks: s.blocks,
        directMode: s.directMode,
        directUrl: s.directUrl,
        active: s.active,
      );

  Future<BioSite> assignSiteOwner({
    required String siteId,
    required String ownerEmail,
  }) async {
    final res = await http.patch(
      Uri.parse('$kBioFlowApiBase/api/bioflow/sites/$siteId/owner'),
      headers: await _headers(),
      body: jsonEncode({'ownerEmail': ownerEmail.trim().toLowerCase()}),
    );
    return _decode(res, (j) => BioSite.fromJson(Map<String, dynamic>.from(j['site'] as Map)));
  }

  Future<void> deleteSite(String id) async {
    final res = await http.delete(
      Uri.parse('$kBioFlowApiBase/api/bioflow/sites/$id'),
      headers: await _headers(),
    );
    _decode(res, (_) => true);
  }

  Future<List<BioTag>> listTags() async {
    final res = await http.get(
      Uri.parse('$kBioFlowApiBase/api/bioflow/tags'),
      headers: await _headers(),
    );
    return _decode(res, (j) {
      final list = j['tags'] as List? ?? const [];
      return list
          .whereType<Map>()
          .map((e) => BioTag.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    });
  }

  Future<List<BioTag>> createTags({
    String? code,
    String prefix = 'BF',
    int quantity = 1,
    String? label,
    String? siteId,
  }) async {
    final res = await http.post(
      Uri.parse('$kBioFlowApiBase/api/bioflow/tags'),
      headers: await _headers(),
      body: jsonEncode({
        if (code != null && code.isNotEmpty) 'code': code,
        'prefix': prefix,
        'quantity': quantity,
        if (label != null && label.isNotEmpty) 'label': label,
        if (siteId != null && siteId.isNotEmpty) 'siteId': siteId,
      }),
    );
    return _decode(res, (j) {
      final list = j['tags'] as List? ?? const [];
      return list
          .whereType<Map>()
          .map((e) => BioTag.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    });
  }

  Future<BioTag> claimTag({
    required String code,
    String? siteId,
    String? label,
  }) async {
    final res = await http.post(
      Uri.parse('$kBioFlowApiBase/api/bioflow/tags/claim'),
      headers: await _headers(),
      body: jsonEncode({
        'code': code,
        if (siteId != null && siteId.isNotEmpty) 'siteId': siteId,
        if (label != null && label.isNotEmpty) 'label': label,
      }),
    );
    return _decode(res, (j) => BioTag.fromJson(Map<String, dynamic>.from(j['tag'] as Map)));
  }

  Future<BioTag> updateTag({
    required String id,
    String? label,
    String? siteId,
    String? status,
  }) async {
    final res = await http.put(
      Uri.parse('$kBioFlowApiBase/api/bioflow/tags/$id'),
      headers: await _headers(),
      body: jsonEncode({
        'label': ?label,
        if (siteId != null) 'siteId': siteId.isEmpty ? null : siteId,
        'status': ?status,
      }),
    );
    return _decode(res, (j) => BioTag.fromJson(Map<String, dynamic>.from(j['tag'] as Map)));
  }

  Future<void> deleteTag(String id) async {
    final res = await http.delete(
      Uri.parse('$kBioFlowApiBase/api/bioflow/tags/$id'),
      headers: await _headers(),
    );
    _decode(res, (_) => true);
  }

  Future<BioAnalytics> getAnalytics() async {
    final res = await http.get(
      Uri.parse('$kBioFlowApiBase/api/bioflow/analytics'),
      headers: await _headers(),
    );
    return _decode(res, BioAnalytics.fromJson);
  }
}
