import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/auth/auth_service.dart';
import '../data/business.dart';
import '../data/business_market.dart';
import '../data/playbook_data.dart';
import 'alinhamento_theme.dart';
import 'business_forms.dart';
import 'business_widgets.dart';

class BusinessBrands extends StatelessWidget {
  final BusinessData data;
  const BusinessBrands({super.key, required this.data});

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    Row(children: [
      Expanded(child: Text('A marca define como a infraestrutura se apresenta: o tom, as palavras, a identidade visual e a mensagem que o cliente leva consigo.', style: alnText(13, color: kAlnTextSec))),
      const SizedBox(width: 12),
      FilledButton.icon(
        onPressed: data.infrastructures.isEmpty ? null : () => showDialog(context: context, builder: (_) => BrandDialog(infrastructures: data.infrastructures)),
        icon: const Icon(Icons.palette_outlined, size: 17),
        label: const Text('Nova marca'),
      ),
    ]),
    if (data.infrastructures.isEmpty)
      Padding(padding: const EdgeInsets.only(top: 24), child: Text('Crie primeiro uma infraestrutura para vincular as diretrizes de marca.', textAlign: TextAlign.center, style: alnText(13, color: kAlnTextSec)))
    else if (data.brands.isEmpty)
      Padding(padding: const EdgeInsets.symmetric(vertical: 48), child: Column(children: [
        const Icon(Icons.auto_awesome_motion_rounded, color: Color(0xFF60A5FA), size: 42),
        const SizedBox(height: 12), Text('Sua marca ainda não tem diretrizes registradas.', style: alnText(15, weight: FontWeight.w800)),
        const SizedBox(height: 5), Text('Defina a identidade visual, logo e voz que devem aparecer no site, no comercial, no WhatsApp e no Playbook.', textAlign: TextAlign.center, style: alnText(13, color: kAlnTextSec)),
      ]))
    else
      Padding(padding: const EdgeInsets.only(top: 16), child: LayoutBuilder(builder: (context, constraints) {
        final columns = constraints.maxWidth >= 900 ? 2 : 1;
        final width = (constraints.maxWidth - (columns - 1) * 14) / columns;
        return Wrap(spacing: 14, runSpacing: 14, children: [for (final brand in data.brands) SizedBox(width: width, child: BrandCard(brand: brand, infrastructures: data.infrastructures))]);
      })),
  ]);
}

class BrandLogoWidget extends StatelessWidget {
  final String logoUrl;
  final String? name;
  final double size;
  final double radius;

  const BrandLogoWidget({
    super.key,
    required this.logoUrl,
    this.name,
    this.size = 42,
    this.radius = 12,
  });

  Widget _buildFallback() {
    final cleanName = (name ?? '').trim();
    if (cleanName.isNotEmpty) {
      final parts = cleanName.split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
      final initials = parts.take(2).map((p) => p[0].toUpperCase()).join();
      if (initials.isNotEmpty) {
        return Center(
          child: Text(
            initials,
            style: TextStyle(
              color: const Color(0xFF60A5FA),
              fontWeight: FontWeight.w900,
              fontSize: size * 0.36,
              letterSpacing: 0.5,
            ),
          ),
        );
      }
    }
    return Center(
      child: Icon(Icons.palette_rounded, color: const Color(0xFF60A5FA), size: size * 0.52),
    );
  }

  @override
  Widget build(BuildContext context) {
    final clean = logoUrl.trim();
    if (clean.isEmpty) {
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: const Color(0xFF60A5FA).withValues(alpha: .15),
          borderRadius: BorderRadius.circular(radius),
          border: Border.all(color: const Color(0xFF60A5FA).withValues(alpha: .3)),
        ),
        child: _buildFallback(),
      );
    }

    Widget imageWidget;
    if (clean.startsWith('data:image')) {
      try {
        final comma = clean.indexOf(',');
        final base64Str = comma != -1 ? clean.substring(comma + 1) : clean;
        final bytes = base64Decode(base64Str);
        imageWidget = Image.memory(
          bytes,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) => _buildFallback(),
        );
      } catch (_) {
        imageWidget = _buildFallback();
      }
    } else if (clean.startsWith('assets/')) {
      imageWidget = Image.asset(
        clean,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) => _buildFallback(),
      );
    } else {
      imageWidget = Image.network(
        clean,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) => _buildFallback(),
      );
    }

    return Container(
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: const Color(0xFF13141F),
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: const Color(0xFF60A5FA).withValues(alpha: .4), width: 1.2),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF60A5FA).withValues(alpha: .18),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: imageWidget,
    );
  }
}

class BrandCard extends ConsumerWidget {
  final BizBrand brand;
  final List<BizInfra> infrastructures;
  const BrandCard({super.key, required this.brand, required this.infrastructures});

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    if (!await confirmarBiz(context, 'Excluir as diretrizes da marca "${brand.name}"?')) return;
    try {
      await ref.read(businessRepositoryProvider).remover('brand', brand.id);
      ref.invalidate(businessProvider);
    } catch (error) {
      if (context.mounted) avisoBiz(context, error);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) => BizCard(
    color: const Color(0xFF60A5FA),
    onTap: () => showDialog(context: context, builder: (_) => BrandDialog(brand: brand, infrastructures: infrastructures)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        BrandLogoWidget(logoUrl: brand.logoUrl, name: brand.name, size: 46, radius: 12),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(
            children: [
              Expanded(
                child: Text(brand.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: alnText(16, weight: FontWeight.w800)),
              ),
              if (brand.logoUrl.isNotEmpty)
                Container(
                  margin: const EdgeInsets.only(left: 6),
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: const Color(0xFF10B981).withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.35)),
                  ),
                  child: const Text('Logo Anexada', style: TextStyle(color: Color(0xFF34D399), fontSize: 10, fontWeight: FontWeight.bold)),
                ),
            ],
          ),
          const SizedBox(height: 2),
          Text(brand.infrastructureName, maxLines: 1, overflow: TextOverflow.ellipsis, style: alnText(11.5, color: kAlnTextSec)),
        ])),
        IconButton(onPressed: () => showDialog(context: context, builder: (_) => BrandDialog(brand: brand, infrastructures: infrastructures)), icon: const Icon(Icons.edit_outlined, size: 18), tooltip: 'Editar marca'),
        IconButton(onPressed: () => _delete(context, ref), icon: const Icon(Icons.delete_outline_rounded, size: 18, color: Color(0xFFF87171)), tooltip: 'Excluir marca'),
      ]),
      const SizedBox(height: 12),
      Container(width: double.infinity, padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: const Color(0xFF60A5FA).withValues(alpha: .07), borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFF60A5FA).withValues(alpha: .22))), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(brand.masterMessage.isEmpty ? 'Mensagem-mestra em construção.' : brand.masterMessage, maxLines: 2, overflow: TextOverflow.ellipsis, style: alnText(13, weight: FontWeight.w700)),
        if (brand.voiceTone.isNotEmpty) ...[const SizedBox(height: 7), Text(brand.voiceTone, maxLines: 2, overflow: TextOverflow.ellipsis, style: alnText(11.5, color: const Color(0xFF93C5FD)))],
      ])),
    ]),
  );
}

class BrandDialog extends ConsumerStatefulWidget {
  final BizBrand? brand;
  final List<BizInfra> infrastructures;
  const BrandDialog({super.key, this.brand, required this.infrastructures});
  @override
  ConsumerState<BrandDialog> createState() => _BrandDialogState();
}

class _BrandDialogState extends ConsumerState<BrandDialog> {
  final _form = GlobalKey<FormState>();
  bool _saving = false;
  bool _uploadingLogo = false;
  late String _infrastructureId, _status;
  late final Map<String, TextEditingController> _fields = {
    'name': TextEditingController(),
    'logo_url': TextEditingController(),
    'voice_tone': TextEditingController(),
    'personality': TextEditingController(),
    'keywords': TextEditingController(),
    'service_terms': TextEditingController(),
    'avoid_terms': TextEditingController(),
    'master_message': TextEditingController(),
    'commercial_message': TextEditingController(),
    'notes': TextEditingController(),
  };

  @override
  void initState() {
    super.initState();
    final b = widget.brand;
    _infrastructureId = b?.infrastructureId ?? widget.infrastructures.first.id;
    _status = b?.status ?? 'ativa';
    if (b == null) {
      _fields['name']!.text = 'OdontoFlow';
      _fields['logo_url']!.text = 'assets/branding/odontoflow_engine_logo.png';
      _fields['voice_tone']!.text = 'Executivo, confiante, acolhedor e focado em retorno financeiro sobre tratamentos de alto ticket.';
      _fields['personality']!.text = 'Especialista em Odontologia de Alta Performance.\nOrientado a previsibilidade de faturamento.\nComunicação humanizada e ágil no WhatsApp.\nSegurança clínica e conformidade com o CFO.';
      _fields['keywords']!.text = 'Recuperação de orçamentos\nImplantes e Ortodontia\nPrevisibilidade de faturamento\nAgilidade no WhatsApp\nAtendimento 24/7 humanizado';
      _fields['avoid_terms']!.text = 'Robô genérico\nChatbot chato\nIA substitui dentista\nMilagre fácil';
      _fields['master_message']!.text = 'OdontoFlow ENGINE™ — Transforme orçamentos parados em pacientes na cadeira com previsibilidade.';
      _fields['commercial_message']!.text = 'Recupere de R\$ 15.000 a R\$ 25.000 por mês em tratamentos de alto ticket e reduza faltas em até 70% sem contratar mais recepcionistas.';
      return;
    }
    final values = {
      'name': b.name,
      'logo_url': b.logoUrl,
      'voice_tone': b.voiceTone,
      'personality': b.personality,
      'keywords': b.keywords,
      'service_terms': b.serviceTerms,
      'avoid_terms': b.avoidTerms,
      'master_message': b.masterMessage,
      'commercial_message': b.commercialMessage,
      'notes': b.notes,
    };
    values.forEach((key, value) => _fields[key]!.text = value);
  }

  @override
  void dispose() {
    for (final field in _fields.values) {
      field.dispose();
    }
    super.dispose();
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

      final authService = ref.read(authServiceProvider);
      final uploadedUrl = await authService.uploadFile(
        token: token,
        fileBytes: bytes,
        filename: file.name,
      );

      setState(() {
        _fields['logo_url']!.text = uploadedUrl;
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Logo enviada e anexada com sucesso!'),
            backgroundColor: Color(0xFF10B981),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) avisoBiz(context, 'Erro ao enviar logo: $e');
    } finally {
      if (mounted) setState(() => _uploadingLogo = false);
    }
  }

  Widget _field(String key, String label, {int lines = 3, String? hint, bool required = false}) =>
      bizField(_fields[key]!, label, hint: hint, maxLines: lines, validator: required ? (v) => (v ?? '').trim().isEmpty ? 'Preencha este campo.' : null : null);

  Widget _section(String title, String subtitle, List<Widget> fields) => Padding(
    padding: const EdgeInsets.only(top: 14, bottom: 2),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: alnText(14, weight: FontWeight.w800, color: const Color(0xFF93C5FD))),
        const SizedBox(height: 3),
        Text(subtitle, style: alnText(11.5, color: kAlnTextSec)),
        const SizedBox(height: 10),
        ...fields,
      ],
    ),
  );

  Widget _buildLogoSection() {
    final currentLogo = _fields['logo_url']!.text.trim();

    return Container(
      margin: const EdgeInsets.only(top: 14, bottom: 8),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF10131E),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFF60A5FA).withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.image_outlined, color: Color(0xFF60A5FA), size: 18),
              const SizedBox(width: 8),
              Text('Logotipo & Identidade Visual do Mecanismo', style: alnText(14, weight: FontWeight.w800, color: const Color(0xFF93C5FD))),
            ],
          ),
          const SizedBox(height: 4),
          Text('Esta logo será puxada automaticamente na Capa do Playbook e na Apresentação Comercial para o cliente.', style: alnText(11.5, color: kAlnTextSec)),
          const SizedBox(height: 14),

          // Linha de Pré-visualização e Ações
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Preview do Logo
              BrandLogoWidget(logoUrl: currentLogo, size: 68, radius: 14),
              const SizedBox(width: 16),

              // Botões de Ação
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFF2563EB),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          ),
                          onPressed: _uploadingLogo ? null : _pickAndUploadLogo,
                          icon: _uploadingLogo
                              ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                              : const Icon(Icons.cloud_upload_rounded, size: 16),
                          label: Text(_uploadingLogo ? 'Enviando...' : 'Anexar Logo (Upload)', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold)),
                        ),
                        if (currentLogo.isNotEmpty)
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: const Color(0xFFF87171),
                              side: BorderSide(color: const Color(0xFFF87171).withValues(alpha: 0.4)),
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                            ),
                            onPressed: () => setState(() => _fields['logo_url']!.clear()),
                            icon: const Icon(Icons.close_rounded, size: 15),
                            label: const Text('Remover', style: TextStyle(fontSize: 12)),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),

                    // Sugestões de Logo com 1 Clique
                    Wrap(
                      spacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        const Text('Sugeridas:', style: TextStyle(color: Colors.white54, fontSize: 11)),
                        ActionChip(
                          avatar: const Icon(Icons.medical_services_outlined, size: 13, color: Color(0xFF38BDF8)),
                          label: const Text('OdontoFlow ENGINE', style: TextStyle(fontSize: 11, color: Color(0xFF38BDF8))),
                          backgroundColor: const Color(0xFF0284C7).withValues(alpha: 0.15),
                          side: BorderSide(color: const Color(0xFF38BDF8).withValues(alpha: 0.3)),
                          onPressed: () {
                            setState(() {
                              _fields['logo_url']!.text = 'assets/branding/odontoflow_engine_logo.png';
                            });
                          },
                        ),
                        ActionChip(
                          avatar: const Icon(Icons.bolt_rounded, size: 13, color: Color(0xFFA78BFA)),
                          label: const Text('NEXARYN OS', style: TextStyle(fontSize: 11, color: Color(0xFFA78BFA))),
                          backgroundColor: const Color(0xFF7C3AED).withValues(alpha: 0.15),
                          side: BorderSide(color: const Color(0xFFA78BFA).withValues(alpha: 0.3)),
                          onPressed: () {
                            setState(() {
                              _fields['logo_url']!.text = 'assets/branding/nexaryn_os_logo.png';
                            });
                          },
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Campo de URL / Caminho
          _field('logo_url', 'URL da Logo ou Asset', hint: 'https://exemplo.com/logo.png ou assets/branding/logo.png', lines: 1),
        ],
      ),
    );
  }

  void _copiarPromptParaIA() {
    final infra = widget.infrastructures.firstWhere(
      (item) => item.id == _infrastructureId,
      orElse: () => widget.infrastructures.first,
    );

    // Tenta encontrar o nicho correspondente no cadastro de mercados
    MarketNiche? matchedNiche;
    try {
      final companyRow = ref.read(businessMarketsProvider).valueOrNull;
      if (companyRow != null && companyRow['markets'] is List) {
        final marketsList = (companyRow['markets'] as List).whereType<Map>();
        for (final m in marketsList) {
          final niches = m['niches'];
          if (niches is List) {
            for (final n in niches.whereType<Map>()) {
              final nicheObj = MarketNiche.fromJson(n);
              if (nicheObj.id == infra.foundation.niche ||
                  nicheObj.name.toLowerCase() == infra.foundation.niche.toLowerCase()) {
                matchedNiche = nicheObj;
                break;
              }
            }
          }
          if (matchedNiche != null) break;
        }
      }
    } catch (_) {}

    // Tenta encontrar a oferta correspondente da infraestrutura
    BizOffer? matchedOffer;
    try {
      final bizData = ref.read(businessProvider).value;
      if (bizData != null) {
        for (final o in bizData.offers) {
          if (o.infrastructureId == infra.id) {
            matchedOffer = o;
            break;
          }
        }
      }
    } catch (_) {}

    final currentBrand = BizBrand.fromJson({
      'id': widget.brand?.id ?? '',
      'infrastructure_id': _infrastructureId,
      'infrastructure_name': infra.name,
      'name': _fields['name']!.text.trim().isNotEmpty
          ? _fields['name']!.text.trim()
          : (infra.name.isNotEmpty ? infra.name : 'Mecanismo Único'),
      'logo_url': _fields['logo_url']!.text.trim(),
      'voice_tone': _fields['voice_tone']!.text.trim(),
      'personality': _fields['personality']!.text.trim(),
      'keywords': _fields['keywords']!.text.trim(),
      'service_terms': _fields['service_terms']!.text.trim(),
      'avoid_terms': _fields['avoid_terms']!.text.trim(),
      'master_message': _fields['master_message']!.text.trim(),
      'commercial_message': _fields['commercial_message']!.text.trim(),
      'status': _status,
      'notes': _fields['notes']!.text.trim(),
    });

    final playbook = PlaybookData.gerarParaNicho(
      nomeNicho: infra.foundation.niche.isNotEmpty
          ? infra.foundation.niche
          : (matchedNiche?.name.isNotEmpty == true ? matchedNiche!.name : 'Nicho de Mercado'),
      niche: matchedNiche,
      infra: infra,
      offer: matchedOffer,
      brand: currentBrand,
      marketName: infra.foundation.market,
    );

    final prompt = StringBuffer();
    prompt.writeln('# 🏛️ CONTINUAÇÃO DA PESQUISA COM IA — DIRETRIZES DE MARCA, TOM DE VOZ & POSICIONAMENTO');
    prompt.writeln('No mesmo chat e contexto em que desenhamos a Pesquisa de Mercado, o Playbook e a Infraestrutura de IA deste negócio, atue como Especialista Sênior em Branding B2B, Posicionamento de Marca e Mensageria para Mecanismos de IA de Alto Ticket.');
    prompt.writeln('Com base na inteligência do Playbook deste negócio, responda EXATAMENTE os 7 campos abaixo formatados de forma direta e limpa para que eu possa copiar e colar diretamente no sistema FlowOS:');
    prompt.writeln();
    prompt.writeln('## 📌 CONTEXTO INTEGRADO DO PLAYBOOK:');
    prompt.writeln('- **Nome da Marca / Mecanismo:** ${currentBrand.name}');
    prompt.writeln('- **Infraestrutura Vinculada:** ${infra.name}');
    prompt.writeln('- **Nicho / Segmento:** ${playbook.nomeNicho}');
    prompt.writeln('- **Mercado Principal:** ${infra.foundation.market.isNotEmpty ? infra.foundation.market : "B2B / Serviços Especializados"}');
    prompt.writeln('- **Mecanismo Único Oficial:** ${playbook.nomeMecanismoFinal}');
    prompt.writeln('- **A Grande Promessa:** ${playbook.finalPromessa}');
    prompt.writeln('- **Perfil do Decisor (ICP):** ${playbook.finalIcp}');
    prompt.writeln('- **Problema Crítico / Gap de Mercado:** ${playbook.gapProblema}');
    prompt.writeln('- **Resultado Desejado:** ${playbook.promessaResultado}');
    prompt.writeln('- **Ineficiência do Método Antigo:** ${playbook.oldWayIneficiencia}');
    prompt.writeln('- **Substituição:** Sem depender de ${playbook.promessaMetodoAntigo}');
    prompt.writeln('- **Arquitetura / C-Stack da Solução:** ${playbook.finalInfra}');
    prompt.writeln('- **Planos & Modelo Comercial:** Setup ${playbook.monSetupFee} + Recorrência ${playbook.monRetainer}');
    prompt.writeln('- **Garantia:** ${playbook.offerGuarantee}');
    prompt.writeln();
    prompt.writeln('---');
    prompt.writeln();
    prompt.writeln('## 📋 CAMPOS PARA PREENCHER (RESPONDA FORMATADO PRONTO PARA COPIAR E COLAR):');
    prompt.writeln();
    prompt.writeln('### 1. TOM DE VOZ PRINCIPAL:');
    prompt.writeln('Defina em 2 a 4 linhas o tom de voz com que esta marca e seus agentes de IA devem se comunicar com proprietários e clientes no WhatsApp, site e propostas comerciais (Ex.: Executivo, confiante, acolhedor, focado em ROI financeiro e autoridade técnica sem ser professoral).');
    prompt.writeln();
    prompt.writeln('### 2. PERSONALIDADE DA MARCA:');
    prompt.writeln('Liste exatamente 3 características ou pilares centrais da postura e arquétipo desta marca, exatamente uma por linha (Ex.: Especialista em alta performance / Orientado a previsibilidade de faturamento / Comunicação humanizada e ágil no WhatsApp / Segurança técnica e conformidade).');
    prompt.writeln();
    prompt.writeln('### 3. PALAVRAS-CHAVE (DOIS GRUPOS):');
    prompt.writeln('Grupo A, falam com o cliente: 3 a 5 expressões que só esta marca diria. Grupo B, descrevem o serviço: 3 a 6 palavras sobre o que é entregue. Uma por linha.');
    prompt.writeln();
    prompt.writeln('### 4. PALAVRAS E CONCEITOS A EVITAR:');
    prompt.writeln('Liste de 4 a 6 palavras, clichês e termos proibidos que barateiam a marca ou geram desconfiança, uma por linha (Ex.: Robô genérico / Chatbot chato / IA substitui equipe / Promessa milagrosa / Agência de marketing).');
    prompt.writeln();
    prompt.writeln('### 5. MENSAGEM-MESTRA DA MARCA:');
    prompt.writeln('Defina em 1 frase de alto impacto o manifesto oficial da marca que sintetiza a transformação central na mente do decisor.');
    prompt.writeln();
    prompt.writeln('### 6. MENSAGEM COMERCIAL COMPLEMENTAR:');
    prompt.writeln('Escreva um parágrafo de pitch comercial de 2 a 4 linhas, demonstrando o ganho financeiro tangível e a eliminação do gargalo operacional sem depender de novas contratações CLT ou aumento em tráfego pago.');
    prompt.writeln();
    prompt.writeln('### 7. OBSERVAÇÕES INTERNAS:');
    prompt.writeln('Escreva de 1 a 3 princípios de relação e transparência com o cliente final. Roteiro de vendas, onboarding, suporte e jurídico ficam nos Manuais.');
    prompt.writeln();
    prompt.writeln('---');
    prompt.writeln('### 💡 FORMATO DE RESPOSTA OBRIGATÓRIO (SEM TEXTÕES NEM INTRODUÇÕES TEÓRICAS):');
    prompt.writeln('- Entregue os 7 blocos separados, com os mesmos títulos acima, prontos para colar diretamente em cada campo do formulário.');
    prompt.writeln('- Responda de forma direta, sem introduções do tipo "Certamente! Aqui estão as diretrizes..." ou conclusões genéricas.');
    prompt.writeln('- Vocabulário comercial de alto nível, voltado a fechamento de contratos de alto ticket.');

    Clipboard.setData(ClipboardData(text: prompt.toString()));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.check_circle_rounded, color: Colors.white, size: 18),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Perguntas para preencher os 7 campos da Marca "${currentBrand.name}" copiadas! Cole no mesmo chat da IA.',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        backgroundColor: const Color(0xFF8B5CF6),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        duration: const Duration(seconds: 4),
      ),
    );
  }

  Widget _buildAiPromptBanner() {
    final brandName = _fields['name']!.text.trim().isNotEmpty
        ? _fields['name']!.text.trim()
        : 'Marca';

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            const Color(0xFF1E1B4B).withValues(alpha: 0.7),
            const Color(0xFF0F172A),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: const Color(0xFFA78BFA).withValues(alpha: 0.4),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF7C3AED).withValues(alpha: 0.15),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFF8B5CF6).withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFA78BFA).withValues(alpha: 0.3)),
            ),
            child: const Icon(
              Icons.auto_awesome_rounded,
              color: Color(0xFFA78BFA),
              size: 22,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      'CRIAR DIRETRIZES DE MARCA COM IA · MESMO CHAT',
                      style: alnText(
                        11,
                        weight: FontWeight.w900,
                        color: const Color(0xFFA78BFA),
                      ).copyWith(letterSpacing: 1.1),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: const Color(0xFF8B5CF6).withValues(alpha: 0.25),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        'PLAYBOOK SYNC',
                        style: alnText(9, weight: FontWeight.w900, color: const Color(0xFFDDD6FE)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  'Gere o prompt para a IA preencher automaticamente Tom de Voz, Personalidade, Palavras-chave, Mensagens e Notas desta marca ($brandName) com base no Playbook.',
                  style: alnText(12, color: kAlnTextSec),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          FilledButton.icon(
            onPressed: _copiarPromptParaIA,
            icon: const Icon(Icons.copy_rounded, size: 15),
            label: const Text('Copiar perguntas para IA'),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF8B5CF6),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await ref.read(businessRepositoryProvider).salvar('brand', {
        'id': widget.brand?.id,
        'infrastructure_id': _infrastructureId,
        'status': _status,
        for (final item in _fields.entries) item.key: item.value.text.trim()
      });
      ref.invalidate(businessProvider);
      if (mounted) Navigator.pop(context);
    } catch (error) {
      if (mounted) avisoBiz(context, error);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    backgroundColor: kAlnSurfaceAlt,
    title: Text(widget.brand == null ? 'Nova marca' : 'Editar diretrizes de marca', style: alnText(18, weight: FontWeight.w800)),
    content: SizedBox(
      width: 680,
      child: SingleChildScrollView(
        child: Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Estas diretrizes protegem a consistência da comunicação, identidade visual e promessas em todos os canais e no Playbook.', style: alnText(12.5, color: kAlnTextSec)),
              const SizedBox(height: 16),
              _buildAiPromptBanner(),
              bizDropdown(
                label: 'Infraestrutura',
                value: _infrastructureId,
                items: widget.infrastructures.map((item) => item.id).toList(),
                labelOf: (id) => widget.infrastructures.firstWhere((item) => item.id == id).name,
                onChanged: (value) => setState(() => _infrastructureId = value!),
              ),
              _field('name', 'Nome da marca / Mecanismo', hint: 'Ex.: OdontoFlow ENGINE™ ou NEXARYN OS', lines: 1, required: true),
              _buildLogoSection(),
              _section('O tom', 'Como a marca deve soar quando se comunica.', [
                _field('voice_tone', 'Tom de voz principal', lines: 4),
                _field('personality', 'Personalidade da marca', hint: 'Uma característica por linha', lines: 5),
              ]),
              _section('Vocabulário estratégico', 'Palavras e conceitos que aumentam ou reduzem a percepção de valor.', [
                _field('keywords', 'Palavras que falam com o cliente', hint: 'Uma expressão por linha', lines: 4),
                _field('service_terms', 'Palavras que descrevem o serviço', hint: 'Uma palavra ou conceito por linha', lines: 4),
                _field('avoid_terms', 'Palavras e conceitos a evitar', hint: 'Uma palavra ou conceito por linha', lines: 5),
              ]),
              _section('Mensagens', 'A ideia que deve ficar na cabeça do proprietário.', [
                _field('master_message', 'Mensagem-mestra da marca', lines: 3),
                _field('commercial_message', 'Mensagem comercial complementar', lines: 6),
              ]),
              _field('notes', 'Observações internas', lines: 3),
              bizDropdown(
                label: 'Status',
                value: _status,
                items: const ['ativa', 'rascunho', 'arquivada'],
                labelOf: (item) => item == 'ativa' ? 'Ativa' : item == 'rascunho' ? 'Rascunho' : 'Arquivada',
                onChanged: (value) => setState(() => _status = value!),
              ),
            ],
          ),
        ),
      ),
    ),
    actions: [
      OutlinedButton.icon(
        onPressed: _copiarPromptParaIA,
        icon: const Icon(Icons.auto_awesome_rounded, size: 15),
        label: const Text('Copiar perguntas para IA'),
        style: OutlinedButton.styleFrom(
          foregroundColor: const Color(0xFFA78BFA),
          side: BorderSide(color: const Color(0xFFA78BFA).withValues(alpha: 0.4)),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
      ),
      const SizedBox(width: 8),
      TextButton(onPressed: _saving ? null : () => Navigator.pop(context), child: const Text('Cancelar')),
      FilledButton(onPressed: _saving ? null : _save, child: Text(_saving ? 'Salvando…' : 'Salvar marca')),
    ],
  );
}
