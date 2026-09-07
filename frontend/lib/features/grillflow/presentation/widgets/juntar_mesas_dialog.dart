import 'dart:ui';
import 'package:flutter/material.dart';
import '../grill_theme.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/grill_pdv_provider.dart';
import '../../data/models/mesa_model.dart';

const _kTextSec = Color(0xFF94A3B8);

class JuntarMesasDialog extends ConsumerStatefulWidget {
  final MesaModel mesaOrigem;
  final List<MesaModel> todasMesas;

  const JuntarMesasDialog({
    required this.mesaOrigem,
    required this.todasMesas,
    super.key,
  });

  @override
  ConsumerState<JuntarMesasDialog> createState() => _JuntarMesasDialogState();
}

class _JuntarMesasDialogState extends ConsumerState<JuntarMesasDialog>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _scale;
  late Animation<double> _fade;
  MesaModel? _mesaDestinoSelecionada;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
    _scale = CurvedAnimation(parent: _ctrl, curve: Curves.easeOutBack);
    _fade = CurvedAnimation(parent: _ctrl, curve: Curves.easeIn);
    _ctrl.forward();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Filtra mesas válidas para destino (exclui origem e agrupadas)
    final mesasDisponiveis = widget.todasMesas
        .where((m) =>
            m.numero != widget.mesaOrigem.numero &&
            m.status != StatusMesa.agrupada)
        .toList();

    return FadeTransition(
      opacity: _fade,
      child: ScaleTransition(
        scale: _scale,
        child: Dialog(
          backgroundColor: Colors.transparent,
          elevation: 0,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 12.0, sigmaY: 12.0),
              child: Container(
                width: double.infinity,
                constraints: const BoxConstraints(maxWidth: 480),
                padding: const EdgeInsets.all(32),
                decoration: BoxDecoration(
                  color: const Color(0xCC09090B),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.1), width: 1),
                  borderRadius: BorderRadius.circular(24),
                ),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Ícone + Título
                      Row(
                        children: [
                          Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              color: grillPrimary(context).withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Icon(Icons.merge_type,
                                color: grillPrimary(context), size: 24),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Juntar Mesas',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 18,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: -0.5,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Mesa Origem: ${widget.mesaOrigem.numero.toString().padLeft(2, '0')}',
                                  style: const TextStyle(
                                    color: _kTextSec,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 28),

                      const Text(
                        'SELECIONE A MESA DESTINO',
                        style: TextStyle(
                          color: _kTextSec,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.2,
                        ),
                      ),
                      const SizedBox(height: 12),
                      
                      // Grid de mesas destino
                      Container(
                        constraints: const BoxConstraints(maxHeight: 250),
                        child: GridView.builder(
                          shrinkWrap: true,
                          gridDelegate:
                              const SliverGridDelegateWithMaxCrossAxisExtent(
                            maxCrossAxisExtent: 80,
                            mainAxisExtent: 80,
                            crossAxisSpacing: 8,
                            mainAxisSpacing: 8,
                          ),
                          itemCount: mesasDisponiveis.length,
                          itemBuilder: (ctx, i) {
                            final m = mesasDisponiveis[i];
                            final isSelected = _mesaDestinoSelecionada?.numero == m.numero;
                            final isLivre = m.status == StatusMesa.livre;
                            
                            return GestureDetector(
                              onTap: () => setState(() => _mesaDestinoSelecionada = m),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 150),
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? grillPrimary(context).withValues(alpha: 0.15)
                                      : Colors.white.withValues(alpha: 0.04),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: isSelected
                                        ? grillPrimary(context).withValues(alpha: 0.6)
                                        : Colors.white.withValues(alpha: 0.08),
                                    width: isSelected ? 2 : 1,
                                  ),
                                ),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(
                                      m.numero.toString().padLeft(2, '0'),
                                      style: TextStyle(
                                        color: isSelected ? grillPrimary(context) : Colors.white,
                                        fontSize: 22,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      isLivre ? 'Livre' : 'Ocupada',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: isLivre
                                            ? Colors.green.shade400
                                            : _kTextSec,
                                        fontSize: 10,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),

                      const SizedBox(height: 28),

                      // Botões
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: _kTextSec,
                                side: BorderSide(
                                    color: Colors.white.withValues(alpha: 0.15), width: 1),
                                padding: const EdgeInsets.symmetric(vertical: 14),
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12)),
                              ),
                              onPressed: _isLoading ? null : () => Navigator.of(context).pop(),
                              child: const Text('Cancelar'),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            flex: 2,
                            child: ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: grillPrimary(context),
                                foregroundColor: Colors.white,
                                elevation: 8,
                                shadowColor: grillPrimary(context).withValues(alpha: 0.5),
                                padding: const EdgeInsets.symmetric(vertical: 14),
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12)),
                              ),
                              onPressed: _mesaDestinoSelecionada == null || _isLoading
                                  ? null
                                  : () async {
                                      setState(() {
                                        _isLoading = true;
                                      });
                                      try {
                                        await ref
                                            .read(grillPdvProvider.notifier)
                                            .juntarMesas(
                                              widget.mesaOrigem.numero,
                                              _mesaDestinoSelecionada!.numero,
                                            );
                                        if (context.mounted) {
                                          Navigator.of(context).pop();
                                          ScaffoldMessenger.of(context).showSnackBar(
                                            SnackBar(
                                              content: Text('Mesas juntadas com sucesso!'),
                                              backgroundColor: Colors.green.shade800,
                                            ),
                                          );
                                        }
                                      } catch (e) {
                                        setState(() {
                                          _isLoading = false;
                                        });
                                        if (context.mounted) {
                                          ScaffoldMessenger.of(context).showSnackBar(
                                            SnackBar(content: Text('Erro: $e')),
                                          );
                                        }
                                      }
                                    },
                              child: _isLoading 
                                  ? const SizedBox(
                                      width: 20, 
                                      height: 20, 
                                      child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)
                                    )
                                  : const Text(
                                      'Confirmar Junção',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 15,
                                      ),
                                    ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
