import 'package:flutter_test/flutter_test.dart';

// Helper de categorização idêntico ao implementado em AdminEventBracketSection
String getDivisionCategory(dynamic division) {
  final key = (division['divisionKey'] as String? ?? '').toUpperCase();
  final label = (division['divisionLabel'] as String? ?? '').toUpperCase();

  // 1. Absoluto sempre tem precedência máxima
  if (key.contains('ABSOLUTO') || label.contains('ABSOLUTO')) {
    return 'Absoluto';
  }

  // 2. Kids / Infantil
  final parts = (division['divisionKey'] as String? ?? '').split('|');
  final modality = parts.isNotEmpty ? parts[0].toUpperCase().trim() : '';
  final belt = parts.length > 2 ? parts[2].toLowerCase().trim() : '';
  final ageGroup = parts.length > 4 ? parts[4].toLowerCase().trim() : '';

  final isKidsBelt = ['cinza', 'amarela', 'laranja', 'verde'].any((b) => belt.contains(b));
  final isKidsAge = ['infantil', 'kids', 'anos', 'mirim'].any((k) => ageGroup.contains(k)) ||
      (ageGroup.contains('juvenil') && !ageGroup.contains('adulto'));

  if (modality == 'KIDS' ||
      isKidsBelt ||
      isKidsAge ||
      label.contains('KIDS') ||
      label.contains('INFANTIL') ||
      label.contains('ANOS')) {
    return 'KIDS';
  }

  // 3. NO-GI (Sem Kimono)
  if (modality.contains('NO-GI') ||
      modality.contains('NOGI') ||
      key.startsWith('NO-GI') ||
      label.contains('NO-GI') ||
      label.contains('NOGI')) {
    return 'NO-GI';
  }

  // 4. GI (Kimono)
  if (modality.contains('GI') || key.startsWith('GI') || label.contains('GI')) {
    return 'GI';
  }

  return 'Outros';
}

String getDivisionGender(dynamic division) {
  final key = division['divisionKey'] as String? ?? '';
  final parts = key.split('|');
  if (parts.length >= 2) {
    final g = parts[1].trim();
    if (g.isNotEmpty) return g;
  }
  final label = (division['divisionLabel'] as String? ?? '').toLowerCase();
  if (label.contains('feminino') || label.contains('fem')) return 'Feminino';
  return 'Masculino';
}

String getDivisionBelt(dynamic division) {
  final key = division['divisionKey'] as String? ?? '';
  final parts = key.split('|');
  if (parts.length >= 3) {
    final b = parts[2].trim();
    if (b.isNotEmpty) return b;
  }
  return 'Sem faixa';
}

String getDivisionWeight(dynamic division) {
  final key = division['divisionKey'] as String? ?? '';
  final parts = key.split('|');
  if (parts.length >= 4) {
    final w = parts[3].trim();
    if (w.isNotEmpty) return w;
  }
  return 'Sem peso';
}

String getDivisionAgeGroup(dynamic division) {
  final key = division['divisionKey'] as String? ?? '';
  final parts = key.split('|');
  if (parts.length >= 5) {
    final a = parts[4].trim();
    if (a.isNotEmpty) return a;
  }
  return 'Adulto';
}

bool isDivisionAdult(dynamic division) {
  final age = getDivisionAgeGroup(division).toLowerCase();
  return age.contains('adulto') && !age.contains('master') && !age.contains('infantil') && !age.contains('kids');
}

void main() {
  group('AdminEventBracketSection — Categorização por Telas/Abas', () {
    test('categoriza divisões GI corretamente', () {
      final div1 = {
        'divisionKey': 'GI|Masculino|Azul|Meio-Pesado|Adulto',
        'divisionLabel': 'GI · Masculino · Azul · Meio-Pesado · Adulto',
      };
      final div2 = {
        'divisionKey': 'GI|Feminino|Branca|Pena|Master 1-3',
        'divisionLabel': 'GI · Feminino · Branca · Pena · Master 1-3',
      };

      expect(getDivisionCategory(div1), 'GI');
      expect(getDivisionCategory(div2), 'GI');
    });

    test('categoriza divisões NO-GI corretamente', () {
      final div1 = {
        'divisionKey': 'NO-GI|Masculino|Azul|Meio-Pesado|Adulto',
        'divisionLabel': 'NO-GI · Masculino · Azul · Meio-Pesado · Adulto',
      };
      final div2 = {
        'divisionKey': 'NOGI|Feminino|Roxa|Leve|Adulto',
        'divisionLabel': 'NO-GI · Feminino · Roxa · Leve · Adulto',
      };

      expect(getDivisionCategory(div1), 'NO-GI');
      expect(getDivisionCategory(div2), 'NO-GI');
    });

    test('categoriza divisões Absoluto com precedência', () {
      final div1 = {
        'divisionKey': 'ABSOLUTO|Masculino|Azul|Absoluto|Adulto',
        'divisionLabel': 'ABSOLUTO · Masculino · Azul · Absoluto · Adulto',
      };
      final div2 = {
        'divisionKey': 'GI|Masculino|Preta|Absoluto|Adulto',
        'divisionLabel': 'GI · Masculino · Preta · Absoluto · Adulto',
      };

      expect(getDivisionCategory(div1), 'Absoluto');
      expect(getDivisionCategory(div2), 'Absoluto');
    });

    test('categoriza divisões KIDS por modalidade, idade ou faixa infantil', () {
      final divModKids = {
        'divisionKey': 'KIDS|Masculino|Branca|Pena|8-9 anos',
        'divisionLabel': 'KIDS · Masculino · Branca · Pena · 8-9 anos',
      };
      expect(getDivisionCategory(divModKids), 'KIDS');

      final divFaixaCinza = {
        'divisionKey': 'GI|Feminino|Cinza|Galo|Infantil',
        'divisionLabel': 'GI · Feminino · Cinza · Galo · Infantil',
      };
      expect(getDivisionCategory(divFaixaCinza), 'KIDS');

      final divFaixaAmarela = {
        'divisionKey': 'GI|Masculino|Amarela|Galo|Adulto',
        'divisionLabel': 'GI · Masculino · Amarela · Galo · Adulto',
      };
      expect(getDivisionCategory(divFaixaAmarela), 'KIDS');
    });

    test('extrai sexo, faixa, peso e se é adulto com perfeição', () {
      final divMascAdulto = {
        'divisionKey': 'GI|Masculino|Azul|Meio-Pesado|Adulto',
        'divisionLabel': 'GI · Masculino · Azul · Meio-Pesado · Adulto',
      };
      final divFemMaster = {
        'divisionKey': 'NO-GI|Feminino|Roxa|Pena|Master 1-3',
        'divisionLabel': 'NO-GI · Feminino · Roxa · Pena · Master 1-3',
      };
      final divKids = {
        'divisionKey': 'KIDS|Masculino|Amarela|Galo|8-9 anos',
        'divisionLabel': 'KIDS · Masculino · Amarela · Galo · 8-9 anos',
      };

      expect(getDivisionGender(divMascAdulto), 'Masculino');
      expect(getDivisionBelt(divMascAdulto), 'Azul');
      expect(getDivisionWeight(divMascAdulto), 'Meio-Pesado');
      expect(getDivisionAgeGroup(divMascAdulto), 'Adulto');
      expect(isDivisionAdult(divMascAdulto), isTrue);

      expect(getDivisionGender(divFemMaster), 'Feminino');
      expect(getDivisionBelt(divFemMaster), 'Roxa');
      expect(getDivisionWeight(divFemMaster), 'Pena');
      expect(getDivisionAgeGroup(divFemMaster), 'Master 1-3');
      expect(isDivisionAdult(divFemMaster), isFalse);

      expect(getDivisionGender(divKids), 'Masculino');
      expect(getDivisionBelt(divKids), 'Amarela');
      expect(getDivisionWeight(divKids), 'Galo');
      expect(getDivisionAgeGroup(divKids), '8-9 anos');
      expect(isDivisionAdult(divKids), isFalse);
    });

    test('filtra por sexo, faixas, peso e se é adulto simultaneamente', () {
      final allDivisions = [
        {'divisionKey': 'GI|Masculino|Azul|Leve|Adulto', 'divisionLabel': 'GI · Masc · Azul · Leve · Adulto'},
        {'divisionKey': 'GI|Masculino|Branca|Leve|Adulto', 'divisionLabel': 'GI · Masc · Branca · Leve · Adulto'},
        {'divisionKey': 'GI|Feminino|Azul|Pena|Adulto', 'divisionLabel': 'GI · Fem · Azul · Pena · Adulto'},
        {'divisionKey': 'GI|Feminino|Azul|Leve|Adulto', 'divisionLabel': 'GI · Fem · Azul · Leve · Adulto'},
        {'divisionKey': 'GI|Feminino|Azul|Leve|Master', 'divisionLabel': 'GI · Fem · Azul · Leve · Master'},
      ];

      // Filtro 1: Apenas Feminino
      final femOnly = allDivisions.where((d) => getDivisionGender(d) == 'Feminino').toList();
      expect(femOnly.length, 3);

      // Filtro 2: Feminino + Adulto
      final femAdulto = femOnly.where(isDivisionAdult).toList();
      expect(femAdulto.length, 2);

      // Filtro 3: Feminino + Adulto + Faixa Azul
      final femAdultoAzul = femAdulto.where((d) => getDivisionBelt(d) == 'Azul').toList();
      expect(femAdultoAzul.length, 2);

      // Filtro 4: Feminino + Adulto + Faixa Azul + Peso Leve
      final femAdultoAzulLeve = femAdultoAzul.where((d) => getDivisionWeight(d) == 'Leve').toList();
      expect(femAdultoAzulLeve.length, 1);
      expect(femAdultoAzulLeve.first['divisionKey'], 'GI|Feminino|Azul|Leve|Adulto');
    });
  });
}
