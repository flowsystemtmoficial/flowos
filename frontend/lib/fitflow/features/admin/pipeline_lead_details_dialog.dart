import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/widgets/touch_scale_effect.dart';
import 'fitflow_bot.dart';
import 'pipeline_provider.dart';

/// Abre a tela detalhada de informações do Lead (acionada com dois cliques)
Future<void> showPipelineLeadDetails(BuildContext context, WidgetRef ref, PipelineLead lead) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => _PipelineLeadDetailsSheet(leadId: lead.id),
  );
}

class _PipelineLeadDetailsSheet extends ConsumerStatefulWidget {
  final String leadId;
  const _PipelineLeadDetailsSheet({required this.leadId});

  @override
  ConsumerState<_PipelineLeadDetailsSheet> createState() => _PipelineLeadDetailsSheetState();
}

class _PipelineLeadDetailsSheetState extends ConsumerState<_PipelineLeadDetailsSheet> {
  late TextEditingController _notesCtrl;
  late TextEditingController _nameCtrl;
  late TextEditingController _phoneCtrl;
  late TextEditingController _valueCtrl;
  late TextEditingController _trialDateCtrl;

  bool _isSavingNotes = false;

  @override
  void initState() {
    super.initState();
    final lead = _getLead();
    _notesCtrl = TextEditingController(text: lead?.notes ?? '');
    _nameCtrl = TextEditingController(text: lead?.name ?? '');
    _phoneCtrl = TextEditingController(text: lead?.phone ?? '');
    _valueCtrl = TextEditingController(text: lead?.estimatedValue.toStringAsFixed(0) ?? '199');
    _trialDateCtrl = TextEditingController(text: lead?.trialDate ?? '');
  }

  @override
  void dispose() {
    _notesCtrl.dispose();
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _valueCtrl.dispose();
    _trialDateCtrl.dispose();
    super.dispose();
  }

  PipelineLead? _getLead() {
    final leads = ref.watch(pipelineLeadsProvider);
    return leads.where((l) => l.id == widget.leadId).firstOrNull;
  }

  PipelineStage _getStage(String stageId) {
    return kPipelineStages.firstWhere(
      (s) => s.id == stageId,
      orElse: () => kPipelineStages.first,
    );
  }

  Future<void> _openWhatsApp(String phone) async {
    final cleanPhone = phone.replaceAll(RegExp(r'\D'), '');
    final fullPhone = cleanPhone.startsWith('55') ? cleanPhone : '55$cleanPhone';
    final url = Uri.parse('https://wa.me/$fullPhone');
    try {
      await launchUrl(url, mode: LaunchMode.externalApplication);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Não foi possível abrir o WhatsApp.')),
        );
      }
    }
  }

  Future<void> _makeCall(String phone) async {
    final cleanPhone = phone.replaceAll(RegExp(r'\D'), '');
    final url = Uri.parse('tel:$cleanPhone');
    try {
      await launchUrl(url);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final lead = _getLead();
    if (lead == null) {
      return Container(
        padding: const EdgeInsets.all(24),
        decoration: const BoxDecoration(
          color: Color(0xFF101217),
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: const Center(child: Text('Lead não encontrado ou removido.', style: TextStyle(color: Colors.white70))),
      );
    }

    final currentStage = _getStage(lead.stageId);

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.90,
      ),
      margin: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF0F1117),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border.all(color: Colors.white.withValues(alpha: 0.1), width: 1.2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.7),
            blurRadius: 30,
            offset: const Offset(0, -8),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Column(
          children: [
            // Handle bar
            Center(
              child: Container(
                margin: const EdgeInsets.only(top: 10, bottom: 6),
                width: 44,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),

            // Top Header com Avatar, Nome e Botão Fechar
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 14),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 24,
                    backgroundColor: currentStage.color.withValues(alpha: 0.2),
                    child: Text(
                      lead.name.isNotEmpty ? lead.name[0].toUpperCase() : 'L',
                      style: GoogleFonts.outfit(
                        color: currentStage.color,
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                lead.name,
                                style: GoogleFonts.outfit(
                                  color: Colors.white,
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                              decoration: BoxDecoration(
                                color: currentStage.color.withValues(alpha: 0.18),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(color: currentStage.color.withValues(alpha: 0.4)),
                              ),
                              child: Text(
                                currentStage.title,
                                style: GoogleFonts.inter(
                                  color: currentStage.color,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Row(
                          children: [
                            Text(
                              'Origem: ${lead.origin}',
                              style: GoogleFonts.inter(color: Colors.white54, fontSize: 11.5),
                            ),
                            const SizedBox(width: 10),
                            Text('•', style: TextStyle(color: Colors.white24, fontSize: 12)),
                            const SizedBox(width: 10),
                            Text(
                              'Criado em ${lead.createdAt.day.toString().padLeft(2, '0')}/${lead.createdAt.month.toString().padLeft(2, '0')}/${lead.createdAt.year}',
                              style: GoogleFonts.inter(color: Colors.white38, fontSize: 11),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(CupertinoIcons.xmark_circle_fill, color: Colors.white38, size: 24),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),
            const Divider(color: Colors.white12, height: 1),

            // Conteúdo Rolável
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  // Bloco de Ações Rápidas de Comunicação
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFF161822),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'CONTATO DIRETO',
                          style: GoogleFonts.inter(
                            color: Colors.white38,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.8,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    lead.phone.isNotEmpty ? lead.phone : 'Telefone não informado',
                                    style: GoogleFonts.inter(
                                      color: Colors.white,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Modalidade de interesse: ${lead.modality}',
                                    style: GoogleFonts.inter(color: const Color(0xFF10B981), fontSize: 12),
                                  ),
                                ],
                              ),
                            ),
                            if (lead.phone.isNotEmpty) ...[
                              TouchScaleEffect(
                                onTap: () => _openWhatsApp(lead.phone),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF25D366),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(Icons.chat_bubble_rounded, size: 14, color: Colors.white),
                                      const SizedBox(width: 6),
                                      Text(
                                        'WhatsApp',
                                        style: GoogleFonts.inter(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              TouchScaleEffect(
                                onTap: () => _makeCall(lead.phone),
                                child: Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.08),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: const Icon(Icons.phone, size: 16, color: Colors.white70),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),

                  // Mover Estágio no Funil (Interativo com 1 clique)
                  Text(
                    'ESTÁGIO ATUAL DO FUNIL (CLIQUE PARA MOVER)',
                    style: GoogleFonts.inter(
                      color: Colors.white38,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.8,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final stage in kPipelineStages)
                        InkWell(
                          onTap: () {
                            ref.read(pipelineLeadsProvider.notifier).moveLeadStage(lead.id, stage.id);
                            HapticFeedback.lightImpact();
                          },
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            decoration: BoxDecoration(
                              color: lead.stageId == stage.id
                                  ? stage.color.withValues(alpha: 0.22)
                                  : Colors.white.withValues(alpha: 0.04),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: lead.stageId == stage.id ? stage.color : Colors.white10,
                                width: lead.stageId == stage.id ? 1.6 : 1,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(stage.icon, size: 14, color: lead.stageId == stage.id ? stage.color : Colors.white38),
                                const SizedBox(width: 6),
                                Text(
                                  stage.title,
                                  style: GoogleFonts.inter(
                                    color: lead.stageId == stage.id ? Colors.white : Colors.white60,
                                    fontSize: 11.5,
                                    fontWeight: lead.stageId == stage.id ? FontWeight.bold : FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  // Card de Agendamento de Experimental e Valor
                  Row(
                    children: [
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: const Color(0xFF161822),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'AULA EXPERIMENTAL',
                                style: GoogleFonts.inter(color: Colors.white38, fontSize: 9.5, fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                lead.trialDate != null && lead.trialDate!.isNotEmpty ? lead.trialDate! : 'Não agendada',
                                style: GoogleFonts.inter(
                                  color: lead.trialDate != null ? const Color(0xFFF59E0B) : Colors.white60,
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: const Color(0xFF161822),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'VALOR ESTIMADO',
                                style: GoogleFonts.inter(color: Colors.white38, fontSize: 9.5, fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'R\$ ${lead.estimatedValue.toStringAsFixed(0)} / mês',
                                style: GoogleFonts.inter(
                                  color: const Color(0xFF10B981),
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  // Histórico & Observações
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'OBSERVAÇÕES & HISTÓRICO DE ATENDIMENTO',
                        style: GoogleFonts.inter(
                          color: Colors.white38,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.8,
                        ),
                      ),
                      if (_isSavingNotes)
                        const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF10B981)),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Container(
                    decoration: BoxDecoration(
                      color: const Color(0xFF161822),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
                    ),
                    child: TextField(
                      controller: _notesCtrl,
                      minLines: 3,
                      maxLines: 6,
                      style: GoogleFonts.inter(color: Colors.white, fontSize: 13),
                      decoration: InputDecoration(
                        hintText: 'Adicione anotações sobre o lead, objetivos, objeções...',
                        hintStyle: TextStyle(color: Colors.white.withValues(alpha: 0.25), fontSize: 12),
                        border: InputBorder.none,
                        contentPadding: const EdgeInsets.all(12),
                      ),
                      onChanged: (val) async {
                        setState(() => _isSavingNotes = true);
                        await ref.read(pipelineLeadsProvider.notifier).updateLead(
                          lead.copyWith(notes: val.trim()),
                        );
                        setState(() => _isSavingNotes = false);
                      },
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Ação Especial: Converter Lead em Matrícula (Membro)
                  TouchScaleEffect(
                    onTap: () {
                      Navigator.pop(context);
                      abrirFitflowBot(
                        context,
                        fluxo: 'cadastrar_membro',
                        initialData: {
                          'name': lead.name,
                          'whatsapp': lead.phone,
                          'notes': 'Lead convertido do Funil Comercial (${lead.origin})',
                        },
                      );
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF10B981), Color(0xFF059669)],
                        ),
                        borderRadius: BorderRadius.circular(14),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF10B981).withValues(alpha: 0.35),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.verified_rounded, color: Colors.white, size: 20),
                          const SizedBox(width: 8),
                          Text(
                            '🏆 Converter Lead em Matrícula Oficial (FitBot)',
                            style: GoogleFonts.inter(
                              color: Colors.white,
                              fontSize: 13.5,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Excluir Lead
                  Center(
                    child: TextButton.icon(
                      onPressed: () async {
                        final confirm = await showDialog<bool>(
                          context: context,
                          builder: (ctx) => AlertDialog(
                            backgroundColor: const Color(0xFF16161C),
                            title: const Text('Excluir lead?', style: TextStyle(color: Colors.white)),
                            content: Text('Deseja realmente remover "${lead.name}" do pipeline?'),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(ctx, false),
                                child: const Text('Cancelar', style: TextStyle(color: Colors.white54)),
                              ),
                              FilledButton(
                                onPressed: () => Navigator.pop(ctx, true),
                                style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
                                child: const Text('Excluir'),
                              ),
                            ],
                          ),
                        );
                        if (confirm == true) {
                          await ref.read(pipelineLeadsProvider.notifier).removeLead(lead.id);
                          if (context.mounted) Navigator.pop(context);
                        }
                      },
                      icon: const Icon(CupertinoIcons.trash, size: 14, color: Colors.redAccent),
                      label: const Text('Excluir este lead', style: TextStyle(color: Colors.redAccent, fontSize: 12)),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
