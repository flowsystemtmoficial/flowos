import 'package:flow_os/features/cerebro/data/conhecimento.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('YoutubeSearchPayload faz parse e descarta itens sem videoId', () {
    final p = YoutubeSearchPayload.fromJson({
      'nextPageToken': 'abc',
      'resultados': [
        {
          'videoId': 'abcdefghijk',
          'titulo': 'Aula',
          'thumbnail': 'https://i.ytimg.com/vi/abcdefghijk/hq.jpg',
          'canalId': 'UC1',
          'canalNome': 'Canal',
          'publishedAt': '2026-01-02T03:04:05Z',
          'duracao': '4:05',
        },
        {'titulo': 'sem id'},
      ],
    });
    expect(p.nextPageToken, 'abc');
    expect(p.resultados.length, 1);
    expect(p.resultados.first.canalNome, 'Canal');
    expect(p.resultados.first.duracao, '4:05');
    expect(p.resultados.first.publishedAt, isNotNull);
  });

  test('payload vazio não quebra', () {
    final p = YoutubeSearchPayload.fromJson({});
    expect(p.resultados, isEmpty);
    expect(p.nextPageToken, isNull);
  });
}
