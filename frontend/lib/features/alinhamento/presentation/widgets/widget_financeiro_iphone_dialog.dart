import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../financeiro/data/saida.dart';
import '../../../financeiro/presentation/financeiro_theme.dart';
import '../alinhamento_theme.dart';

Future<void> showDialogWidgetFinanceiroIphone(BuildContext context, ResumoSaidas resumo) {
  return showDialog<void>(
    context: context,
    builder: (_) => _DialogWidgetFinanceiroIphone(resumo: resumo),
  );
}

class _DialogWidgetFinanceiroIphone extends StatelessWidget {
  final ResumoSaidas resumo;
  const _DialogWidgetFinanceiroIphone({required this.resumo});

  String _gerarScriptableFinanceiroJs() {
    final email = resumo.widgetOwner;
    final key = resumo.widgetKey;
    return '''// ==========================================================
// 💳 TRIFORCE · WIDGET FINANCEIRO + ÁGUA POTÁVEL (SCRIPTABLE)
// ==========================================================
const API_BASE = "https://api.fgaos.com.br/api";
const OWNER_EMAIL = ${jsonEncode(email)};
const WIDGET_KEY = ${jsonEncode(key)};

function brl(v) {
  const n = Number(v || 0);
  return "R\$ " + n.toFixed(2).replace(".", ",");
}

async function carregarResumo() {
  const req = new Request(API_BASE + "/query");
  req.method = "POST";
  req.headers = { "Content-Type": "application/json" };
  req.body = JSON.stringify({
    path: "financeiro:widgetResumo",
    args: { email: OWNER_EMAIL, key: WIDGET_KEY }
  });
  const res = await req.loadJSON();
  return res.value || res;
}

async function lancarGasto(payload) {
  const req = new Request(API_BASE + "/mutation");
  req.method = "POST";
  req.headers = { "Content-Type": "application/json" };
  req.body = JSON.stringify({
    path: "financeiro:widgetLancarGasto",
    args: { email: OWNER_EMAIL, key: WIDGET_KEY, ...payload }
  });
  const res = await req.loadJSON();
  return res.value || res;
}

async function perguntarGasto(titulo, descPadrao, categoriaPadrao, subcategoriaPadrao) {
  const p = new Alert();
  p.title = titulo;
  p.addTextField("Descrição (ex: " + descPadrao + ")", descPadrao);
  p.addTextField("Valor em R\$ (ex: 15,00)", "");
  if (!categoriaPadrao) {
    p.addTextField("Categoria (ex: Alimentação, Lar, Transporte)", "Outros");
  }
  p.addAction("Registrar Pago Agora");
  p.addAction("Registrar Pendente");
  p.addCancelAction("Cancelar");
  const idx = await p.presentAlert();
  if (idx !== 0 && idx !== 1) return null;
  const desc = (p.textFieldValue(0) || descPadrao).trim();
  const val = parseFloat((p.textFieldValue(1) || "").replace(",", ".").trim());
  if (!val || val <= 0) return null;
  const cat = categoriaPadrao || (p.textFieldValue(2) || "Outros").trim();
  return await lancarGasto({
    descricao: desc,
    valor: val,
    categoria: cat,
    subcategoria: subcategoriaPadrao || null,
    jaPago: idx === 0
  });
}

let dados = await carregarResumo();

// Ao tocar no Widget na tela inicial do iPhone (ou rodar no Scriptable):
if (!config.runsInWidget) {
  const alert = new Alert();
  alert.title = "💳 Financeiro · Triforce";
  alert.message =
    "Mês: " + brl(dados.compromissoMensal) + "\\n" +
    "✅ Pago: " + brl(dados.pagoNoMes) + " · ⏳ Falta: " + brl(dados.aPagarNoMes) + "\\n" +
    "💧 Água potável no mês: " + brl(dados.gastoAguaMes) + " (" + (dados.qtdAguaMes || 0) + "x)";

  alert.addAction("💧 Água Potável · R\$ 12,00");
  alert.addAction("💧 Água Potável · R\$ 15,00");
  alert.addAction("💧 Água Potável · Outro valor...");
  alert.addAction("🍽️ Alimentação / Mercado...");
  alert.addAction("🚗 Transporte / Combustível...");
  alert.addAction("➕ Lançar Outro Gasto...");
  alert.addAction("🔄 Atualizar Resumo");
  alert.addCancelAction("Fechar");

  const op = await alert.presentSheet();
  let salvo = null;

  if (op === 0) {
    salvo = await lancarGasto({
      descricao: "Água mineral",
      valor: 12,
      categoria: "Alimentação",
      subcategoria: "Água mineral",
      jaPago: true
    });
  } else if (op === 1) {
    salvo = await lancarGasto({
      descricao: "Água mineral",
      valor: 15,
      categoria: "Alimentação",
      subcategoria: "Água mineral",
      jaPago: true
    });
  } else if (op === 2) {
    salvo = await perguntarGasto("💧 Água Potável", "Água mineral", "Alimentação", "Água mineral");
  } else if (op === 3) {
    salvo = await perguntarGasto("🍽️ Alimentação", "Mercado", "Alimentação", "Mercado");
  } else if (op === 4) {
    salvo = await perguntarGasto("🚗 Transporte", "Combustível", "Transporte", null);
  } else if (op === 5) {
    salvo = await perguntarGasto("➕ Novo Gasto", "Despesa", null, null);
  }

  if (salvo && salvo.ok) {
    dados = await carregarResumo();
    const okAlert = new Alert();
    okAlert.title = "✅ Gasto Registrado!";
    okAlert.message = salvo.descricao + " · " + brl(salvo.valor) + "\\n(" + salvo.categoria + (salvo.subcategoria ? " → " + salvo.subcategoria : "") + ")";
    okAlert.addAction("OK");
    await okAlert.presentAlert();
  }
}

// Visual do Widget na Tela Inicial do iPhone (otimizado para Médio / Largo)
const w = new ListWidget();
w.backgroundColor = new Color("#0B0F1A");
const isWide = config.widgetFamily === "medium" || config.widgetFamily === "large" || config.runsInApp;
w.setPadding(12, 16, 12, 16);

const hdr = w.addStack();
hdr.layoutHorizontally();
hdr.centerAlignContent();
const titleTxt = hdr.addText("💳 FINANCEIRO · TRIFORCE");
titleTxt.font = Font.boldSystemFont(10.5);
titleTxt.textColor = new Color("#F43F5E");
hdr.addSpacer();
const aguaBadge = hdr.addText("💧 Água: " + brl(dados.gastoAguaMes));
aguaBadge.font = Font.boldSystemFont(10.5);
aguaBadge.textColor = new Color("#38BDF8");

w.addSpacer(8);

if (isWide) {
  const cols = w.addStack();
  cols.layoutHorizontally();
  cols.topAlignContent();

  // Coluna Esquerda: Totais
  const left = cols.addStack();
  left.layoutVertically();
  const totalTxt = left.addText(brl(dados.compromissoMensal));
  totalTxt.font = Font.boldSystemFont(24);
  totalTxt.textColor = Color.white();
  totalTxt.minimumScaleFactor = 0.7;
  totalTxt.lineLimit = 1;

  left.addSpacer(4);
  const pagoTxt = left.addText("✅ Pago: " + brl(dados.pagoNoMes));
  pagoTxt.font = Font.semiboldSystemFont(11.5);
  pagoTxt.textColor = new Color("#10B981");
  pagoTxt.minimumScaleFactor = 0.8;

  left.addSpacer(2);
  const faltaTxt = left.addText("⏳ Falta: " + brl(dados.aPagarNoMes));
  faltaTxt.font = Font.semiboldSystemFont(11.5);
  faltaTxt.textColor = new Color("#FBBF24");
  faltaTxt.minimumScaleFactor = 0.8;

  cols.addSpacer(14);

  // Coluna Direita: Últimos gastos
  const right = cols.addStack();
  right.layoutVertically();
  const recHdr = right.addText("ÚLTIMOS LANÇAMENTOS");
  recHdr.font = Font.boldSystemFont(9);
  recHdr.textColor = new Color("#64748B");
  right.addSpacer(3);
  const ultimos = (dados.ultimosGastos || []).slice(0, 4);
  for (const g of ultimos) {
    const line = right.addText("• " + g.descricao + " — " + brl(g.valor));
    line.font = Font.systemFont(10.5);
    line.textColor = new Color("#CBD5E1");
    line.lineLimit = 1;
    line.minimumScaleFactor = 0.8;
    right.addSpacer(2);
  }
} else {
  const totalTxt = w.addText(brl(dados.compromissoMensal));
  totalTxt.font = Font.boldSystemFont(20);
  totalTxt.textColor = Color.white();
  totalTxt.minimumScaleFactor = 0.65;
  totalTxt.lineLimit = 1;

  const row = w.addStack();
  row.layoutHorizontally();
  const pagoTxt = row.addText("✅ " + brl(dados.pagoNoMes));
  pagoTxt.font = Font.semiboldSystemFont(10.5);
  pagoTxt.textColor = new Color("#10B981");
  pagoTxt.minimumScaleFactor = 0.7;
  row.addSpacer(8);
  const faltaTxt = row.addText("⏳ " + brl(dados.aPagarNoMes));
  faltaTxt.font = Font.semiboldSystemFont(10.5);
  faltaTxt.textColor = new Color("#FBBF24");
  faltaTxt.minimumScaleFactor = 0.7;

  w.addSpacer(6);

  const ultimos = (dados.ultimosGastos || []).slice(0, 2);
  for (const g of ultimos) {
    const line = w.addText("• " + g.descricao + " — " + brl(g.valor));
    line.font = Font.systemFont(10);
    line.textColor = new Color("#CBD5E1");
    line.lineLimit = 1;
  }
}

w.addSpacer();
const foot = w.addText("Toque p/ lançar gasto ou 💧 Água potável");
foot.font = Font.systemFont(9.5);
foot.textColor = new Color("#94A3B8");

if (config.runsInWidget) {
  Script.setWidget(w);
} else {
  await w.presentMedium();
}
Script.complete();
''';
  }

  @override
  Widget build(BuildContext context) {
    const kRosa = Color(0xFFF43F5E);
    const kAgua = Color(0xFF38BDF8);
    const kMenta = Color(0xFF10B981);

    return AlertDialog(
      backgroundColor: kFinSurfaceAlt,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: kRosa.withValues(alpha: 0.35)),
      ),
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: kRosa.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: kRosa.withValues(alpha: 0.35)),
            ),
            child: const Icon(Icons.phone_iphone_rounded, color: kRosa, size: 20),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Widget Financeiro · iPhone', style: alnText(16, weight: FontWeight.w800)),
                Text('Lance gastos e 💧 Água potável direto da tela inicial', style: alnText(11.5, color: kAlnTextSec)),
              ],
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('PREVIEW DO WIDGET NO IPHONE', style: alnText(10.5, weight: FontWeight.w800, color: kAlnTextSec)),
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFF0B0F1A),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text('💳 FINANCEIRO · TRIFORCE', style: alnText(10.5, weight: FontWeight.w800, color: kRosa)),
                        const Spacer(),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: kAgua.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: kAgua.withValues(alpha: 0.35)),
                          ),
                          child: Text('💧 Água Potável', style: alnText(10, weight: FontWeight.w700, color: kAgua)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(brl(resumo.compromissoMensal), style: alnText(24, weight: FontWeight.w900)),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Text('✅ ${brl(resumo.pagoNoMes)}', style: alnText(11.5, weight: FontWeight.w700, color: kMenta)),
                        const SizedBox(width: 12),
                        Text('⏳ ${brl(resumo.aPagarNoMes)}', style: alnText(11.5, weight: FontWeight.w700, color: const Color(0xFFFBBF24))),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text('Toque p/ lançar gasto rápido ou 💧 Água potável', style: alnText(10.5, color: kAlnTextSec)),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: kAlnSurface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Como instalar no iPhone (Scriptable):', style: alnText(13, weight: FontWeight.w800)),
                    const SizedBox(height: 6),
                    Text(
                      '1. Abra o app Scriptable no iPhone e toque em "+".\n'
                      '2. Cole o código copiado abaixo e nomeie como "Financeiro".\n'
                      '3. Adicione o widget do Scriptable (tamanho Médio) na tela inicial e selecione o script "Financeiro".\n'
                      '4. Ao tocar no widget, escolha 💧 Água Potável (R\$ 12, R\$ 15 ou outro valor), 🍽️ Alimentação, 🚗 Transporte ou ➕ Outro Gasto!',
                      style: alnText(12, color: kAlnTextSec).copyWith(height: 1.45),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Fechar')),
        FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: kRosa,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          ),
          onPressed: () {
            Clipboard.setData(ClipboardData(text: _gerarScriptableFinanceiroJs()));
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('💳 Código do Widget Financeiro copiado! Cole no Scriptable.'),
                backgroundColor: kMenta,
              ),
            );
          },
          icon: const Icon(Icons.copy_rounded, size: 17),
          label: const Text('Copiar Código do Widget', style: TextStyle(fontWeight: FontWeight.w800)),
        ),
      ],
    );
  }
}
