import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/network/convex_client.dart';
import '../../../core/widgets/touch_scale_effect.dart';
import '../data/business_leads.dart';
import 'alinhamento_theme.dart';

class TriforceMapsLeadExtractionScreen extends ConsumerStatefulWidget {
  final String? initialNiche;
  final String? initialCity;
  final String? initialMarketId;

  const TriforceMapsLeadExtractionScreen({
    super.key,
    this.initialNiche,
    this.initialCity,
    this.initialMarketId,
  });

  @override
  ConsumerState<TriforceMapsLeadExtractionScreen> createState() =>
      _TriforceMapsLeadExtractionScreenState();
}

class _TriforceMapsLeadExtractionScreenState
    extends ConsumerState<TriforceMapsLeadExtractionScreen> {
  /// Segmentos do mercado imobiliário alvo do ImobGrowth.
  static const _imobSegments = <String>[
    'Imobiliária',
    'Corretor de imóveis',
    'Construtora',
    'Incorporadora',
    'Loteadora',
    'Administradora de imóveis',
  ];

  final _cityController = TextEditingController();
  final Set<String> _segments = {'Imobiliária'};

  String? _selectedMarketId;

  bool _requireWhatsapp = true;
  bool _isSearching = false;
  bool _isImporting = false;

  List<Map<String, dynamic>> _searchResults = [];
  final Set<int> _selectedIndexes = {};

  @override
  void initState() {
    super.initState();
    final initialNiche = widget.initialNiche?.trim() ?? '';
    if (initialNiche.isNotEmpty) {
      final match = _imobSegments.where(
        (e) => e.toLowerCase() == initialNiche.toLowerCase(),
      );
      if (match.isNotEmpty) {
        _segments
          ..clear()
          ..add(match.first);
      }
    }
    if (widget.initialCity != null && widget.initialCity!.isNotEmpty) {
      _cityController.text = widget.initialCity!;
    }
    if (widget.initialMarketId != null && widget.initialMarketId!.isNotEmpty) {
      _selectedMarketId = widget.initialMarketId;
    }
  }

  @override
  void dispose() {
    _cityController.dispose();
    super.dispose();
  }

  Future<void> _searchPlaces() async {
    final city = _cityController.text.trim();

    if (city.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Informe a cidade (ex: Itapipoca - CE).'),
          backgroundColor: Color(0xFFEF4444),
        ),
      );
      return;
    }
    if (_segments.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Selecione ao menos um segmento imobiliário.'),
          backgroundColor: Color(0xFFEF4444),
        ),
      );
      return;
    }

    setState(() {
      _isSearching = true;
      _searchResults = [];
      _selectedIndexes.clear();
    });

    try {
      final convex = ref.read(convexClientProvider);
      final responses = await Future.wait(_segments.map((segment) async {
        final result = await convex.query('gt_leads:searchPlaces', {
          'niche': segment,
          'city': city,
          'query': '$segment em $city',
          'productId': 'imobgrowth',
          'requireWhatsapp': _requireWhatsapp,
        });
        return (result as List?)
                ?.map((e) => Map<String, dynamic>.from(e as Map))
                .toList() ??
            <Map<String, dynamic>>[];
      }));

      // Une os segmentos removendo duplicados (mesma empresa em buscas diferentes).
      final seen = <String>{};
      final list = <Map<String, dynamic>>[];
      for (final item in responses.expand((e) => e)) {
        final key = (item['googlePlaceId'] ?? '${item['name']}|${item['address']}')
            .toString();
        if (seen.add(key)) list.add(item);
      }

      final selected = <int>{};
      for (var i = 0; i < list.length; i++) {
        if (list[i]['alreadyImported'] != true) selected.add(i);
      }

      if (mounted) {
        setState(() {
          _searchResults = list;
          _selectedIndexes.addAll(selected);
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro na busca no Google Maps: $e'),
            backgroundColor: const Color(0xFFEF4444),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSearching = false);
    }
  }

  Future<void> _importSelected() async {
    if (_selectedIndexes.isEmpty) return;
    setState(() => _isImporting = true);

    try {
      final toImport = _selectedIndexes.map((i) => _searchResults[i]).toList();
      final convex = ref.read(convexClientProvider);

      // 1. Importa no CRM Global (gt_leads)
      final result = await convex.mutation('gt_leads:importBatch', {'leads': toImport});
      final imported = result?['imported'] ?? 0;
      final skipped = result?['skipped'] ?? 0;

      // 2. Registra também no CRM de Operação / Alinhamento se houver mercado vinculado
      if (_selectedMarketId != null) {
        final leadRepo = ref.read(businessLeadRepositoryProvider);
        for (final item in toImport) {
          try {
            await leadRepo.save({
              'name': item['name'] ?? 'Empresa Maps',
              'contact_name': item['name'] ?? '',
              'contact_phone': item['phone'] ?? '',
              'market_id': _selectedMarketId,
              'status': 'novo',
              'notes': 'Extraído via Google Maps · Cidade: ${_cityController.text.trim()} · Endereço: ${item['address'] ?? ''} · Site: ${item['website'] ?? 'Sem site'}',
            });
          } catch (_) {}
        }
        ref.invalidate(businessLeadsProvider);
      }

      if (mounted) {
        // Marca como importado visualmente
        setState(() {
          for (final idx in _selectedIndexes) {
            _searchResults[idx]['alreadyImported'] = true;
          }
          _selectedIndexes.clear();
        });

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: const Color(0xFF131722),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: const BorderSide(color: Color(0xFF10B981), width: 1.2),
            ),
            content: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: const Color(0xFF10B981).withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(Icons.check_circle_rounded, color: Color(0xFF10B981), size: 18),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    '🎉 $imported leads importados com sucesso para a Operação! ($skipped já existiam)',
                    style: alnText(12.5, weight: FontWeight.w700, color: Colors.white),
                  ),
                ),
              ],
            ),
            duration: const Duration(seconds: 4),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Falha ao importar leads: $e'),
            backgroundColor: const Color(0xFFEF4444),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isImporting = false);
    }
  }

  void _exportCsv() {
    if (_searchResults.isEmpty) return;
    final csv = StringBuffer();
    csv.writeln('Nome,Telefone,Endereço,Website,Instagram,Avaliação,Reviews,Link Maps,Nicho,Cidade');

    for (final lead in _searchResults) {
      final name = '"${(lead['name'] ?? '').toString().replaceAll('"', '""')}"';
      final phone = '"${(lead['phone'] ?? '').toString().replaceAll('"', '""')}"';
      final address = '"${(lead['address'] ?? '').toString().replaceAll('"', '""')}"';
      final website = '"${(lead['website'] ?? '').toString().replaceAll('"', '""')}"';
      final instagram = '"${(lead['instagram'] ?? '').toString().replaceAll('"', '""')}"';
      final rating = lead['rating'] ?? '';
      final count = lead['userRatingCount'] ?? '';
      final url = '"${(lead['googleMapsUri'] ?? '').toString().replaceAll('"', '""')}"';
      final niche = '"${(lead['niche'] ?? '').toString().replaceAll('"', '""')}"';
      final city = '"${(lead['city'] ?? '').toString().replaceAll('"', '""')}"';

      csv.writeln('$name,$phone,$address,$website,$instagram,$rating,$count,$url,$niche,$city');
    }

    Clipboard.setData(ClipboardData(text: csv.toString()));

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: const Color(0xFF131722),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: Color(0xFF00E5FF), width: 1.2),
        ),
        content: Row(
          children: [
            const Icon(Icons.table_chart_rounded, color: Color(0xFF00E5FF), size: 18),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Planilha CSV copiada para a Área de Transferência! Cole no Excel ou Google Sheets.',
                style: alnText(12, color: Colors.white, weight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _toggleSelect(int index) {
    setState(() {
      if (_selectedIndexes.contains(index)) {
        _selectedIndexes.remove(index);
      } else {
        _selectedIndexes.add(index);
      }
    });
  }

  void _toggleSelectAll() {
    final importable = <int>[];
    for (var i = 0; i < _searchResults.length; i++) {
      if (_searchResults[i]['alreadyImported'] != true) importable.add(i);
    }
    setState(() {
      if (importable.every(_selectedIndexes.contains)) {
        _selectedIndexes.removeAll(importable);
      } else {
        _selectedIndexes.addAll(importable);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      physics: const BouncingScrollPhysics(),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1300),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildTopHeroCard(),
              const SizedBox(height: 16),
              _buildSearchFilterCard(),
              const SizedBox(height: 20),
              if (_searchResults.isNotEmpty) ...[
                _buildMetricsBar(),
                const SizedBox(height: 16),
                _buildResultsTable(),
              ] else if (_isSearching)
                _buildSearchingPlaceholder()
              else
                _buildEmptyStatePlaceholder(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTopHeroCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: kAlnBorder),
        gradient: LinearGradient(
          colors: [
            const Color(0xFF6366F1).withValues(alpha: 0.08),
            kAlnSurface,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF00E5FF), Color(0xFF6366F1)],
              ),
              borderRadius: BorderRadius.circular(14),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF00E5FF).withValues(alpha: 0.3),
                  blurRadius: 14,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: const Icon(Icons.travel_explore_rounded, color: Colors.white, size: 28),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Text(
                      'Extração de Leads Imobiliários · ImobGrowth',
                      style: GoogleFonts.outfit(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        letterSpacing: -0.2,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                        color: const Color(0xFF00E5FF).withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: const Color(0xFF00E5FF).withValues(alpha: 0.4)),
                      ),
                      child: Text(
                        'GOOGLE PLACES API',
                        style: GoogleFonts.inter(
                          color: const Color(0xFF00E5FF),
                          fontSize: 9.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'Prospecção do ImobGrowth: digite a cidade e extraia imobiliárias, corretores e construtoras em tempo real (telefones, WhatsApp, avaliações e websites) para alimentar seu pipeline.',
                  style: GoogleFonts.inter(color: kAlnTextSec, fontSize: 12.5),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSegmentChip(String segment) {
    final active = _segments.contains(segment);
    return TouchScaleEffect(
      onTap: () => setState(() {
        if (active) {
          _segments.remove(segment);
        } else {
          _segments.add(segment);
        }
      }),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: active
              ? const Color(0xFF6366F1).withValues(alpha: 0.18)
              : Colors.white.withValues(alpha: 0.04),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: active ? const Color(0xFF818CF8) : kAlnBorder,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              active ? Icons.check_circle_rounded : Icons.circle_outlined,
              size: 14,
              color: active ? const Color(0xFF818CF8) : kAlnTextSec,
            ),
            const SizedBox(width: 6),
            Text(
              segment,
              style: alnText(
                11.5,
                weight: active ? FontWeight.w700 : FontWeight.w500,
                color: active ? Colors.white : kAlnTextSec,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSearchFilterCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: kAlnBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Definir Alvo de Prospecção',
            style: GoogleFonts.outfit(
              color: Colors.white,
              fontSize: 15,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 16),

          Text('Cidade / Região:', style: alnText(12, weight: FontWeight.w700)),
          const SizedBox(height: 6),
          TextField(
            controller: _cityController,
            style: alnText(13),
            autofocus: true,
            decoration: _inputDecoration(
              'Ex: Itapipoca - CE, Fortaleza - CE, São Paulo - SP...',
              prefixIcon: Icons.location_on_rounded,
              prefixColor: const Color(0xFF22D3EE),
            ),
            onSubmitted: (_) => _searchPlaces(),
          ),
          const SizedBox(height: 14),

          Text('Segmentos imobiliários:', style: alnText(12, weight: FontWeight.w700)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final segment in _imobSegments)
                _buildSegmentChip(segment),
            ],
          ),
          const SizedBox(height: 14),

          // Filtros e Botão de Ação
          Row(
            children: [
              // Filtro: Apenas com WhatsApp
              TouchScaleEffect(
                onTap: () => setState(() => _requireWhatsapp = !_requireWhatsapp),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 140),
                  padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                  decoration: BoxDecoration(
                    color: _requireWhatsapp
                        ? const Color(0xFF22C55E).withValues(alpha: 0.15)
                        : Colors.white.withValues(alpha: 0.04),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: _requireWhatsapp ? const Color(0xFF22C55E) : kAlnBorder,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        _requireWhatsapp ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded,
                        size: 15,
                        color: _requireWhatsapp ? const Color(0xFF22C55E) : kAlnTextSec,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'Com WhatsApp/Telefone',
                        style: alnText(
                          11.5,
                          weight: _requireWhatsapp ? FontWeight.w700 : FontWeight.w500,
                          color: _requireWhatsapp ? Colors.white : kAlnTextSec,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const Spacer(),

              // Botão Principal Extrair Leads
              FilledButton.icon(
                onPressed: _isSearching ? null : _searchPlaces,
                icon: _isSearching
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : const Icon(Icons.travel_explore_rounded, size: 18),
                label: Text(
                  _isSearching ? 'Extraindo do Maps...' : 'Extrair Leads no Maps',
                  style: GoogleFonts.inter(fontWeight: FontWeight.bold, fontSize: 13),
                ),
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF6366F1),
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMetricsBar() {
    final total = _searchResults.length;
    final comTelefone = _searchResults.where((e) => (e['phone'] ?? '').toString().isNotEmpty).length;
    final semSite = _searchResults.where((e) => (e['website'] ?? '').toString().isEmpty).length;
    final jaImportados = _searchResults.where((e) => e['alreadyImported'] == true).length;
    final selecionados = _selectedIndexes.length;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: kAlnBorder),
      ),
      child: Row(
        children: [
          _buildMetricBadge('Total Extraído', '$total', const Color(0xFF818CF8)),
          const SizedBox(width: 16),
          _buildMetricBadge('Com WhatsApp/Tel', '$comTelefone', const Color(0xFF22C55E)),
          const SizedBox(width: 16),
          _buildMetricBadge('Sem Website', '$semSite', const Color(0xFFF59E0B)),
          const SizedBox(width: 16),
          _buildMetricBadge('Já no CRM', '$jaImportados', kAlnTextSec),
          const Spacer(),

          // Ações em lote
          OutlinedButton.icon(
            onPressed: _exportCsv,
            icon: const Icon(Icons.file_download_outlined, size: 16),
            label: const Text('Exportar Planilha (CSV)'),
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.white,
              side: const BorderSide(color: kAlnBorder),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            ),
          ),
          const SizedBox(width: 10),
          FilledButton.icon(
            onPressed: (_isImporting || selecionados == 0) ? null : _importSelected,
            icon: _isImporting
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                  )
                : const Icon(Icons.add_task_rounded, size: 16),
            label: Text(
              _isImporting
                  ? 'Importando...'
                  : 'Importar $selecionados para o CRM',
              style: GoogleFonts.inter(fontWeight: FontWeight.bold),
            ),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF10B981),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMetricBadge(String label, String value, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(
          '$label: ',
          style: GoogleFonts.inter(color: kAlnTextSec, fontSize: 12),
        ),
        Text(
          value,
          style: GoogleFonts.inter(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold),
        ),
      ],
    );
  }

  Widget _buildResultsTable() {
    final importableIndexes = <int>[];
    for (var i = 0; i < _searchResults.length; i++) {
      if (_searchResults[i]['alreadyImported'] != true) importableIndexes.add(i);
    }
    final allSelected = importableIndexes.isNotEmpty &&
        importableIndexes.every(_selectedIndexes.contains);

    return Container(
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: kAlnBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header da Lista
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: kAlnBorder)),
            ),
            child: Row(
              children: [
                Checkbox(
                  value: allSelected,
                  onChanged: importableIndexes.isEmpty ? null : (_) => _toggleSelectAll(),
                  activeColor: const Color(0xFF6366F1),
                  side: const BorderSide(color: kAlnBorder),
                ),
                const SizedBox(width: 6),
                Text(
                  'Empresas Encontradas no Google Maps (${_searchResults.length})',
                  style: GoogleFonts.outfit(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold),
                ),
                const Spacer(),
                TextButton(
                  onPressed: importableIndexes.isEmpty ? null : _toggleSelectAll,
                  child: Text(
                    allSelected ? 'Desmarcar todos' : 'Selecionar novos (${importableIndexes.length})',
                    style: GoogleFonts.inter(color: const Color(0xFF818CF8), fontSize: 12),
                  ),
                ),
              ],
            ),
          ),

          // Lista de Cards
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: _searchResults.length,
            separatorBuilder: (context, index) => const Divider(color: Color(0xFF272B3C), height: 1),
            itemBuilder: (context, index) {
              final lead = _searchResults[index];
              final isSelected = _selectedIndexes.contains(index);
              final alreadyImported = lead['alreadyImported'] == true;
              final name = lead['name']?.toString() ?? 'Sem nome';
              final address = lead['address']?.toString() ?? '';
              final phone = lead['phone']?.toString() ?? '';
              final website = lead['website']?.toString() ?? '';
              final rating = lead['rating'];
              final userRatings = lead['userRatingCount'];
              final mapsUri = lead['googleMapsUri']?.toString() ?? '';

              return Container(
                color: isSelected
                    ? const Color(0xFF6366F1).withValues(alpha: 0.08)
                    : Colors.transparent,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Checkbox(
                      value: isSelected,
                      onChanged: alreadyImported ? null : (_) => _toggleSelect(index),
                      activeColor: const Color(0xFF6366F1),
                      side: const BorderSide(color: kAlnBorder),
                    ),
                    const SizedBox(width: 8),

                    // Informações principais
                    Expanded(
                      flex: 4,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  name,
                                  style: GoogleFonts.outfit(
                                    color: Colors.white,
                                    fontSize: 14,
                                    fontWeight: FontWeight.bold,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              if (alreadyImported)
                                Container(
                                  margin: const EdgeInsets.only(left: 8),
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.08),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Text(
                                    'JÁ NO CRM',
                                    style: GoogleFonts.inter(color: kAlnTextSec, fontSize: 9.5, fontWeight: FontWeight.bold),
                                  ),
                                ),
                            ],
                          ),
                          if (address.isNotEmpty) ...[
                            const SizedBox(height: 3),
                            Row(
                              children: [
                                const Icon(Icons.place_outlined, size: 12, color: kAlnTextSec),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: Text(
                                    address,
                                    style: GoogleFonts.inter(color: kAlnTextSec, fontSize: 11.5),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 14),

                    // Avaliações Google
                    SizedBox(
                      width: 120,
                      child: rating != null
                          ? Row(
                              children: [
                                const Icon(Icons.star_rounded, size: 15, color: Color(0xFFFBBF24)),
                                const SizedBox(width: 4),
                                Text(
                                  '$rating',
                                  style: GoogleFonts.inter(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                                ),
                                if (userRatings != null) ...[
                                  const SizedBox(width: 3),
                                  Text(
                                    '($userRatings)',
                                    style: GoogleFonts.inter(color: kAlnTextSec, fontSize: 11),
                                  ),
                                ],
                              ],
                            )
                          : Text('Sem notas', style: GoogleFonts.inter(color: kAlnTextSec, fontSize: 11)),
                    ),
                    const SizedBox(width: 14),

                    // Telefone / WhatsApp
                    SizedBox(
                      width: 170,
                      child: phone.isNotEmpty
                          ? InkWell(
                              onTap: () {
                                final clean = phone.replaceAll(RegExp(r'[^0-9]'), '');
                                launchUrl(Uri.parse('https://wa.me/55$clean'));
                              },
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(4),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF22C55E).withValues(alpha: 0.15),
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(Icons.phone_rounded, size: 12, color: Color(0xFF22C55E)),
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      phone,
                                      style: GoogleFonts.inter(
                                        color: const Color(0xFF22C55E),
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            )
                          : Text('Sem telefone', style: GoogleFonts.inter(color: kAlnTextSec, fontSize: 11.5)),
                    ),
                    const SizedBox(width: 14),

                    // Website ou Badge Sem Site
                    SizedBox(
                      width: 130,
                      child: website.isNotEmpty
                          ? InkWell(
                              onTap: () => launchUrl(Uri.parse(website.startsWith('http') ? website : 'https://$website')),
                              child: Row(
                                children: [
                                  const Icon(Icons.language_rounded, size: 13, color: Color(0xFF818CF8)),
                                  const SizedBox(width: 5),
                                  Expanded(
                                    child: Text(
                                      website.replaceAll(RegExp(r'^https?://(www\.)?'), ''),
                                      style: GoogleFonts.inter(
                                        color: const Color(0xFF818CF8),
                                        fontSize: 11.5,
                                        decoration: TextDecoration.underline,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            )
                          : Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF59E0B).withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                '⚠️ SEM WEBSITE',
                                style: GoogleFonts.inter(
                                  color: const Color(0xFFF59E0B),
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                    ),
                    const SizedBox(width: 12),

                    // Instagram (Perfil detectado ou botão de busca direta)
                    () {
                      String? igHandle = lead['instagram']?.toString();
                      if (igHandle == null || igHandle.isEmpty) {
                        if (website.contains('instagram.com/')) {
                          final match = RegExp(r'instagram\.com\/([a-zA-Z0-9._]+)').firstMatch(website);
                          if (match != null && match.group(1) != null) {
                            final handle = match.group(1)!.replaceAll('/', '');
                            if (!['p', 'reel', 'stories', 'explore', 'direct'].contains(handle.toLowerCase())) {
                              igHandle = '@$handle';
                            }
                          }
                        }
                      }

                      return SizedBox(
                        width: 125,
                        child: igHandle != null && igHandle.isNotEmpty
                            ? InkWell(
                                onTap: () {
                                  final clean = igHandle!.replaceAll('@', '');
                                  launchUrl(Uri.parse('https://instagram.com/$clean'));
                                },
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3.5),
                                  decoration: BoxDecoration(
                                    gradient: const LinearGradient(
                                      colors: [Color(0xFF833AB4), Color(0xFFFD1D1D), Color(0xFFF77737)],
                                    ),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(Icons.camera_alt_rounded, size: 12, color: Colors.white),
                                      const SizedBox(width: 4),
                                      Expanded(
                                        child: Text(
                                          igHandle,
                                          style: GoogleFonts.inter(
                                            color: Colors.white,
                                            fontSize: 11,
                                            fontWeight: FontWeight.bold,
                                          ),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              )
                            : InkWell(
                                onTap: () {
                                  final city = lead['city']?.toString() ?? _cityController.text.trim();
                                  final query = Uri.encodeComponent('site:instagram.com "$name" "$city"');
                                  launchUrl(Uri.parse('https://www.google.com/search?q=$query'));
                                },
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3.5),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFE1306C).withValues(alpha: 0.1),
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(color: const Color(0xFFE1306C).withValues(alpha: 0.3)),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(Icons.search_rounded, size: 12, color: Color(0xFFE1306C)),
                                      const SizedBox(width: 4),
                                      Text(
                                        'Buscar Insta',
                                        style: GoogleFonts.inter(
                                          color: const Color(0xFFE1306C),
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                      );
                    }(),
                    const SizedBox(width: 10),

                    // Botão Ver no Google Maps
                    if (mapsUri.isNotEmpty)
                      IconButton(
                        icon: const Icon(Icons.open_in_new_rounded, size: 16, color: kAlnTextSec),
                        tooltip: 'Ver no Google Maps',
                        onPressed: () => launchUrl(Uri.parse(mapsUri)),
                      ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildSearchingPlaceholder() {
    return Container(
      padding: const EdgeInsets.all(48),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: kAlnBorder),
      ),
      child: Center(
        child: Column(
          children: [
            const SizedBox(
              width: 38,
              height: 38,
              child: CircularProgressIndicator(strokeWidth: 3, color: Color(0xFF6366F1)),
            ),
            const SizedBox(height: 18),
            Text(
              'Pesquisando e extraindo empresas no Google Maps...',
              style: GoogleFonts.outfit(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            Text(
              'Aguarde enquanto consultamos o Google Places API para a região selecionada.',
              style: GoogleFonts.inter(color: kAlnTextSec, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyStatePlaceholder() {
    return Container(
      padding: const EdgeInsets.all(48),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: kAlnBorder),
      ),
      child: Center(
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFF6366F1).withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.place_rounded, size: 36, color: Color(0xFF818CF8)),
            ),
            const SizedBox(height: 16),
            Text(
              'Nenhum lead extraído no momento',
              style: GoogleFonts.outfit(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            Text(
              'Digite a cidade, escolha os segmentos imobiliários e clique em "Extrair Leads no Maps".',
              style: GoogleFonts.inter(color: kAlnTextSec, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }

  InputDecoration _inputDecoration(String hint, {IconData? prefixIcon, Color? prefixColor}) {
    return InputDecoration(
      hintText: hint,
      hintStyle: GoogleFonts.inter(color: kAlnTextSec, fontSize: 12),
      prefixIcon: prefixIcon != null ? Icon(prefixIcon, size: 18, color: prefixColor ?? kAlnTextSec) : null,
      filled: true,
      fillColor: const Color(0xFF0E0F14),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: Color(0xFF272B3C)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: Color(0xFF272B3C)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: Color(0xFF818CF8), width: 1.5),
      ),
    );
  }
}
