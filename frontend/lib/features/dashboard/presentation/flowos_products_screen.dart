import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/widgets/flow_header.dart';

const Color scaffoldBgColor = Color(0xFF0B0C10);
const Color surfaceColor = Color(0xFF1F2833);
const Color accentColor = Color(0xFF007788);
const Color textPrimary = Colors.white;
const Color textSecondary = Color(0xFFC5C6C7);

class FlowOSProductsScreen extends ConsumerStatefulWidget {
  const FlowOSProductsScreen({Key? key}) : super(key: key);

  @override
  ConsumerState<FlowOSProductsScreen> createState() => _FlowOSProductsScreenState();
}

class _FlowOSProductsScreenState extends ConsumerState<FlowOSProductsScreen> {
  final List<Map<String, dynamic>> products = [
    {
      'id': 'barberflow',
      'name': 'BarberFlow',
      'description': 'Gestão completa para barbearias, com agendamentos, comissões, e controle financeiro integrado.',
      'icon': Icons.content_cut,
      'color': Colors.purpleAccent,
      'features': ['Agendamentos', 'Gestão de Comissões', 'Financeiro e Relatórios'],
    },
    {
      'id': 'grillflow',
      'name': 'GrillFlow',
      'description': 'Sistema robusto para churrascarias e restaurantes com PDV, gestão de mesas e comandas.',
      'icon': Icons.local_fire_department,
      'color': Colors.orangeAccent,
      'features': ['PDV Ágil', 'Gestão de Mesas/Comandas', 'Controle de Estoque e Cozinha'],
    },
    {
      'id': 'guardian',
      'name': 'Guardian Tracker',
      'description': 'Rastreamento veicular de alta precisão com bloqueio remoto e histórico de rotas.',
      'icon': Icons.shield,
      'color': const Color(0xFF00E5FF),
      'features': ['Rastreamento em Tempo Real', 'Bloqueio Remoto', 'Gestão de Frotas'],
    },
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: scaffoldBgColor,
      appBar: const FlowHeader(
        title: 'PRODUTOS FLOWOS',
        icon: Icons.apps_outlined,
        automaticallyImplyLeading: false,
      ),
      body: SafeArea(
        child: ListView.builder(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
          itemCount: products.length,
          itemBuilder: (context, index) {
            final product = products[index];
            return _buildProductCard(context, product);
          },
        ),
      ),
    );
  }

  Widget _buildProductCard(BuildContext context, Map<String, dynamic> product) {
    final Color prodColor = product['color'] as Color;

    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      decoration: BoxDecoration(
        color: surfaceColor.withOpacity(0.5),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: prodColor.withOpacity(0.3), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: prodColor.withOpacity(0.05),
            blurRadius: 10,
            spreadRadius: 2,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: InkWell(
            onTap: () {
              context.push('/admin/products/${product['id']}', extra: product);
            },
            splashColor: prodColor.withOpacity(0.2),
            highlightColor: prodColor.withOpacity(0.1),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: prodColor.withOpacity(0.15),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      product['icon'] as IconData,
                      color: prodColor,
                      size: 32,
                    ),
                  ),
                  const SizedBox(width: 20),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          product['name'] as String,
                          style: TextStyle(
                            color: textPrimary,
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          product['description'] as String,
                          style: const TextStyle(
                            color: textSecondary,
                            fontSize: 14,
                            height: 1.4,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Icon(Icons.chevron_right, color: prodColor, size: 28),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
