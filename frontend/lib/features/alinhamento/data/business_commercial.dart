const bizGrowthFields = {
  'growth_goal': 'Objetivo de crescimento do negócio',
  'scope': 'Escopo: aquisição, conversão, retenção e operação',
  'metric': 'Métrica de resultado',
  'baseline': 'Linha de base: valor e período de referência',
  'fee_basis': 'Base do fee: o que entra e o que é excluído',
  'measurement': 'Medição: fontes, ajustes e validação do resultado',
  'settlement_period': 'Período de apuração e condições de pagamento',
};

class BizCommercial {
  final double setup, monthly, feePercent;
  final String pricingModel;
  final Map<String, String> growth;

  BizCommercial.fromJson(Map? value)
    : setup = (value?['setup'] as num?)?.toDouble() ?? 0,
      monthly = (value?['monthly'] as num?)?.toDouble() ?? 0,
      feePercent = (value?['fee_percent'] as num?)?.toDouble() ?? 0,
      pricingModel = (value?['pricing_model'] ?? '').toString(),
      growth = {
        for (final key in bizGrowthFields.keys)
          key: (value?[key] ?? '').toString(),
      };

  double get firstYearFixed => setup + monthly * 12;

  String get pricingModelLabel {
    switch (pricingModel) {
      case 'projeto':
        return 'Projeto';
      case 'setup_recorrencia':
        return 'Setup + Recorrência';
      case 'recorrencia_pura':
        return 'Recorrência Pura';
      case 'fixo_performance':
        return 'Fixo + Performance';
      default:
        if (setup > 0 && monthly > 0) return 'Setup + Recorrência';
        if (setup > 0) return 'Projeto';
        if (monthly > 0 && feePercent > 0) return 'Fixo + Performance';
        if (monthly > 0) return 'Recorrência Pura';
        return 'Não Definido';
    }
  }

  String get pricingModelTag {
    switch (pricingModel) {
      case 'projeto':
        return 'ENTRADA';
      case 'setup_recorrencia':
        return 'O MAIS COMUM';
      case 'recorrencia_pura':
        return 'ALVO';
      case 'fixo_performance':
        return 'AVANÇADO';
      default:
        return 'MODELO';
    }
  }
}
