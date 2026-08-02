import 'package:flutter/material.dart';
import '../../../core/widgets/flow_app_bar_title.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import 'providers/grill_pdv_provider.dart';
import '../data/models/mesa_model.dart';
import 'widgets/grill_comanda_panel.dart';
import 'widgets/grill_add_order_sheet.dart';
import 'grill_cashier_dashboard.dart'; // import para o showPaymentDialog
import '../../../core/theme/flow_background.dart';

const _kBackground = Color(0xFF0B0C10);
const _kSurface = Color(0xFF1F2833);
const _kBrasa = Color(0xFFFF4500);
const _kTextSec = Color(0xFFC5C6C7);

class GrillMesaDetailsScreen extends ConsumerWidget {
  final int mesaId;

  const GrillMesaDetailsScreen({super.key, required this.mesaId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pdvAsync = ref.watch(grillPdvProvider);

    return Theme(
      data: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: Colors.transparent,
        textTheme: GoogleFonts.interTextTheme(ThemeData.dark().textTheme),
      ),
      child: Scaffold(
        backgroundColor: Colors.transparent,
          appBar: AppBar(
            backgroundColor: Colors.transparent,
            elevation: 0,
            title: FlowAppBarTitle(title: 'Detalhes da Mesa', icon: Icons.table_restaurant, gradientColors: [Colors.orangeAccent, Colors.deepOrange]),
            leading: IconButton(
              icon: const Icon(Icons.arrow_back),
              onPressed: () => Navigator.of(context).pop(),
            ),
          ),
          body: pdvAsync.when(
            loading: () => const Center(child: CircularProgressIndicator(color: _kBrasa)),
            error: (err, stack) => Center(child: Text('Erro: $err')),
            data: (pdvState) {
              // Find mesa in the state
              final mesa = pdvState.mesas.where((m) => m.id == mesaId).firstOrNull;

              if (mesa == null) {
                return const Center(child: Text('Mesa não encontrada'));
              }

              return SafeArea(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 600),
                    child: GrillComandaPanel(
                      mesa: mesa,
                      onFinalizar: mesa.status != StatusMesa.livre
                          ? () => showPaymentDialog(context, mesa)
                          : null,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      );
  }
}
