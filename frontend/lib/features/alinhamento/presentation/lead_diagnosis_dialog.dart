import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/business_leads.dart';
import 'alinhamento_theme.dart';
import 'business_widgets.dart';

Future<void> showLeadDiagnosisDialog(
  BuildContext context, {
  required LeadRow lead,
  VoidCallback? onSaved,
}) =>
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => LeadDiagnosisDialog(lead: lead, onSaved: onSaved),
    );

class LeadDiagnosisDialog extends ConsumerStatefulWidget {
  final LeadRow lead;
  final VoidCallback? onSaved;
  const LeadDiagnosisDialog({super.key, required this.lead, this.onSaved});

  @override
  ConsumerState<LeadDiagnosisDialog> createState() => _LeadDiagnosisDialogState();
}

class _AcquisitionChannelItem {
  String name;
  final TextEditingController contactsCtrl;
  final TextEditingController conversionCtrl;

  _AcquisitionChannelItem({
    required this.name,
    String contacts = '',
    String conversion = '',
  })  : contactsCtrl = TextEditingController(text: contacts),
        conversionCtrl = TextEditingController(text: conversion);

  void dispose() {
    contactsCtrl.dispose();
    conversionCtrl.dispose();
  }

  int get contacts => int.tryParse(contactsCtrl.text.trim()) ?? 0;
  double get conversion => double.tryParse(conversionCtrl.text.trim().replaceAll(',', '.')) ?? 0.0;
  double get estimatedClients => contacts * (conversion / 100.0);
}

class _LeadDiagnosisDialogState extends ConsumerState<LeadDiagnosisDialog> {
  late final Map<String, TextEditingController> _controllers;
  late final List<_AcquisitionChannelItem> _acquisitionChannels;
  late final Set<String> _disabledSections;
  int _activeSectionIndex = 0;
  bool _busy = false;
  String? _error;

  static const _presetChannels = [
    'Instagram Orgânico',
    'Tráfego Pago (Meta / Instagram)',
    'Tráfego Pago (Google Ads)',
    'Indicação de Clientes (Boca a Boca)',
    'WhatsApp Ativo / Prospecção',
    'Google Meu Negócio / Site',
    'Ponto Físico / Fachada / Balcão',
    'Parcerias / Influenciadores',
    'Eventos / Ações Locais',
  ];

  @override
  void initState() {
    super.initState();
    final d = leadRow(widget.lead['diagnosis']);
    _controllers = {};

    _disabledSections = <String>{};
    final disabledRaw = d['disabled_sections'];
    if (disabledRaw is List) {
      for (final item in disabledRaw) {
        if (item != null) _disabledSections.add(item.toString());
      }
    } else {
      for (final sec in LeadDiagnosis.secoes) {
        final secData = leadRow(d[sec.id]);
        if (secData['disabled'] == true) {
          _disabledSections.add(sec.id);
        }
      }
    }

    for (final sec in LeadDiagnosis.secoes) {
      final secData = leadRow(d[sec.id]);
      for (final p in sec.perguntas) {
        _controllers['${sec.id}_${p.key}'] =
            TextEditingController(text: '${secData[p.key] ?? ''}');
      }
    }

    _acquisitionChannels = [];
    final receitaData = leadRow(d['receita']);
    final rawItems = receitaData['acquisition_channel_items'];
    if (rawItems is List && rawItems.isNotEmpty) {
      for (final item in rawItems) {
        if (item is Map) {
          final name = '${item['name'] ?? ''}'.trim();
          if (name.isNotEmpty) {
            final ch = _AcquisitionChannelItem(
              name: name,
              contacts: '${item['contacts'] ?? ''}',
              conversion: '${item['conversion'] ?? ''}',
            );
            ch.contactsCtrl.addListener(_onChannelChanged);
            ch.conversionCtrl.addListener(_onChannelChanged);
            _acquisitionChannels.add(ch);
          }
        }
      }
    } else {
      // Fallback para leads que já tinham texto salvo
      final legacyChannels = '${receitaData['acquisition_channels'] ?? ''}'.trim();
      final leadContacts = '${widget.lead['monthly_contacts'] ?? ''}'.trim();
      final leadConversion = '${widget.lead['conversion_rate'] ?? ''}'.trim();
      if (legacyChannels.isNotEmpty) {
        final parts = legacyChannels
            .split(RegExp(r'[,;•\n]+'))
            .map((s) => s.trim())
            .where((s) => s.isNotEmpty)
            .toList();
        for (int i = 0; i < parts.length; i++) {
          final ch = _AcquisitionChannelItem(
            name: parts[i],
            contacts: parts.length == 1 ? leadContacts : '',
            conversion: parts.length == 1 ? leadConversion : '',
          );
          ch.contactsCtrl.addListener(_onChannelChanged);
          ch.conversionCtrl.addListener(_onChannelChanged);
          _acquisitionChannels.add(ch);
        }
      }
    }
  }

  void _onChannelChanged() {
    setState(() {});
  }

  void _addChannel(String name) {
    final clean = name.trim();
    if (clean.isEmpty) return;
    if (_acquisitionChannels.any((c) => c.name.toLowerCase() == clean.toLowerCase())) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('O canal "$clean" já foi adicionado.', style: alnText(12)),
          backgroundColor: const Color(0xFFEF4444),
          duration: const Duration(seconds: 2),
        ),
      );
      return;
    }
    final ch = _AcquisitionChannelItem(name: clean);
    ch.contactsCtrl.addListener(_onChannelChanged);
    ch.conversionCtrl.addListener(_onChannelChanged);
    setState(() {
      _acquisitionChannels.add(ch);
    });
  }

  void _removeChannel(_AcquisitionChannelItem ch) {
    ch.contactsCtrl.removeListener(_onChannelChanged);
    ch.conversionCtrl.removeListener(_onChannelChanged);
    ch.dispose();
    setState(() {
      _acquisitionChannels.remove(ch);
    });
  }

  Future<void> _showCreateChannelDialog() async {
    final ctrl = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF13151D),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: Color(0xFF8B5CF6)),
        ),
        title: Row(
          children: [
            const Icon(Icons.add_circle_outline_rounded, color: kBizCyan, size: 20),
            const SizedBox(width: 8),
            Text('Criar Novo Canal', style: alnText(16, weight: FontWeight.w800)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Como chegam novos clientes para esse negócio?',
              style: alnText(12, color: kAlnTextSec),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: ctrl,
              autofocus: true,
              style: alnText(14),
              decoration: InputDecoration(
                hintText: 'Ex.: TikTok, Prospecção Direta, Panfletagem...',
                filled: true,
                fillColor: const Color(0xFF0F1117),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: const BorderSide(color: Colors.white12),
                ),
                focusedBorder: const OutlineInputBorder(
                  borderRadius: BorderRadius.all(Radius.circular(8)),
                  borderSide: BorderSide(color: kBizCyan),
                ),
              ),
              onSubmitted: (val) {
                if (val.trim().isNotEmpty) {
                  Navigator.pop(ctx, val.trim());
                }
              },
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('Cancelar', style: alnText(13, color: kAlnTextSec)),
          ),
          FilledButton(
            onPressed: () {
              final text = ctrl.text.trim();
              if (text.isNotEmpty) Navigator.pop(ctx, text);
            },
            style: FilledButton.styleFrom(backgroundColor: kBizCyan, foregroundColor: Colors.black),
            child: Text('Adicionar Canal', style: alnText(13, weight: FontWeight.w800, color: Colors.black)),
          ),
        ],
      ),
    );

    if (name != null && name.trim().isNotEmpty) {
      _addChannel(name);
    }
  }

  int get _totalContacts => _acquisitionChannels.fold(0, (sum, c) => sum + c.contacts);
  double get _totalEstimatedClients => _acquisitionChannels.fold(0.0, (sum, c) => sum + c.estimatedClients);
  double get _weightedAverageConversion =>
      _totalContacts > 0 ? (_totalEstimatedClients / _totalContacts) * 100.0 : 0.0;

  @override
  void dispose() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    for (final ch in _acquisitionChannels) {
      ch.contactsCtrl.removeListener(_onChannelChanged);
      ch.conversionCtrl.removeListener(_onChannelChanged);
      ch.dispose();
    }
    super.dispose();
  }

  int _countFilledQuestions() {
    int count = 0;
    for (final sec in LeadDiagnosis.secoes) {
      if (_disabledSections.contains(sec.id)) continue;
      for (final p in sec.perguntas) {
        if (p.key == 'acquisition_channels') {
          if (_acquisitionChannels.any((c) => c.contacts > 0 || c.name.isNotEmpty)) {
            count++;
          }
        } else {
          final text = _controllers['${sec.id}_${p.key}']?.text.trim() ?? '';
          if (text.isNotEmpty) count++;
        }
      }
    }
    return count;
  }

  bool _isSectionFilled(dynamic sec) {
    if (_disabledSections.contains(sec.id)) return false;
    for (final p in sec.perguntas) {
      if (p.key == 'acquisition_channels') {
        if (!_acquisitionChannels.any((c) => c.contacts > 0 || c.name.isNotEmpty)) {
          return false;
        }
      } else {
        final text = _controllers['${sec.id}_${p.key}']?.text.trim() ?? '';
        if (text.isEmpty) return false;
      }
    }
    return true;
  }

  Future<void> _saveDiagnosis() async {
    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      final updatedDiagnosis = <String, dynamic>{};
      for (final sec in LeadDiagnosis.secoes) {
        final secMap = <String, dynamic>{};
        for (final p in sec.perguntas) {
          secMap[p.key] = _controllers['${sec.id}_${p.key}']?.text.trim() ?? '';
        }
        secMap['disabled'] = _disabledSections.contains(sec.id);
        updatedDiagnosis[sec.id] = secMap;
      }
      updatedDiagnosis['disabled_sections'] = _disabledSections.toList();

      // Persiste os canais estruturados e sintetiza campos legados
      final receitaMap = Map<String, dynamic>.from(updatedDiagnosis['receita'] as Map? ?? {});
      receitaMap['acquisition_channel_items'] = _acquisitionChannels.map((c) => {
        'name': c.name,
        'contacts': c.contactsCtrl.text.trim(),
        'conversion': c.conversionCtrl.text.trim(),
      }).toList();
      receitaMap['acquisition_channels'] = _acquisitionChannels.map((c) => c.name).join(', ');
      receitaMap['monthly_contacts_text'] = _totalContacts > 0 ? '$_totalContacts contatos/mês' : '';
      receitaMap['conversion_text'] = _weightedAverageConversion > 0
          ? '${_weightedAverageConversion.toStringAsFixed(1)}%'
          : '';
      receitaMap['disabled'] = _disabledSections.contains('receita');
      updatedDiagnosis['receita'] = receitaMap;

      final payload = {
        'id': widget.lead['id'],
        'revision': widget.lead['revision'],
        'name': widget.lead['name'],
        'contact_name': widget.lead['contact_name'],
        'contact_phone': widget.lead['contact_phone'],
        'contact_email': widget.lead['contact_email'],
        'market_id': widget.lead['market_id'],
        'status': widget.lead['status'] == 'novo' ? 'diagnostico' : widget.lead['status'],
        'monthly_contacts': _totalContacts > 0 ? _totalContacts : widget.lead['monthly_contacts'],
        'conversion_rate': _weightedAverageConversion > 0
            ? double.parse(_weightedAverageConversion.toStringAsFixed(1))
            : widget.lead['conversion_rate'],
        'average_ticket': widget.lead['average_ticket'],
        'diagnosis': updatedDiagnosis,
        'simulation': widget.lead['simulation'] ?? {},
        'notes': widget.lead['notes'] ?? '',
      };

      await ref.read(businessLeadRepositoryProvider).save(payload);
      if (mounted) {
        final activeSections = LeadDiagnosis.secoes.where((s) => !_disabledSections.contains(s.id)).toList();
        final totalQuestions = activeSections.fold<int>(0, (sum, s) => sum + s.perguntas.length);
        final isComplete = totalQuestions > 0 && _countFilledQuestions() >= totalQuestions;

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isComplete
                  ? '🎉 Diagnóstico 100% CONCLUÍDO e salvo com sucesso!'
                  : 'Diagnóstico salvo com sucesso!',
              style: alnText(12, weight: FontWeight.w700),
            ),
            backgroundColor: isComplete ? const Color(0xFF10B981) : const Color(0xFF6366F1),
            duration: const Duration(seconds: 3),
          ),
        );

        widget.onSaved?.call();
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e.toString().replaceAll('Exception:', '').trim();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final activeSections = LeadDiagnosis.secoes.where((s) => !_disabledSections.contains(s.id)).toList();
    final totalQuestions = activeSections.fold<int>(
      0,
      (sum, s) => sum + s.perguntas.length,
    );
    final filledQuestions = _countFilledQuestions();
    final progressPct = totalQuestions > 0 ? (filledQuestions / totalQuestions).clamp(0.0, 1.0) : 1.0;
    final isComplete = totalQuestions > 0 && filledQuestions >= totalQuestions;
    final currentSection = LeadDiagnosis.secoes[_activeSectionIndex];
    final isSectionDisabled = _disabledSections.contains(currentSection.id);

    return Dialog.fullscreen(
      backgroundColor: const Color(0xFF0B0C10),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: const Color(0xFF13151D),
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: _busy ? null : () => Navigator.pop(context),
          ),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: (isComplete ? const Color(0xFF10B981) : const Color(0xFF8B5CF6)).withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: (isComplete ? const Color(0xFF10B981) : const Color(0xFF8B5CF6)).withValues(alpha: 0.4)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(isComplete ? Icons.check_circle_rounded : Icons.analytics_outlined, size: 14, color: isComplete ? const Color(0xFF10B981) : const Color(0xFFA78BFA)),
                    const SizedBox(width: 6),
                    Text(
                      isComplete ? 'DIAGNÓSTICO CONCLUÍDO' : 'DIAGNÓSTICO ESTRATÉGICO',
                      style: alnText(11, weight: FontWeight.w800, color: isComplete ? const Color(0xFF10B981) : const Color(0xFFA78BFA)),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  '${widget.lead['name']}',
                  style: alnText(16, weight: FontWeight.w800),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          actions: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
              child: FilledButton.icon(
                onPressed: _busy ? null : _saveDiagnosis,
                style: FilledButton.styleFrom(
                  backgroundColor: isComplete ? const Color(0xFF10B981) : kBizCyan,
                  foregroundColor: Colors.black,
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                ),
                icon: _busy
                    ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black))
                    : const Icon(Icons.save_rounded, size: 16),
                label: Text(
                  isComplete ? 'Concluir & Salvar' : 'Salvar Diagnóstico',
                  style: alnText(12, weight: FontWeight.w800, color: Colors.black),
                ),
              ),
            ),
          ],
        ),
        body: Column(
          children: [
            // Barra de Progresso e Métricas com respiro lateral
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 14),
              decoration: BoxDecoration(
                color: const Color(0xFF13151D).withValues(alpha: 0.8),
                border: const Border(bottom: BorderSide(color: Colors.white12)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              'Completude do Diagnóstico: ',
                              style: alnText(12, color: kAlnTextSec),
                            ),
                            Text(
                              '$filledQuestions / $totalQuestions respostas (${(progressPct * 100).toInt()}%)',
                              style: alnText(12, weight: FontWeight.w800, color: isComplete ? const Color(0xFF10B981) : kBizCyan),
                            ),
                            if (isComplete) ...[
                              const SizedBox(width: 10),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF10B981).withValues(alpha: 0.2),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(color: const Color(0xFF10B981)),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.check_circle_rounded, size: 13, color: Color(0xFF10B981)),
                                    const SizedBox(width: 4),
                                    Text(
                                      'CONCLUÍDO',
                                      style: alnText(10, weight: FontWeight.w900, color: const Color(0xFF10B981)),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                            if (_disabledSections.isNotEmpty) ...[
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFEF4444).withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text(
                                  '${_disabledSections.length} dimensão(ões) desativada(s)',
                                  style: alnText(10, weight: FontWeight.w700, color: const Color(0xFFFCA5A5)),
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 6),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: progressPct,
                            minHeight: 6,
                            backgroundColor: Colors.white10,
                            valueColor: AlwaysStoppedAnimation<Color>(isComplete ? const Color(0xFF10B981) : kBizCyan),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 24),
                  // Seletor rápido de Seções com status verde para preenchidas
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (int i = 0; i < LeadDiagnosis.secoes.length; i++) ...[
                          Builder(
                            builder: (context) {
                              final sec = LeadDiagnosis.secoes[i];
                              final isSecDisabled = _disabledSections.contains(sec.id);
                              final isSecFilled = _isSectionFilled(sec);
                              final isSelected = _activeSectionIndex == i;

                              Color chipBg = Colors.transparent;
                              Color chipBorder = Colors.white12;
                              Color chipText = Colors.white70;

                              if (isSecDisabled) {
                                chipBg = const Color(0xFFEF4444).withValues(alpha: 0.1);
                                chipBorder = const Color(0xFFEF4444).withValues(alpha: 0.4);
                                chipText = const Color(0xFFFCA5A5);
                              } else if (isSecFilled) {
                                chipBg = isSelected
                                    ? const Color(0xFF10B981).withValues(alpha: 0.3)
                                    : const Color(0xFF10B981).withValues(alpha: 0.15);
                                chipBorder = const Color(0xFF10B981);
                                chipText = const Color(0xFF34D399);
                              } else if (isSelected) {
                                chipBg = const Color(0xFF8B5CF6).withValues(alpha: 0.35);
                                chipBorder = const Color(0xFF8B5CF6);
                                chipText = Colors.white;
                              }

                              return Padding(
                                padding: const EdgeInsets.only(left: 6),
                                child: ChoiceChip(
                                  label: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      if (isSecFilled && !isSecDisabled) ...[
                                        const Icon(Icons.check_rounded, size: 14, color: Color(0xFF10B981)),
                                        const SizedBox(width: 4),
                                      ],
                                      Text(
                                        '${sec.numero} ${sec.titulo}',
                                        style: alnText(11.5, weight: (isSelected || isSecFilled) ? FontWeight.w700 : FontWeight.w500, color: chipText),
                                      ),
                                      if (isSecDisabled) ...[
                                        const SizedBox(width: 5),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFFEF4444).withValues(alpha: 0.25),
                                            borderRadius: BorderRadius.circular(4),
                                            border: Border.all(color: const Color(0xFFEF4444).withValues(alpha: 0.5)),
                                          ),
                                          child: Text(
                                            'OFF',
                                            style: alnText(8, weight: FontWeight.w800, color: const Color(0xFFFCA5A5)),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                  selected: isSelected,
                                  selectedColor: chipBg,
                                  backgroundColor: chipBg,
                                  side: BorderSide(color: chipBorder),
                                  onSelected: (_) => setState(() => _activeSectionIndex = i),
                                ),
                              );
                            },
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),

            if (_error != null)
              Container(
                margin: const EdgeInsets.all(16),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFEF4444).withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFEF4444).withValues(alpha: 0.3)),
                ),
                child: Text(_error!, style: alnText(12, color: const Color(0xFFFCA5A5))),
              ),

            // Conteúdo Central da Seção
            Expanded(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 900),
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(24, 20, 24, 40),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Cabeçalho da Seção Estilizado com Switch de Ativação
                        Container(
                          padding: const EdgeInsets.all(18),
                          decoration: BoxDecoration(
                            color: const Color(0xFF13151D),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: isSectionDisabled
                                  ? const Color(0xFFEF4444).withValues(alpha: 0.4)
                                  : const Color(0xFF8B5CF6).withValues(alpha: 0.3),
                            ),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                currentSection.numero,
                                style: alnText(
                                  24,
                                  weight: FontWeight.w900,
                                  color: isSectionDisabled ? Colors.white30 : const Color(0xFFA78BFA),
                                ),
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Text(
                                          currentSection.titulo,
                                          style: alnText(
                                            18,
                                            weight: FontWeight.w900,
                                            color: isSectionDisabled ? Colors.white60 : Colors.white,
                                          ),
                                        ),
                                        if (isSectionDisabled) ...[
                                          const SizedBox(width: 8),
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                            decoration: BoxDecoration(
                                              color: const Color(0xFFEF4444).withValues(alpha: 0.15),
                                              borderRadius: BorderRadius.circular(6),
                                              border: Border.all(color: const Color(0xFFEF4444).withValues(alpha: 0.4)),
                                            ),
                                            child: Text(
                                              'SEÇÃO DESATIVADA NESTE LEAD',
                                              style: alnText(10, weight: FontWeight.w800, color: const Color(0xFFFCA5A5)),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      currentSection.subtitulo,
                                      style: alnText(13, color: kAlnTextSec),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 12),
                              // Toggle de Ativação da Dimensão
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF0F1117),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: isSectionDisabled
                                        ? const Color(0xFFEF4444).withValues(alpha: 0.5)
                                        : const Color(0xFF10B981).withValues(alpha: 0.4),
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      isSectionDisabled ? Icons.visibility_off_outlined : Icons.check_circle_outline_rounded,
                                      size: 15,
                                      color: isSectionDisabled ? const Color(0xFFFCA5A5) : const Color(0xFF10B981),
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      isSectionDisabled ? 'Desativada' : 'Ativada',
                                      style: alnText(
                                        12,
                                        weight: FontWeight.w800,
                                        color: isSectionDisabled ? const Color(0xFFFCA5A5) : const Color(0xFF10B981),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Switch(
                                      value: !isSectionDisabled,
                                      activeThumbColor: const Color(0xFF10B981),
                                      inactiveThumbColor: const Color(0xFFEF4444),
                                      inactiveTrackColor: const Color(0xFFEF4444).withValues(alpha: 0.2),
                                      onChanged: (val) {
                                        setState(() {
                                          if (!val) {
                                            _disabledSections.add(currentSection.id);
                                          } else {
                                            _disabledSections.remove(currentSection.id);
                                          }
                                        });
                                      },
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 20),

                        // Renderização Condicional: Seção Inativa vs. Lista de Perguntas
                        if (isSectionDisabled) ...[
                          Container(
                            padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 24),
                            decoration: BoxDecoration(
                              color: const Color(0xFF13151D).withValues(alpha: 0.4),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: Colors.white12),
                            ),
                            child: Center(
                              child: Column(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(14),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFEF4444).withValues(alpha: 0.12),
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(Icons.block_rounded, size: 36, color: Color(0xFFF87171)),
                                  ),
                                  const SizedBox(height: 14),
                                  Text(
                                    'A seção de ${currentSection.titulo} foi desativada para este lead.',
                                    style: alnText(16, weight: FontWeight.w800, color: Colors.white),
                                    textAlign: TextAlign.center,
                                  ),
                                  const SizedBox(height: 6),
                                  ConstrainedBox(
                                    constraints: const BoxConstraints(maxWidth: 520),
                                    child: Text(
                                      'As perguntas e dados desta dimensão não são aplicáveis a este cliente e foram excluídos do cálculo de completude.',
                                      style: alnText(13, color: kAlnTextSec),
                                      textAlign: TextAlign.center,
                                    ),
                                  ),
                                  const SizedBox(height: 18),
                                  FilledButton.icon(
                                    onPressed: () {
                                      setState(() {
                                        _disabledSections.remove(currentSection.id);
                                      });
                                    },
                                    style: FilledButton.styleFrom(
                                      backgroundColor: const Color(0xFF8B5CF6),
                                      foregroundColor: Colors.white,
                                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                                    ),
                                    icon: const Icon(Icons.restart_alt_rounded, size: 16),
                                    label: Text('Reativar Seção de ${currentSection.titulo}', style: alnText(13, weight: FontWeight.w700)),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ] else ...[
                          // Lista de Perguntas
                          for (final p in currentSection.perguntas) ...[
                            if (p.key == 'acquisition_channels')
                              _buildAcquisitionChannelsSection(p)
                            else if (p.key == 'response_time')
                              _buildResponseTimeSection(p, currentSection.id)
                            else if (p.key == 'has_written_followup')
                              _buildFollowUpSection(p, currentSection.id)
                            else if (p.key == 'attempts_before_giveup')
                              _buildAttemptsSection(p, currentSection.id)
                            else if (p.key == 'lost_without_contact')
                              _buildLostWithoutContactSection(p, currentSection.id)
                            else
                            Padding(
                              padding: const EdgeInsets.only(bottom: 16),
                              child: Container(
                                padding: const EdgeInsets.all(18),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF13151D).withValues(alpha: 0.6),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: Colors.white10),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        const Icon(Icons.help_outline_rounded, size: 16, color: kBizCyan),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            p.label,
                                            style: alnText(14, weight: FontWeight.w700),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 10),
                                    TextFormField(
                                      controller: _controllers['${currentSection.id}_${p.key}'],
                                      maxLines: null,
                                      minLines: 2,
                                      onChanged: (_) => setState(() {}),
                                      style: alnText(13.5),
                                      decoration: InputDecoration(
                                        hintText: p.hint,
                                        filled: true,
                                        fillColor: const Color(0xFF0F1117),
                                        border: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(8),
                                          borderSide: const BorderSide(color: Colors.white12),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ],

                        const SizedBox(height: 20),
                        // Botões de Navegação Anterior / Próximo
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            if (_activeSectionIndex > 0)
                              OutlinedButton.icon(
                                onPressed: () => setState(() => _activeSectionIndex--),
                                icon: const Icon(Icons.arrow_back, size: 16),
                                label: Text(
                                  'Voltar para ${LeadDiagnosis.secoes[_activeSectionIndex - 1].titulo}',
                                ),
                              )
                            else
                              const SizedBox.shrink(),
                            if (_activeSectionIndex < LeadDiagnosis.secoes.length - 1)
                              FilledButton.icon(
                                onPressed: () => setState(() => _activeSectionIndex++),
                                style: FilledButton.styleFrom(
                                  backgroundColor: const Color(0xFF8B5CF6),
                                ),
                                icon: const Icon(Icons.arrow_forward, size: 16),
                                label: Text(
                                  'Avançar para ${LeadDiagnosis.secoes[_activeSectionIndex + 1].titulo}',
                                ),
                              )
                            else
                              FilledButton.icon(
                                onPressed: _busy ? null : _saveDiagnosis,
                                style: FilledButton.styleFrom(backgroundColor: kBizCyan, foregroundColor: Colors.black),
                                icon: const Icon(Icons.check, size: 16),
                                label: const Text('Concluir e Salvar'),
                              ),
                          ],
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

  Widget _buildAcquisitionChannelsSection(dynamic p) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: const Color(0xFF13151D).withValues(alpha: 0.8),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFF8B5CF6).withValues(alpha: 0.3)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Topo da Pergunta Unificada
            Row(
              children: [
                const Icon(Icons.hub_outlined, size: 18, color: kBizCyan),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    p.label,
                    style: alnText(15, weight: FontWeight.w800, color: Colors.white),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Selecione ou crie os canais de aquisição. Para cada canal, defina a quantidade de contatos/mês e a conversão correspondente.',
              style: alnText(12, color: kAlnTextSec),
            ),
            const SizedBox(height: 16),

            // Barra de Adição de Canal (Caixa de Seleção com opção de criar novo)
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF0F1117),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.white12),
              ),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final isNarrow = constraints.maxWidth < 500;
                  final dropdownWidget = DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      isExpanded: true,
                      dropdownColor: const Color(0xFF161822),
                      hint: Row(
                        children: [
                          const Icon(Icons.playlist_add_rounded, size: 18, color: kBizCyan),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Selecione um canal para adicionar...',
                              style: alnText(13, color: kAlnTextSec),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      icon: const Icon(Icons.arrow_drop_down, color: kBizCyan),
                      items: [
                        ..._presetChannels.map((name) {
                          final isAdded = _acquisitionChannels.any(
                            (c) => c.name.toLowerCase() == name.toLowerCase(),
                          );
                          return DropdownMenuItem<String>(
                            value: name,
                            enabled: !isAdded,
                            child: Row(
                              children: [
                                Icon(_getChannelIcon(name), size: 16, color: isAdded ? Colors.white24 : const Color(0xFFA78BFA)),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    name,
                                    style: alnText(
                                      13,
                                      color: isAdded ? Colors.white30 : Colors.white,
                                      weight: isAdded ? FontWeight.normal : FontWeight.w600,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                if (isAdded)
                                  Text('(já adicionado)', style: alnText(10.5, color: Colors.white24)),
                              ],
                            ),
                          );
                        }),
                        const DropdownMenuItem<String>(
                          value: '__create_new__',
                          child: Row(
                            children: [
                              Icon(Icons.add_circle_outline_rounded, size: 16, color: kBizCyan),
                              SizedBox(width: 8),
                              Text(
                                '+ Criar novo canal personalizado...',
                                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: kBizCyan),
                              ),
                            ],
                          ),
                        ),
                      ],
                      onChanged: (val) {
                        if (val == null) return;
                        if (val == '__create_new__') {
                          _showCreateChannelDialog();
                        } else {
                          _addChannel(val);
                        }
                      },
                    ),
                  );

                  final createBtn = OutlinedButton.icon(
                    onPressed: _showCreateChannelDialog,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: kBizCyan,
                      side: const BorderSide(color: kBizCyan),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    ),
                    icon: const Icon(Icons.add, size: 16),
                    label: Text('Criar Novo Canal', style: alnText(12, weight: FontWeight.w700, color: kBizCyan)),
                  );

                  if (isNarrow) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        dropdownWidget,
                        const SizedBox(height: 10),
                        createBtn,
                      ],
                    );
                  }

                  return Row(
                    children: [
                      Expanded(child: dropdownWidget),
                      const SizedBox(width: 12),
                      createBtn,
                    ],
                  );
                },
              ),
            ),
            const SizedBox(height: 16),

            // Lista de Canais Ativos
            if (_acquisitionChannels.isEmpty)
              Container(
                padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.02),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
                ),
                child: Center(
                  child: Column(
                    children: [
                      const Icon(Icons.touch_app_outlined, size: 28, color: Colors.white30),
                      const SizedBox(height: 8),
                      Text(
                        'Nenhum canal de aquisição adicionado ainda.',
                        style: alnText(13, weight: FontWeight.w600, color: Colors.white70),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Utilize o seletor acima para escolher ou criar os canais de novos clientes.',
                        style: alnText(11.5, color: kAlnTextSec),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              )
            else ...[
              for (int i = 0; i < _acquisitionChannels.length; i++) ...[
                Builder(
                  builder: (context) {
                    final ch = _acquisitionChannels[i];
                    return Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0F1117),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF8B5CF6).withValues(alpha: 0.2),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(color: const Color(0xFF8B5CF6).withValues(alpha: 0.4)),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(_getChannelIcon(ch.name), size: 14, color: const Color(0xFFA78BFA)),
                                    const SizedBox(width: 6),
                                    Text(
                                      ch.name,
                                      style: alnText(13, weight: FontWeight.w700, color: Colors.white),
                                    ),
                                  ],
                                ),
                              ),
                              const Spacer(),
                              IconButton(
                                icon: const Icon(Icons.delete_outline_rounded, size: 18, color: Color(0xFFEF4444)),
                                tooltip: 'Remover ${ch.name}',
                                onPressed: () => _removeChannel(ch),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          LayoutBuilder(
                            builder: (context, constraints) {
                              final isNarrow = constraints.maxWidth < 600;

                              final contactsField = Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      const Icon(Icons.message_outlined, size: 13, color: kBizCyan),
                                      const SizedBox(width: 4),
                                      Text('Contatos que entram por mês', style: alnText(11.5, color: kAlnTextSec)),
                                    ],
                                  ),
                                  const SizedBox(height: 5),
                                  TextFormField(
                                    controller: ch.contactsCtrl,
                                    keyboardType: TextInputType.number,
                                    style: alnText(13.5, weight: FontWeight.w600),
                                    decoration: InputDecoration(
                                      hintText: 'Ex.: 120',
                                      filled: true,
                                      fillColor: const Color(0xFF161822),
                                      suffixText: 'contatos/mês',
                                      suffixStyle: alnText(11, color: kAlnTextSec),
                                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                      border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(8),
                                        borderSide: const BorderSide(color: Colors.white12),
                                      ),
                                      focusedBorder: const OutlineInputBorder(
                                        borderRadius: BorderRadius.all(Radius.circular(8)),
                                        borderSide: BorderSide(color: kBizCyan),
                                      ),
                                    ),
                                  ),
                                ],
                              );

                              final conversionField = Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      const Icon(Icons.trending_up_rounded, size: 14, color: Color(0xFF10B981)),
                                      const SizedBox(width: 4),
                                      Text('Conversão atual deste canal (%)', style: alnText(11.5, color: kAlnTextSec)),
                                    ],
                                  ),
                                  const SizedBox(height: 5),
                                  TextFormField(
                                    controller: ch.conversionCtrl,
                                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                    style: alnText(13.5, weight: FontWeight.w600),
                                    decoration: InputDecoration(
                                      hintText: 'Ex.: 10',
                                      filled: true,
                                      fillColor: const Color(0xFF161822),
                                      suffixText: '%',
                                      suffixStyle: alnText(12, weight: FontWeight.w800, color: const Color(0xFF10B981)),
                                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                      border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(8),
                                        borderSide: const BorderSide(color: Colors.white12),
                                      ),
                                      focusedBorder: const OutlineInputBorder(
                                        borderRadius: BorderRadius.all(Radius.circular(8)),
                                        borderSide: BorderSide(color: Color(0xFF10B981)),
                                      ),
                                    ),
                                  ),
                                ],
                              );

                              final resultBadge = Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF161822),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text('Novos clientes estimados', style: alnText(10.5, color: kAlnTextSec)),
                                    const SizedBox(height: 2),
                                    Text(
                                      '~ ${ch.estimatedClients.toStringAsFixed(1)} clientes/mês',
                                      style: alnText(13, weight: FontWeight.w800, color: kBizCyan),
                                    ),
                                  ],
                                ),
                              );

                              if (isNarrow) {
                                return Column(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    contactsField,
                                    const SizedBox(height: 10),
                                    conversionField,
                                    const SizedBox(height: 10),
                                    resultBadge,
                                  ],
                                );
                              }

                              return Row(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Expanded(flex: 4, child: contactsField),
                                  const SizedBox(width: 12),
                                  Expanded(flex: 4, child: conversionField),
                                  const SizedBox(width: 12),
                                  Expanded(flex: 3, child: resultBadge),
                                ],
                              );
                            },
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ],

              // Card Consolidado com Totais e Métricas
              Container(
                margin: const EdgeInsets.only(top: 6),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                decoration: BoxDecoration(
                  color: kBizCyan.withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: kBizCyan.withValues(alpha: 0.3)),
                ),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final isNarrow = constraints.maxWidth < 550;
                    final totalContactsCol = Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('TOTAL CONTATOS', style: alnText(10, weight: FontWeight.w800, color: kBizCyan)),
                        const SizedBox(height: 2),
                        Text('$_totalContacts /mês', style: alnText(16, weight: FontWeight.w900, color: Colors.white)),
                      ],
                    );

                    final avgConvCol = Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('CONVERSÃO MÉDIA', style: alnText(10, weight: FontWeight.w800, color: const Color(0xFF10B981))),
                        const SizedBox(height: 2),
                        Text(
                          '${_weightedAverageConversion.toStringAsFixed(1)}%',
                          style: alnText(16, weight: FontWeight.w900, color: const Color(0xFF10B981)),
                        ),
                      ],
                    );

                    final totalClientsCol = Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('NOVOS CLIENTES', style: alnText(10, weight: FontWeight.w800, color: const Color(0xFFA78BFA))),
                        const SizedBox(height: 2),
                        Text(
                          '~ ${_totalEstimatedClients.toStringAsFixed(1)} /mês',
                          style: alnText(16, weight: FontWeight.w900, color: const Color(0xFFA78BFA)),
                        ),
                      ],
                    );

                    if (isNarrow) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          totalContactsCol,
                          const Divider(color: Colors.white12, height: 16),
                          avgConvCol,
                          const Divider(color: Colors.white12, height: 16),
                          totalClientsCol,
                        ],
                      );
                    }

                    return Row(
                      children: [
                        Expanded(child: totalContactsCol),
                        Container(width: 1, height: 32, color: Colors.white12),
                        const SizedBox(width: 16),
                        Expanded(child: avgConvCol),
                        Container(width: 1, height: 32, color: Colors.white12),
                        const SizedBox(width: 16),
                        Expanded(child: totalClientsCol),
                      ],
                    );
                  },
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  IconData _getChannelIcon(String name) {
    final l = name.toLowerCase();
    if (l.contains('instagram')) return Icons.camera_alt_outlined;
    if (l.contains('google')) return Icons.search_rounded;
    if (l.contains('tráfego') || l.contains('trafego') || l.contains('ads') || l.contains('anúncio') || l.contains('meta')) {
      return Icons.campaign_outlined;
    }
    if (l.contains('indica') || l.contains('boca')) return Icons.handshake_outlined;
    if (l.contains('whats') || l.contains('zap')) return Icons.chat_bubble_outline_rounded;
    if (l.contains('ponto') || l.contains('balcão') || l.contains('fachada') || l.contains('físico') || l.contains('loja')) {
      return Icons.storefront_outlined;
    }
    if (l.contains('parcer') || l.contains('influenc')) return Icons.people_outline_rounded;
    if (l.contains('evento') || l.contains('feira') || l.contains('workshop')) return Icons.confirmation_number_outlined;
    return Icons.alt_route_rounded;
  }

  Widget _buildResponseTimeSection(dynamic p, String sectionId) {
    final ctrl = _controllers['${sectionId}_${p.key}'];
    final currentText = ctrl?.text.trim() ?? '';

    final options = [
      '15 minutos',
      '30 minutos',
      '60 minutos',
      '+2 horas',
      'À noite',
      'Fim de semana',
      'Ninguém',
    ];

    void toggleOption(String opt) {
      if (ctrl == null) return;
      final text = ctrl.text.trim();
      final parts = text.isEmpty
          ? <String>[]
          : text.split(RegExp(r'[,;]\s*')).where((s) => s.isNotEmpty).toList();

      final index = parts.indexWhere((s) => s.toLowerCase() == opt.toLowerCase());
      if (index >= 0) {
        parts.removeAt(index);
      } else {
        parts.add(opt);
      }
      ctrl.text = parts.join(', ');
      setState(() {});
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: const Color(0xFF13151D).withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.white10),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.timer_outlined, size: 16, color: kBizCyan),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    p.label,
                    style: alnText(14, weight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: options.map((opt) {
                final isSelected = currentText.toLowerCase().contains(opt.toLowerCase());
                return InkWell(
                  onTap: () => toggleOption(opt),
                  borderRadius: BorderRadius.circular(20),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? const Color(0xFF00E5FF).withValues(alpha: 0.18)
                          : const Color(0xFF0F1117),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: isSelected ? const Color(0xFF00E5FF) : Colors.white12,
                        width: isSelected ? 1.5 : 1.0,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (isSelected) ...[
                          const Icon(Icons.check_rounded, size: 13, color: Color(0xFF00E5FF)),
                          const SizedBox(width: 4),
                        ],
                        Text(
                          opt,
                          style: alnText(
                            12.5,
                            weight: isSelected ? FontWeight.w700 : FontWeight.w500,
                            color: isSelected ? const Color(0xFF00E5FF) : Colors.white70,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: ctrl,
              maxLines: null,
              minLines: 1,
              onChanged: (_) => setState(() {}),
              style: alnText(13.5),
              decoration: InputDecoration(
                hintText: p.hint,
                filled: true,
                fillColor: const Color(0xFF0F1117),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: const BorderSide(color: Colors.white12),
                ),
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFollowUpSection(dynamic p, String sectionId) {
    final ctrl = _controllers['${sectionId}_${p.key}'];
    final currentText = ctrl?.text.trim().toLowerCase() ?? '';
    final isSim = currentText.startsWith('s') || currentText == 'sim';
    final isNao = currentText.startsWith('n') || currentText == 'não' || currentText == 'nao';

    void setChoice(String val) {
      if (ctrl == null) return;
      ctrl.text = val;
      setState(() {});
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: const Color(0xFF13151D).withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.white10),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.repeat_rounded, size: 16, color: kBizCyan),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    p.label,
                    style: alnText(14, weight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: InkWell(
                    onTap: () => setChoice('Sim'),
                    borderRadius: BorderRadius.circular(10),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 150),
                      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
                      decoration: BoxDecoration(
                        color: isSim
                            ? const Color(0xFF10B981).withValues(alpha: 0.22)
                            : const Color(0xFF0F1117),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: isSim ? const Color(0xFF10B981) : Colors.white12,
                          width: isSim ? 1.8 : 1.0,
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            isSim ? Icons.check_circle_rounded : Icons.check_circle_outline_rounded,
                            size: 18,
                            color: isSim ? const Color(0xFF10B981) : Colors.white38,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'SIM',
                            style: alnText(
                              14,
                              weight: FontWeight.w800,
                              color: isSim ? const Color(0xFF10B981) : Colors.white70,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: InkWell(
                    onTap: () => setChoice('Não'),
                    borderRadius: BorderRadius.circular(10),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 150),
                      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
                      decoration: BoxDecoration(
                        color: isNao
                            ? const Color(0xFFEF4444).withValues(alpha: 0.22)
                            : const Color(0xFF0F1117),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: isNao ? const Color(0xFFEF4444) : Colors.white12,
                          width: isNao ? 1.8 : 1.0,
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            isNao ? Icons.cancel_rounded : Icons.cancel_outlined,
                            size: 18,
                            color: isNao ? const Color(0xFFEF4444) : Colors.white38,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'NÃO',
                            style: alnText(
                              14,
                              weight: FontWeight.w800,
                              color: isNao ? const Color(0xFFEF4444) : Colors.white70,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAttemptsSection(dynamic p, String sectionId) {
    final ctrl = _controllers['${sectionId}_${p.key}'];
    final currentText = ctrl?.text.trim() ?? '';
    final numVal = int.tryParse(currentText.replaceAll(RegExp(r'\D'), '')) ?? 0;

    void setVal(int v) {
      if (ctrl == null) return;
      ctrl.text = v.toString();
      setState(() {});
    }

    final presets = [1, 2, 3, 4, 5, 8];

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: const Color(0xFF13151D).withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.white10),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.filter_9_plus_rounded, size: 16, color: kBizCyan),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    p.label,
                    style: alnText(14, weight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                IconButton.filled(
                  onPressed: numVal > 0 ? () => setVal(numVal - 1) : null,
                  icon: const Icon(Icons.remove, size: 18),
                  style: IconButton.styleFrom(
                    backgroundColor: const Color(0xFF1E2230),
                    foregroundColor: Colors.white,
                  ),
                ),
                const SizedBox(width: 12),
                SizedBox(
                  width: 90,
                  child: TextFormField(
                    controller: ctrl,
                    keyboardType: TextInputType.number,
                    textAlign: TextAlign.center,
                    onChanged: (_) => setState(() {}),
                    style: alnText(18, weight: FontWeight.w800, color: const Color(0xFF38BDF8)),
                    decoration: InputDecoration(
                      hintText: '0',
                      filled: true,
                      fillColor: const Color(0xFF0F1117),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: const BorderSide(color: Colors.white12),
                      ),
                      contentPadding: const EdgeInsets.symmetric(vertical: 10),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                IconButton.filled(
                  onPressed: () => setVal(numVal + 1),
                  icon: const Icon(Icons.add, size: 18),
                  style: IconButton.styleFrom(
                    backgroundColor: const Color(0xFF00E5FF),
                    foregroundColor: Colors.black,
                  ),
                ),
                const SizedBox(width: 10),
                Text('tentativas', style: alnText(13, color: kAlnTextSec)),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: presets.map((n) {
                final isMatch = currentText == '$n';
                return ActionChip(
                  label: Text('$n tentativa${n > 1 ? 's' : ''}'),
                  backgroundColor: isMatch ? const Color(0xFF38BDF8).withValues(alpha: 0.2) : const Color(0xFF0F1117),
                  side: BorderSide(color: isMatch ? const Color(0xFF38BDF8) : Colors.white12),
                  labelStyle: alnText(
                    12,
                    weight: isMatch ? FontWeight.w700 : FontWeight.w500,
                    color: isMatch ? const Color(0xFF38BDF8) : Colors.white70,
                  ),
                  onPressed: () => setVal(n),
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLostWithoutContactSection(dynamic p, String sectionId) {
    final ctrl = _controllers['${sectionId}_${p.key}'];
    final currentText = ctrl?.text.trim() ?? '';
    final numVal = int.tryParse(currentText.replaceAll(RegExp(r'\D'), '')) ?? 0;

    void setVal(String v) {
      if (ctrl == null) return;
      ctrl.text = v;
      setState(() {});
    }

    final presets = ['0', '2', '5', '10', '20', '30%', '50%'];

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: const Color(0xFF13151D).withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.white10),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.person_off_outlined, size: 16, color: Color(0xFFEF4444)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    p.label,
                    style: alnText(14, weight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                IconButton.filled(
                  onPressed: numVal > 0 ? () => setVal('${numVal - 1}') : null,
                  icon: const Icon(Icons.remove, size: 18),
                  style: IconButton.styleFrom(
                    backgroundColor: const Color(0xFF1E2230),
                    foregroundColor: Colors.white,
                  ),
                ),
                const SizedBox(width: 12),
                SizedBox(
                  width: 90,
                  child: TextFormField(
                    controller: ctrl,
                    textAlign: TextAlign.center,
                    onChanged: (_) => setState(() {}),
                    style: alnText(18, weight: FontWeight.w800, color: const Color(0xFFF87171)),
                    decoration: InputDecoration(
                      hintText: '0',
                      filled: true,
                      fillColor: const Color(0xFF0F1117),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: const BorderSide(color: Colors.white12),
                      ),
                      contentPadding: const EdgeInsets.symmetric(vertical: 10),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                IconButton.filled(
                  onPressed: () => setVal('${numVal + 1}'),
                  icon: const Icon(Icons.add, size: 18),
                  style: IconButton.styleFrom(
                    backgroundColor: const Color(0xFFEF4444),
                    foregroundColor: Colors.white,
                  ),
                ),
                const SizedBox(width: 10),
                Text('leads sem contato', style: alnText(13, color: kAlnTextSec)),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: presets.map((val) {
                final isMatch = currentText == val;
                return ActionChip(
                  label: Text(val == '0' ? '0 (Nenhum)' : val),
                  backgroundColor: isMatch ? const Color(0xFFEF4444).withValues(alpha: 0.2) : const Color(0xFF0F1117),
                  side: BorderSide(color: isMatch ? const Color(0xFFEF4444) : Colors.white12),
                  labelStyle: alnText(
                    12,
                    weight: isMatch ? FontWeight.w700 : FontWeight.w500,
                    color: isMatch ? const Color(0xFFF87171) : Colors.white70,
                  ),
                  onPressed: () => setVal(val),
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }
}

