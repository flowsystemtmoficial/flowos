import test from 'node:test';
import assert from 'node:assert/strict';
import {
  buscarYoutube,
  formatarDuracao,
  mapearResultado,
  YoutubeBuscaError,
  _limparCacheBuscaYoutube,
} from '../src/routes/cerebro_youtube_busca.js';

const jsonRes = (body, status = 200) => ({ ok: status < 400, status, json: async () => body });

function fakeFetch(calls) {
  return async (url) => {
    calls.push(String(url));
    if (String(url).includes('/search?')) {
      return jsonRes({
        nextPageToken: 'NEXT1',
        items: [
          {
            id: { videoId: 'abcdefghijk' },
            snippet: { title: 'Aula &amp; Pr&#39;atica', channelId: 'UC123', channelTitle: 'Canal X', publishedAt: '2026-01-02T03:04:05Z', thumbnails: { high: { url: 'https://i.ytimg.com/vi/abcdefghijk/hq.jpg' } } },
          },
          { id: { videoId: 'curto' }, snippet: { title: 'inválido' } },
        ],
      });
    }
    return jsonRes({ items: [{ id: 'abcdefghijk', contentDetails: { duration: 'PT1H2M3S' } }] });
  };
}

test('formatarDuracao converte ISO 8601', () => {
  assert.equal(formatarDuracao('PT1H2M3S'), '1:02:03');
  assert.equal(formatarDuracao('PT4M5S'), '4:05');
  assert.equal(formatarDuracao('PT45S'), '0:45');
  assert.equal(formatarDuracao('lixo'), null);
});

test('mapearResultado ignora id inválido e decodifica entidades', () => {
  assert.equal(mapearResultado({ id: { videoId: 'x' }, snippet: {} }), null);
  const r = mapearResultado({ id: { videoId: 'abcdefghijk' }, snippet: { title: 'A &amp; B' } });
  assert.equal(r.titulo, 'A & B');
  assert.match(r.thumbnail, /abcdefghijk/);
});

test('sem chave → 503; termo curto → 400', async () => {
  _limparCacheBuscaYoutube();
  await assert.rejects(buscarYoutube({ q: 'node' }, { apiKey: '' }), (e) => e instanceof YoutubeBuscaError && e.status === 503);
  await assert.rejects(buscarYoutube({ q: 'a' }, { apiKey: 'k' }), (e) => e instanceof YoutubeBuscaError && e.status === 400);
});

test('busca mapeia resultados, junta duração e usa cache', async () => {
  _limparCacheBuscaYoutube();
  const calls = [];
  const deps = { apiKey: 'KEY', fetchImpl: fakeFetch(calls) };
  const a = await buscarYoutube({ q: '  Fluxo de caixa ' }, deps);
  assert.equal(a.resultados.length, 1);
  assert.equal(a.resultados[0].titulo, "Aula & Pr'atica");
  assert.equal(a.resultados[0].duracao, '1:02:03');
  assert.equal(a.resultados[0].canalId, 'UC123');
  assert.equal(a.nextPageToken, 'NEXT1');
  assert.equal(calls.length, 2);
  await buscarYoutube({ q: 'fluxo de caixa' }, deps);
  assert.equal(calls.length, 2, 'segunda busca igual vem do cache');
});

test('cota esgotada vira 429', async () => {
  _limparCacheBuscaYoutube();
  const fetchImpl = async () => jsonRes({ error: { message: 'quotaExceeded: quota' } }, 403);
  await assert.rejects(buscarYoutube({ q: 'teste' }, { apiKey: 'K', fetchImpl }), (e) => e.status === 429);
});

test('busca por canal envia channelId, valida o formato e separa o cache', async () => {
  _limparCacheBuscaYoutube();
  const calls = [];
  const deps = { apiKey: 'KEY', fetchImpl: fakeFetch(calls) };
  const canal = 'UC' + 'a'.repeat(22);
  await buscarYoutube({ q: 'cardápio', channelId: canal }, deps);
  assert.match(calls[0], new RegExp(`channelId=${canal}`));
  await buscarYoutube({ q: 'cardápio' }, deps);
  assert.equal(calls.length, 4, 'busca sem canal não reaproveita o cache da busca com canal');
  await assert.rejects(buscarYoutube({ q: 'cardápio', channelId: 'x; drop' }, deps), (e) => e.status === 400);
});
