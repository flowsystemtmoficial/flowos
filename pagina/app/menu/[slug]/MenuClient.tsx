"use client";

import { useState, useRef, useEffect, useCallback } from "react";
import type { MenuCategory, MenuItem, RestauranteInfo } from "./data";

// ─── Tipos do Carrinho ────────────────────────────────────────────────────────

interface CarrinhoItem {
  item: MenuItem;
  quantidade: number;
}

// ─── Utilitários ─────────────────────────────────────────────────────────────

function formatCurrency(val: number) {
  return val.toLocaleString("pt-BR", { style: "currency", currency: "BRL" });
}

// ─── Componente Principal ─────────────────────────────────────────────────────

export default function MenuClient({
  restaurante,
  categorias,
}: {
  restaurante: RestauranteInfo;
  categorias: MenuCategory[];
}) {
  const [categoriaAtiva, setCategoriaAtiva] = useState(categorias[0].id);
  const [carrinho, setCarrinho] = useState<CarrinhoItem[]>([]);
  const [modalAberto, setModalAberto] = useState(false);
  const [itemAdicionado, setItemAdicionado] = useState<string | null>(null);
  const [pedidoEnviado, setPedidoEnviado] = useState(false);
  const [isEnviando, setIsEnviando] = useState(false);
  const [toast, setToast] = useState<{ tipo: "sucesso" | "erro"; msg: string } | null>(null);

  const categoryRefs = useRef<Record<string, HTMLElement | null>>({});
  const navScrollRef = useRef<HTMLDivElement>(null);
  const contentRef = useRef<HTMLDivElement>(null);

  // Total do carrinho
  const totalCarrinho = carrinho.reduce(
    (sum, ci) => sum + ci.item.preco * ci.quantidade,
    0
  );
  const totalItens = carrinho.reduce((sum, ci) => sum + ci.quantidade, 0);

  // Adiciona item ao carrinho
  const adicionarItem = useCallback((item: MenuItem) => {
    if (item.status === "esgotado") return;
    setCarrinho((prev) => {
      const existente = prev.find((ci) => ci.item.id === item.id);
      if (existente) {
        return prev.map((ci) =>
          ci.item.id === item.id
            ? { ...ci, quantidade: ci.quantidade + 1 }
            : ci
        );
      }
      return [...prev, { item, quantidade: 1 }];
    });
    // Feedback visual
    setItemAdicionado(item.id);
    setTimeout(() => setItemAdicionado(null), 600);
  }, []);

  // Remove item do carrinho
  const removerItem = useCallback((itemId: string) => {
    setCarrinho((prev) => {
      const existente = prev.find((ci) => ci.item.id === itemId);
      if (!existente) return prev;
      if (existente.quantidade === 1) return prev.filter((ci) => ci.item.id !== itemId);
      return prev.map((ci) =>
        ci.item.id === itemId ? { ...ci, quantidade: ci.quantidade - 1 } : ci
      );
    });
  }, []);

  // Exibe toast e some após 3.5s
  const mostrarToast = useCallback(
    (tipo: "sucesso" | "erro", msg: string) => {
      setToast({ tipo, msg });
      setTimeout(() => setToast(null), 3500);
    },
    []
  );

  // ── handleFazerPedido ─────────────────────────────────────────────────
  // Envia o carrinho real para a nossa API Next.js que salva no PostgreSQL.
  const handleFazerPedido = useCallback(async () => {
    if (carrinho.length === 0) return;
    setIsEnviando(true);
    try {
      // Simula uma string UUID baseada no ID da mesa (ou usa um fixo de teste)
      const tableId = "00000000-0000-0000-0000-000000000012";

      const res = await fetch('/api/place-order', {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
        },
        body: JSON.stringify({
          tableId,
          items: carrinho.map((ci) => ({
            id: ci.item.id,
            nome: ci.item.nome,
            qtd: ci.quantidade,
            preco: ci.item.preco,
          })),
        }),
      });

      const data = await res.json();

      if (!res.ok || !data.success) {
        throw new Error(data.error || 'Falha ao registrar o pedido no PostgreSQL');
      }

      // Sucesso: transiciona para tela de confirmação e exibe toast
      setPedidoEnviado(true);
      mostrarToast("sucesso", "🔥 Pedido enviado para a cozinha com sucesso!");
      // Limpa o carrinho após envio
      setCarrinho([]);
    } catch (err) {
      const mensagem =
        err instanceof Error ? err.message : "Erro ao enviar pedido. Tente novamente.";
      mostrarToast("erro", `❌ ${mensagem}`);
    } finally {
      setIsEnviando(false);
    }
  }, [carrinho, mostrarToast]);

  // Scroll da nav ao trocar categoria
  const handleCategoryClick = (id: string) => {
    setCategoriaAtiva(id);
    // Rola o conteúdo até a seção
    const el = categoryRefs.current[id];
    if (el && contentRef.current) {
      const top = el.offsetTop - 120; // offset do header + nav
      contentRef.current.scrollTo({ top, behavior: "smooth" });
    }
  };

  // Detecta categoria visível no scroll (Intersection Observer)
  useEffect(() => {
    const observer = new IntersectionObserver(
      (entries) => {
        for (const entry of entries) {
          if (entry.isIntersecting) {
            const id = entry.target.getAttribute("data-category-id");
            if (id) setCategoriaAtiva(id);
          }
        }
      },
      {
        root: contentRef.current,
        rootMargin: "-30% 0px -60% 0px",
        threshold: 0,
      }
    );
    categorias.forEach((cat) => {
      const el = categoryRefs.current[cat.id];
      if (el) observer.observe(el);
    });
    return () => observer.disconnect();
  }, [categorias]);

  // Scroll a pill da nav ativa para o centro
  useEffect(() => {
    const nav = navScrollRef.current;
    if (!nav) return;
    const pill = nav.querySelector(`[data-pill="${categoriaAtiva}"]`) as HTMLElement;
    if (!pill) return;
    const navWidth = nav.offsetWidth;
    const pillLeft = pill.offsetLeft;
    const pillWidth = pill.offsetWidth;
    nav.scrollTo({ left: pillLeft - navWidth / 2 + pillWidth / 2, behavior: "smooth" });
  }, [categoriaAtiva]);

  const categoriaAtual = categorias.find((c) => c.id === categoriaAtiva);

  return (
    <div className="flex flex-col h-screen overflow-hidden" style={{ backgroundColor: "#0B0C10" }}>

      {/* ── TOAST ───────────────────────────────────────────────────────── */}
      <GrillToast toast={toast} />

      {/* ── HEADER ────────────────────────────────────────────────────────── */}
      <header
        className="shrink-0 px-4 pt-safe-top pb-3 border-b"
        style={{
          paddingTop: `max(16px, env(safe-area-inset-top))`,
          borderColor: "#2A3644",
          background: "linear-gradient(180deg, #0F1117 0%, #0B0C10 100%)",
        }}
      >
        <div className="flex items-center justify-between max-w-xl mx-auto">
          {/* Logo + Nome */}
          <div className="flex items-center gap-3">
            <div
              className="w-10 h-10 rounded-xl flex items-center justify-center text-xl shrink-0"
              style={{ background: "linear-gradient(135deg, #FF4500 0%, #FF6B35 100%)" }}
            >
              {restaurante.logoEmoji}
            </div>
            <div>
              <h1 className="text-white font-extrabold text-base leading-tight">
                {restaurante.nome}
              </h1>
              <p className="text-xs" style={{ color: "#C5C6C7" }}>
                {restaurante.descricao}
              </p>
            </div>
          </div>

          {/* Badge Mesa */}
          <div
            className="flex flex-col items-end shrink-0"
          >
            <span
              className="text-xs font-semibold px-2.5 py-1 rounded-full"
              style={{ backgroundColor: "rgba(255,69,0,0.15)", color: "#FF4500", border: "1px solid rgba(255,69,0,0.3)" }}
            >
              Mesa {restaurante.mesa}
            </span>
            <span className="text-xs mt-0.5" style={{ color: "#6B7280" }}>
              {restaurante.horarioFuncionamento}
            </span>
          </div>
        </div>
      </header>

      {/* ── NAVEGAÇÃO DE CATEGORIAS ───────────────────────────────────────── */}
      <div
        className="shrink-0 border-b"
        style={{ borderColor: "#2A3644", backgroundColor: "#0B0C10" }}
      >
        <div
          ref={navScrollRef}
          className="flex gap-2 overflow-x-auto px-4 py-3 max-w-xl mx-auto"
          style={{ scrollbarWidth: "none", WebkitOverflowScrolling: "touch" }}
        >
          {categorias.map((cat) => {
            const isAtiva = cat.id === categoriaAtiva;
            return (
              <button
                key={cat.id}
                data-pill={cat.id}
                onClick={() => handleCategoryClick(cat.id)}
                className="shrink-0 flex items-center gap-1.5 px-4 py-2 rounded-full text-sm font-semibold transition-all duration-200 active:scale-95"
                style={{
                  backgroundColor: isAtiva ? "#FF4500" : "#1F2833",
                  color: isAtiva ? "#FFFFFF" : "#C5C6C7",
                  border: isAtiva
                    ? "1px solid #FF4500"
                    : "1px solid #2A3644",
                  boxShadow: isAtiva ? "0 0 16px rgba(255,69,0,0.35)" : "none",
                }}
              >
                <span>{cat.emoji}</span>
                <span>{cat.nome}</span>
              </button>
            );
          })}
        </div>
      </div>

      {/* ── LISTA DE PRODUTOS (scrollável) ───────────────────────────────── */}
      <div
        ref={contentRef}
        className="flex-1 overflow-y-auto"
        style={{ WebkitOverflowScrolling: "touch", overscrollBehavior: "contain" }}
      >
        <div className="max-w-xl mx-auto px-4 pb-36">
          {categorias.map((cat) => (
            <section
              key={cat.id}
              ref={(el) => { categoryRefs.current[cat.id] = el; }}
              data-category-id={cat.id}
              className="pt-6"
            >
              {/* Título da categoria */}
              <div className="flex items-center gap-2 mb-4">
                <span className="text-2xl">{cat.emoji}</span>
                <h2 className="text-white text-xl font-bold">{cat.nome}</h2>
                <span
                  className="ml-auto text-xs font-medium px-2 py-0.5 rounded-full"
                  style={{ backgroundColor: "#1F2833", color: "#C5C6C7" }}
                >
                  {cat.itens.length} itens
                </span>
              </div>

              {/* Cards dos produtos */}
              <div className="flex flex-col gap-3">
                {cat.itens.map((item) => (
                  <MenuItemCard
                    key={item.id}
                    item={item}
                    quantidade={
                      carrinho.find((ci) => ci.item.id === item.id)?.quantidade ?? 0
                    }
                    onAdicionar={() => adicionarItem(item)}
                    onRemover={() => removerItem(item.id)}
                    flash={itemAdicionado === item.id}
                  />
                ))}
              </div>
            </section>
          ))}

          {/* Padding safe-area bottom */}
          <div style={{ height: "env(safe-area-inset-bottom, 16px)" }} />
        </div>
      </div>

      {/* ── FLOATING ACTION BAR (Carrinho) ───────────────────────────────── */}
      <CarrinhoBar
        totalItens={totalItens}
        totalValor={totalCarrinho}
        onAbrir={() => setModalAberto(true)}
      />

      {/* ── MODAL DO CARRINHO ────────────────────────────────────────────── */}
      {modalAberto && (
        <CarrinhoModal
          carrinho={carrinho}
          total={totalCarrinho}
          mesa={restaurante.mesa}
          pedidoEnviado={pedidoEnviado}
          isEnviando={isEnviando}
          onFechar={() => { setModalAberto(false); setPedidoEnviado(false); }}
          onRemover={removerItem}
          onAdicionar={adicionarItem}
          onConfirmar={handleFazerPedido}
        />
      )}
    </div>
  );
}

// ─── Card de Produto ──────────────────────────────────────────────────────────

function MenuItemCard({
  item,
  quantidade,
  onAdicionar,
  onRemover,
  flash,
}: {
  item: MenuItem;
  quantidade: number;
  onAdicionar: () => void;
  onRemover: () => void;
  flash: boolean;
}) {
  const esgotado = item.status === "esgotado";
  const destaque = item.status === "destaque";

  return (
    <div
      className="rounded-2xl overflow-hidden transition-all duration-200"
      style={{
        backgroundColor: flash ? "#2A3644" : "#1F2833",
        border: destaque
          ? "1px solid rgba(255,69,0,0.35)"
          : "1px solid #2A3644",
        opacity: esgotado ? 0.55 : 1,
        boxShadow: destaque
          ? "0 4px 20px rgba(255,69,0,0.12)"
          : "0 2px 8px rgba(0,0,0,0.3)",
        transform: flash ? "scale(0.985)" : "scale(1)",
      }}
    >
      <div className="p-4">
        {/* Badge + Status */}
        {(item.badge || esgotado) && (
          <div className="flex items-center gap-2 mb-2">
            {item.badge && !esgotado && (
              <span
                className="text-xs font-bold px-2 py-0.5 rounded-full"
                style={{
                  backgroundColor: destaque
                    ? "rgba(255,69,0,0.18)"
                    : "rgba(255,179,0,0.15)",
                  color: destaque ? "#FF4500" : "#FFB300",
                  border: destaque
                    ? "1px solid rgba(255,69,0,0.3)"
                    : "1px solid rgba(255,179,0,0.3)",
                }}
              >
                {item.badge}
              </span>
            )}
            {esgotado && (
              <span
                className="text-xs font-bold px-2 py-0.5 rounded-full"
                style={{
                  backgroundColor: "rgba(107,114,128,0.2)",
                  color: "#6B7280",
                  border: "1px solid rgba(107,114,128,0.3)",
                }}
              >
                Esgotado
              </span>
            )}
          </div>
        )}

        <div className="flex items-start justify-between gap-3">
          {/* Texto */}
          <div className="flex-1 min-w-0">
            <h3
              className="font-bold text-base leading-snug mb-1"
              style={{ color: esgotado ? "#6B7280" : "#FFFFFF" }}
            >
              {item.nome}
            </h3>
            <p
              className="text-sm leading-relaxed line-clamp-2"
              style={{ color: "#C5C6C7" }}
            >
              {item.descricao}
            </p>
            {item.calorias && (
              <span className="text-xs mt-1 block" style={{ color: "#6B7280" }}>
                {item.calorias}
              </span>
            )}
          </div>

          {/* Preço + Controles */}
          <div className="flex flex-col items-end gap-2 shrink-0">
            <span
              className="font-extrabold text-lg"
              style={{ color: esgotado ? "#6B7280" : "#FFFFFF" }}
            >
              {formatCurrency(item.preco)}
            </span>

            {!esgotado && (
              <div className="flex items-center gap-0">
                {quantidade > 0 ? (
                  /* Controle de quantidade */
                  <div
                    className="flex items-center rounded-xl overflow-hidden"
                    style={{ border: "1px solid #FF4500" }}
                  >
                    <button
                      onClick={onRemover}
                      className="w-8 h-8 flex items-center justify-center text-white font-bold text-lg active:scale-95 transition-transform"
                      style={{ backgroundColor: "rgba(255,69,0,0.15)" }}
                      aria-label="Remover"
                    >
                      −
                    </button>
                    <span
                      className="w-8 text-center font-bold text-sm"
                      style={{ color: "#FF4500" }}
                    >
                      {quantidade}
                    </span>
                    <button
                      onClick={onAdicionar}
                      className="w-8 h-8 flex items-center justify-center text-white font-bold text-lg active:scale-95 transition-transform"
                      style={{ backgroundColor: "#FF4500" }}
                      aria-label="Adicionar"
                    >
                      +
                    </button>
                  </div>
                ) : (
                  /* Botão + inicial */
                  <button
                    onClick={onAdicionar}
                    className="w-9 h-9 rounded-xl flex items-center justify-center font-bold text-lg text-white active:scale-90 transition-all duration-150"
                    style={{
                      backgroundColor: "#FF4500",
                      boxShadow: "0 4px 12px rgba(255,69,0,0.4)",
                    }}
                    aria-label={`Adicionar ${item.nome}`}
                  >
                    +
                  </button>
                )}
              </div>
            )}
          </div>
        </div>
      </div>
    </div>
  );
}

// ─── Floating Action Bar ──────────────────────────────────────────────────────

function CarrinhoBar({
  totalItens,
  totalValor,
  onAbrir,
}: {
  totalItens: number;
  totalValor: number;
  onAbrir: () => void;
}) {
  return (
    <div
      className="shrink-0 px-4 py-3"
      style={{
        paddingBottom: `max(12px, env(safe-area-inset-bottom))`,
        backgroundColor: "#0B0C10",
        borderTop: "1px solid #2A3644",
        backdropFilter: "blur(20px)",
      }}
    >
      <div className="max-w-xl mx-auto">
        <button
          onClick={onAbrir}
          className="w-full flex items-center justify-between rounded-2xl px-5 py-4 active:scale-[0.98] transition-all duration-150"
          style={{
            background: totalItens === 0
              ? "#1F2833"
              : "linear-gradient(135deg, #FF4500 0%, #CC3700 100%)",
            boxShadow: totalItens > 0 ? "0 8px 24px rgba(255,69,0,0.35)" : "none",
          }}
        >
          {/* Ícone + label */}
          <div className="flex items-center gap-3">
            <div className="relative">
              <svg
                className="w-6 h-6 text-white"
                fill="none"
                stroke="currentColor"
                viewBox="0 0 24 24"
              >
                <path
                  strokeLinecap="round"
                  strokeLinejoin="round"
                  strokeWidth={2}
                  d="M9 5H7a2 2 0 00-2 2v12a2 2 0 002 2h10a2 2 0 002-2V7a2 2 0 00-2-2h-2M9 5a2 2 0 002 2h2a2 2 0 002-2M9 5a2 2 0 012-2h2a2 2 0 012 2"
                />
              </svg>
              {totalItens > 0 && (
                <span
                  className="absolute -top-2 -right-2 w-4 h-4 rounded-full text-xs flex items-center justify-center font-bold text-white"
                  style={{ backgroundColor: "#FFB300", fontSize: "9px" }}
                >
                  {totalItens}
                </span>
              )}
            </div>
            <span
              className="font-bold text-base"
              style={{ color: totalItens === 0 ? "#C5C6C7" : "#FFFFFF" }}
            >
              {totalItens === 0 ? "Carrinho vazio" : "Minha Comanda"}
            </span>
          </div>

          {/* Total */}
          <div className="flex items-center gap-2">
            {totalItens > 0 && (
              <span className="font-extrabold text-white text-base">
                {formatCurrency(totalValor)}
              </span>
            )}
            <svg
              className="w-5 h-5"
              style={{ color: totalItens === 0 ? "#6B7280" : "rgba(255,255,255,0.8)" }}
              fill="none"
              stroke="currentColor"
              viewBox="0 0 24 24"
            >
              <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2} d="M9 5l7 7-7 7" />
            </svg>
          </div>
        </button>
      </div>
    </div>
  );
}

// ─── Modal do Carrinho ────────────────────────────────────────────────────────

function CarrinhoModal({
  carrinho,
  total,
  mesa,
  pedidoEnviado,
  isEnviando,
  onFechar,
  onRemover,
  onAdicionar,
  onConfirmar,
}: {
  carrinho: CarrinhoItem[];
  total: number;
  mesa: number;
  pedidoEnviado: boolean;
  isEnviando: boolean;
  onFechar: () => void;
  onRemover: (id: string) => void;
  onAdicionar: (item: MenuItem) => void;
  onConfirmar: () => Promise<void>;
}) {
  return (
    <div className="fixed inset-0 z-50 flex flex-col justify-end">
      {/* Backdrop */}
      <div
        className="absolute inset-0"
        style={{ backgroundColor: "rgba(0,0,0,0.75)", backdropFilter: "blur(4px)" }}
        onClick={onFechar}
      />

      {/* Sheet */}
      <div
        className="relative rounded-t-3xl flex flex-col max-h-[90dvh]"
        style={{ backgroundColor: "#1F2833", paddingBottom: "env(safe-area-inset-bottom, 16px)" }}
      >
        {/* Handle */}
        <div className="flex justify-center pt-3 pb-1">
          <div className="w-10 h-1 rounded-full" style={{ backgroundColor: "#2A3644" }} />
        </div>

        {/* Cabeçalho */}
        <div
          className="flex items-center justify-between px-5 py-3 border-b"
          style={{ borderColor: "#2A3644" }}
        >
          <div>
            <h2 className="text-white font-extrabold text-xl">Minha Comanda</h2>
            <p className="text-sm" style={{ color: "#C5C6C7" }}>Mesa {mesa}</p>
          </div>
          <button
            onClick={onFechar}
            className="w-9 h-9 rounded-full flex items-center justify-center active:scale-90 transition-transform"
            style={{ backgroundColor: "#2A3644" }}
            aria-label="Fechar"
          >
            <svg className="w-5 h-5 text-white" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2} d="M6 18L18 6M6 6l12 12" />
            </svg>
          </button>
        </div>

        {pedidoEnviado ? (
          /* Tela de Sucesso */
          <div className="flex-1 flex flex-col items-center justify-center px-8 py-12 text-center">
            <div
              className="w-20 h-20 rounded-full flex items-center justify-center text-4xl mb-5"
              style={{ backgroundColor: "rgba(255,69,0,0.15)", border: "2px solid rgba(255,69,0,0.4)" }}
            >
              🔥
            </div>
            <h3 className="text-white text-2xl font-extrabold mb-2">Pedido Enviado!</h3>
            <p className="text-lg font-bold mb-1" style={{ color: "#FF4500" }}>
              {formatCurrency(total)}
            </p>
            <p className="text-sm leading-relaxed mt-2" style={{ color: "#C5C6C7" }}>
              Seu pedido foi enviado para a cozinha. Em breve um de nossos garçons confirmará na mesa.
            </p>
            <button
              onClick={onFechar}
              className="mt-8 px-8 py-3 rounded-2xl font-bold text-white active:scale-95 transition-transform"
              style={{ backgroundColor: "#FF4500" }}
            >
              Fechar
            </button>
          </div>
        ) : carrinho.length === 0 ? (
          /* Carrinho vazio */
          <div className="flex-1 flex flex-col items-center justify-center px-8 py-12 text-center">
            <span className="text-5xl mb-4">🍽️</span>
            <p className="text-white font-bold text-lg mb-1">Nenhum item ainda</p>
            <p className="text-sm" style={{ color: "#C5C6C7" }}>
              Adicione itens do cardápio para montar sua comanda.
            </p>
            <button
              onClick={onFechar}
              className="mt-6 px-6 py-3 rounded-2xl font-semibold active:scale-95 transition-transform"
              style={{ backgroundColor: "#2A3644", color: "#C5C6C7" }}
            >
              Ver Cardápio
            </button>
          </div>
        ) : (
          <>
            {/* Lista de itens */}
            <div className="flex-1 overflow-y-auto px-5 py-3">
              <div className="flex flex-col gap-3">
                {carrinho.map(({ item, quantidade }) => (
                  <div
                    key={item.id}
                    className="flex items-center gap-3 rounded-xl p-3"
                    style={{ backgroundColor: "#252E3A" }}
                  >
                    {/* Controles de qty */}
                    <div
                      className="flex items-center rounded-lg overflow-hidden"
                      style={{ border: "1px solid #FF4500" }}
                    >
                      <button
                        onClick={() => onRemover(item.id)}
                        className="w-7 h-7 flex items-center justify-center font-bold text-white active:scale-90 transition-transform"
                        style={{ backgroundColor: "rgba(255,69,0,0.2)", fontSize: "16px" }}
                      >
                        −
                      </button>
                      <span className="w-7 text-center font-bold text-sm" style={{ color: "#FF4500" }}>
                        {quantidade}
                      </span>
                      <button
                        onClick={() => onAdicionar(item)}
                        className="w-7 h-7 flex items-center justify-center font-bold text-white active:scale-90 transition-transform"
                        style={{ backgroundColor: "#FF4500", fontSize: "16px" }}
                      >
                        +
                      </button>
                    </div>

                    {/* Nome */}
                    <span className="flex-1 font-medium text-sm text-white line-clamp-1">
                      {item.nome}
                    </span>

                    {/* Subtotal */}
                    <span className="font-bold text-sm text-white shrink-0">
                      {formatCurrency(item.preco * quantidade)}
                    </span>
                  </div>
                ))}
              </div>
            </div>

            {/* Rodapé: total + botão */}
            <div
              className="px-5 py-4 border-t"
              style={{ borderColor: "#2A3644" }}
            >
              {/* Subtotal linha */}
              <div className="flex justify-between items-center mb-1">
                <span className="text-sm" style={{ color: "#C5C6C7" }}>Subtotal</span>
                <span className="font-bold text-white">{formatCurrency(total)}</span>
              </div>
              <div className="flex justify-between items-center mb-4">
                <span className="text-sm" style={{ color: "#C5C6C7" }}>Serviço (10%)</span>
                <span className="font-bold text-white">{formatCurrency(total * 0.1)}</span>
              </div>
              <div
                className="flex justify-between items-center pb-4 mb-4 border-b"
                style={{ borderColor: "#2A3644" }}
              >
                <span className="font-extrabold text-white text-lg">Total</span>
                <span className="font-extrabold text-xl" style={{ color: "#FF4500" }}>
                  {formatCurrency(total * 1.1)}
                </span>
              </div>

              <button
                onClick={onConfirmar}
                disabled={isEnviando}
                className="w-full py-4 rounded-2xl font-extrabold text-white text-base transition-all duration-150"
                style={{
                  background: isEnviando
                    ? "#CC3700"
                    : "linear-gradient(135deg, #FF4500 0%, #CC3700 100%)",
                  boxShadow: isEnviando ? "none" : "0 8px 24px rgba(255,69,0,0.4)",
                  opacity: isEnviando ? 0.8 : 1,
                  transform: isEnviando ? "scale(0.98)" : "scale(1)",
                  cursor: isEnviando ? "not-allowed" : "pointer",
                }}
              >
                {isEnviando ? (
                  <span className="flex items-center justify-center gap-2">
                    {/* Spinner SVG inline — sem dependência externa */}
                    <svg
                      className="animate-spin w-5 h-5 text-white"
                      fill="none"
                      viewBox="0 0 24 24"
                    >
                      <circle
                        className="opacity-25"
                        cx="12" cy="12" r="10"
                        stroke="currentColor"
                        strokeWidth="4"
                      />
                      <path
                        className="opacity-75"
                        fill="currentColor"
                        d="M4 12a8 8 0 018-8V0C5.373 0 0 5.373 0 12h4z"
                      />
                    </svg>
                    Enviando pedido...
                  </span>
                ) : (
                  <>🔥 Fazer Pedido · {formatCurrency(total * 1.1)}</>
                )}
              </button>

              <p className="text-center text-xs mt-3" style={{ color: "#6B7280" }}>
                O garçom confirmará o pedido na sua mesa.
              </p>
            </div>
          </>
        )}
      </div>
    </div>
  );
}
// ─── GrillToast ────────────────────────────────────────────────────────────────
// Toast elegante sem biblioteca externa. Usa CSS transition + fixed positioning.
// Fica ancorado no topo da tela com safe-area, e desaparece em 3.5s.

function GrillToast({
  toast,
}: {
  toast: { tipo: "sucesso" | "erro"; msg: string } | null;
}) {
  if (!toast) return null;

  const isSucesso = toast.tipo === "sucesso";

  return (
    <div
      role="alert"
      aria-live="polite"
      className="fixed left-4 right-4 z-[100] transition-all duration-300"
      style={{
        top: `max(16px, env(safe-area-inset-top, 16px))`,
        animation: "grillToastIn 0.35s cubic-bezier(0.34, 1.56, 0.64, 1) forwards",
      }}
    >
      <style>{`
        @keyframes grillToastIn {
          from { opacity: 0; transform: translateY(-16px) scale(0.95); }
          to   { opacity: 1; transform: translateY(0)    scale(1); }
        }
      `}</style>

      <div
        className="flex items-start gap-3 px-4 py-3.5 rounded-2xl max-w-xl mx-auto"
        style={{
          backgroundColor: isSucesso ? "#1a3a1f" : "#3a1a1a",
          border: `1px solid ${isSucesso ? "rgba(74,222,128,0.4)" : "rgba(255,69,0,0.4)"}`,
          boxShadow: isSucesso
            ? "0 8px 32px rgba(0,0,0,0.6), 0 0 0 1px rgba(74,222,128,0.1)"
            : "0 8px 32px rgba(0,0,0,0.6), 0 0 0 1px rgba(255,69,0,0.1)",
          backdropFilter: "blur(20px)",
        }}
      >
        {/* Ícone */}
        <div
          className="w-8 h-8 rounded-full flex items-center justify-center shrink-0 mt-0.5"
          style={{
            backgroundColor: isSucesso
              ? "rgba(74,222,128,0.15)"
              : "rgba(255,69,0,0.15)",
          }}
        >
          {isSucesso ? (
            // Check icon
            <svg className="w-4 h-4" viewBox="0 0 24 24" fill="none" stroke="#4ade80" strokeWidth="2.5">
              <path strokeLinecap="round" strokeLinejoin="round" d="M5 13l4 4L19 7" />
            </svg>
          ) : (
            // X icon
            <svg className="w-4 h-4" viewBox="0 0 24 24" fill="none" stroke="#FF4500" strokeWidth="2.5">
              <path strokeLinecap="round" strokeLinejoin="round" d="M6 18L18 6M6 6l12 12" />
            </svg>
          )}
        </div>

        {/* Texto */}
        <div className="flex-1 min-w-0">
          <p
            className="font-bold text-sm leading-snug"
            style={{ color: isSucesso ? "#4ade80" : "#FF4500" }}
          >
            {isSucesso ? "Pedido enviado!" : "Ops, algo deu errado"}
          </p>
          <p
            className="text-xs mt-0.5 leading-snug"
            style={{ color: isSucesso ? "#86efac" : "#C5C6C7" }}
          >
            {toast.msg}
          </p>
        </div>

        {/* Barra de progresso */}
        <div
          className="absolute bottom-0 left-0 right-0 h-0.5 rounded-b-2xl"
          style={{
            backgroundColor: isSucesso ? "#4ade80" : "#FF4500",
            animation: "grillToastBar 3.5s linear forwards",
          }}
        />
        <style>{`
          @keyframes grillToastBar {
            from { width: 100%; opacity: 0.6; }
            to   { width: 0%;   opacity: 0.3; }
          }
        `}</style>
      </div>
    </div>
  );
}
