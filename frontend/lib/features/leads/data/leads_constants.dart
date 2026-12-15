import 'package:flutter/material.dart';

class LeadsConstants {
  static const leadStatuses = [
    'novo',
    'contatado',
    'interessado',
    'demo',
    'cliente',
    'perdido',
    'numero_invalido',
  ];

  static const statusLabels = {
    'novo': 'Novo',
    'contatado': 'Contatado',
    'interessado': 'Interessado',
    'demo': 'Demo',
    'cliente': 'Cliente',
    'perdido': 'Perdido',
    'numero_invalido': 'Número inválido',
  };

  static const statusColors = {
    'novo': Color(0xFF3B82F6),
    'contatado': Color(0xFF6366F1),
    'interessado': Color(0xFF8B5CF6),
    'demo': Color(0xFFD946EF),
    'cliente': Color(0xFF10B981),
    'perdido': Color(0xFF6B7280),
    'numero_invalido': Color(0xFFF59E0B),
  };

  static const niches = [
    'barbearias',
    'salão de beleza',
    'depilação',
    'estética',
    'manicure',
    'studio de unhas',
  ];

  static const allProducts = [
    {
      'id': 'sites',
      'name': 'FGA Sites',
      'color': Color(0xFF10B981),
      'icon': Icons.language,
    },
    {
      'id': 'barberflow',
      'name': 'Agenda OS',
      'color': Color(0xFFA855F7),
      'icon': Icons.content_cut,
    },
    {
      'id': 'grillflow',
      'name': 'GrillFlow',
      'color': Color(0xFFFF4500),
      'icon': Icons.local_fire_department,
    },
    {
      'id': 'guardian',
      'name': 'Sentinela GPS',
      'color': Color(0xFF00E5FF),
      'icon': Icons.shield,
    },
    {
      'id': 'fitflow',
      'name': 'FitFlow',
      'color': Color(0xFF00F0FF),
      'icon': Icons.fitness_center,
    },
    {
      'id': 'imobgrowth',
      'name': 'ImobGrowth',
      'color': Color(0xFF0EA5E9),
      'icon': Icons.real_estate_agent_rounded,
    },
  ];

  static Map<String, dynamic>? productById(String? id) {
    if (id == null) return null;
    for (final p in allProducts) {
      if (p['id'] == id) return p;
    }
    return null;
  }

  static String productName(String? id) {
    return productById(id)?['name'] as String? ?? id ?? '—';
  }

  static Color productColor(String? id) {
    return productById(id)?['color'] as Color? ?? Colors.white54;
  }

  static String whatsAppUrl(String? whatsapp, {String? text}) {
    if (whatsapp == null || whatsapp.isEmpty) return '';
    final digits = whatsapp.replaceAll(RegExp(r'\D'), '');
    if (digits.isEmpty) return '';
    final base = 'https://wa.me/$digits';
    if (text == null || text.trim().isEmpty) return base;
    return '$base?text=${Uri.encodeComponent(text)}';
  }
}
