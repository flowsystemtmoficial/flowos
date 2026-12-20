import 'package:flow_os/features/alinhamento/presentation/assistente_bot.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('analisarCustoTri', () {
    test('extrai nome, valor, recorrência e categoria', () {
      expect(analisarCustoTri('custo Claude 55 mensal'), {
        'recorrencia': 'mensal',
        'valor': '55',
        'nome': 'Claude',
        'categoria': 'IA / APIs',
      });
    });

    test('aceita verbo, R\$ e vírgula decimal', () {
      final p = analisarCustoTri('adicionar custo de VPS Contabo R\$ 35,50 por mês')!;
      expect(p['nome'], 'VPS Contabo');
      expect(p['valor'], '35,50');
      expect(p['recorrencia'], 'mensal');
      expect(p['categoria'], 'Infra / VPS');
    });

    test('anual e único, sem categoria óbvia', () {
      final anual = analisarCustoTri('novo custo domínio fgaos.com.br 20 reais ao ano')!;
      expect(anual['recorrencia'], 'anual');
      expect(anual['valor'], '20');
      expect(anual['categoria'], 'Domínio / SSL');

      final unico = analisarCustoTri('custo notebook 3000 único')!;
      expect(unico['recorrencia'], 'unico');
      expect(unico['valor'], '3000');
      expect(unico.containsKey('categoria'), isFalse);
    });

    test('milhar com ponto vira número inteiro', () {
      expect(analisarCustoTri('custo servidor 1.100 anual')!['valor'], '1100');
    });

    test('só a palavra custo devolve preset vazio', () {
      expect(analisarCustoTri('custo'), isEmpty);
    });

    test('outros pedidos não são custo', () {
      expect(analisarCustoTri('gastei 50 almoço'), isNull);
      expect(analisarCustoTri('tarefa comprar livro'), isNull);
      expect(analisarCustoTri('os custos subiram'), isNull);
    });
  });
}
