// ============================================================
// alinhamento_valores_parser.js — Triforce: importação de valores a partir de texto (ex.: Notion)
// Função pura (sem banco): reconhece
//   • Hierarquia de valores: "Eu valorizo a SAÚDE 💚 porque …" (+ "Origem da História" e "Dia da mudança")
//     agrupada pelos cabeçalhos de categoria: "(Autonomia)" → bem_estar, "(Competência)" → maestria,
//     "(Pertencimento)" → legado;
//   • Motivações Centrais (princípios guia curtos, com a palavra-chave entre `crases`);
//   • Dharma Code: "Decisão (como as pessoas reagiram; como me senti; resultado)".
// Valores repetidos no texto são importados uma única vez.
// ============================================================

const EMOJI = /\p{Extended_Pictographic}(?:️|‍\p{Extended_Pictographic}|[\u{1F3FB}-\u{1F3FF}])*/u;
const EMOJI_G = /\p{Extended_Pictographic}(?:️|‍\p{Extended_Pictographic}|[\u{1F3FB}-\u{1F3FF}])*/gu;

const semEmoji = (s) => s.replace(EMOJI_G, '').replace(/️/g, '').replace(/\s+/g, ' ').trim();

function categoriaDe(linha) {
  if (/aut[ôo]nomia\)/i.test(linha)) return 'bem_estar';
  if (/compet[êe]ncia\)/i.test(linha)) return 'maestria';
  if (/pertencimento\)/i.test(linha)) return 'legado';
  return null;
}

export function parseValoresTexto(texto) {
  const linhas = String(texto || '').replace(/ /g, ' ').split(/\r?\n/);
  const valores = [];
  const porNome = new Map();
  const motivacoes = [];
  const dharma = [];
  let categoria = null;
  let modo = null; // null (valores) | motivacoes | dharma | ignorar
  let atual = null;
  let atualDuplicado = false;
  let dentroAside = false;

  for (const raw of linhas) {
    const bruto = raw.trim();
    if (!bruto) continue;
    if (/^<aside>/i.test(bruto)) {
      dentroAside = true;
      continue;
    }
    if (/^<\/aside>/i.test(bruto)) {
      dentroAside = false;
      continue;
    }
    const marcador = /^[*\-•]\s+/.test(bruto);
    const t = bruto.replace(/^[*\-•]\s+/, '').replace(/^\d+\.\s+/, '').trim();

    // ── Cabeçalhos de seção ──
    if (/motiva[çc][õo]es centrais/i.test(t)) {
      modo = 'motivacoes';
      atual = null;
      continue;
    }
    if (/hierarquia de valores/i.test(t)) {
      modo = null;
      atual = null;
      continue;
    }
    if (/dharma code/i.test(t)) {
      modo = 'dharma';
      atual = null;
      continue;
    }
    if (/^true fans/i.test(t) || /^\[untitled\]/i.test(t)) {
      modo = 'ignorar';
      atual = null;
      continue;
    }
    const cat = !/^eu valorizo/i.test(t) && t.length < 80 ? categoriaDe(t) : null;
    if (cat) {
      categoria = cat;
      modo = null;
      atual = null;
      continue;
    }

    // ── Valor: "Eu valorizo [a|o] NOME 💚 [complemento] porque|pois …" ──
    if (/^eu valorizo/i.test(t)) {
      modo = null;
      const resto = t.replace(/^eu valorizo\s+(?:(?:a|o|as|os)\s+)?/i, '');
      const mNome = resto.match(/^((?:[A-ZÀ-ÝÇ0-9()]{2,}|[A-ZÀ-Ý]|E|DE|DA|DO)(?:\s+(?:[A-ZÀ-ÝÇ0-9()]{2,}|E|DE|DA|DO))*)/u);
      const nome = mNome ? mNome[1].trim() : semEmoji(resto.split(/\s+(?:porque|pois)\s+/i)[0]).slice(0, 60);
      const emoji = (resto.match(EMOJI) || [null])[0];
      const mPorque = t.match(/\s(?:porque|pois)\s+(.+)$/i);
      const chave = nome.toLowerCase();
      if (porNome.has(chave)) {
        atual = porNome.get(chave);
        atualDuplicado = true;
      } else {
        atual = {
          nome,
          emoji,
          categoria,
          declaracao: t.replace(/;\s*$/, ''),
          porque: mPorque ? mPorque[1].replace(/;\s*$/, '').trim() : null,
          origem: null,
          diaMudanca: null,
          ordem: valores.length,
        };
        valores.push(atual);
        porNome.set(chave, atual);
        atualDuplicado = false;
      }
      continue;
    }

    if (modo === 'motivacoes') {
      if (marcador) {
        const destaque = ((t.match(/`([^`]+)`/) || [null, null])[1] || '').replace(/[;.,:]+$/, '').trim() || null;
        motivacoes.push({ texto: t.replace(/`/g, '').replace(/;\s*$/, '').trim(), destaque, detalhe: null });
      } else if (motivacoes.length) {
        const m = motivacoes[motivacoes.length - 1];
        m.detalhe = m.detalhe ? `${m.detalhe} ${t}` : t;
      }
      continue;
    }

    if (modo === 'dharma') {
      if (t.includes('|')) continue; // linha-guia "Suas melhores decisões | …"
      const m = t.match(/^(.+?)\s*\((.+)\)\s*;?\s*$/s);
      if (m) {
        let partes = m[2].split(';').map((p) => p.trim()).filter(Boolean);
        // Sem ';' (ex.: "Todos foram contra, eu senti…, minha vida mudou…"): separa por vírgula.
        if (partes.length === 1) partes = m[2].split(/,\s+/).map((p) => p.trim()).filter(Boolean);
        if (partes.length > 3) partes = [partes[0], partes[1], partes.slice(2).join(', ')];
        dharma.push({
          decisao: m[1].trim(),
          reacao: partes[0] || null,
          sentimento: partes[1] || null,
          resultado: partes.slice(2).join('; ') || null,
        });
      } else if (marcador || /^ter\s/i.test(t)) {
        dharma.push({ decisao: t.replace(/;\s*$/, ''), reacao: null, sentimento: null, resultado: null });
      }
      continue;
    }

    // ── Origem da história do valor atual ──
    if (modo === null && atual && !atualDuplicado) {
      if (/^origem da hist[óo]ria/i.test(t)) continue;
      if (!dentroAside) continue;
      const linha = semEmoji(t).length ? t.replace(new RegExp(`^${EMOJI.source}\\s*`, 'u'), '').trim() : '';
      if (!linha) continue;
      const dia = linha.match(/^dia da mudan[çc]a:?\s*(.+)$/i);
      if (dia) atual.diaMudanca = atual.diaMudanca ? `${atual.diaMudanca} ${dia[1].trim()}` : dia[1].trim();
      else atual.origem = atual.origem ? `${atual.origem}\n${linha}` : linha;
    }
  }

  // Ordem dentro de cada categoria (hierarquia).
  const contador = {};
  for (const v of valores) {
    const k = v.categoria || 'sem';
    v.ordem = contador[k] = (contador[k] ?? -1) + 1;
  }
  return { valores, motivacoes, dharma };
}
