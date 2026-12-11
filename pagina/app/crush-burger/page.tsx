"use client";

import React, { useState, useEffect, useRef } from "react";
import Image from "next/image";

// Definindo o tipo de item do menu
interface MenuItem {
  id: string;
  nome: string;
  descricao: string;
  preco: number;
  imagem: string;
  tag?: string;
}

// Categorias e seus respectivos itens do menu
interface Category {
  id: string;
  nome: string;
  itens: MenuItem[];
}

const MENU_DATA: Category[] = [
  {
    id: "destaques",
    nome: "Destaques",
    itens: [
      {
        id: "smash-crush",
        nome: "Smash Crush Duplo",
        descricao: "Dois blends smash de 90g ultra prensados com crostinha, muito queijo cheddar derretido, fatias crocantes de bacon e maionese artesanal no pão brioche perfeitamente selado.",
        preco: 34.90,
        imagem: "/images/smash_double.png",
        tag: "🔥 Mais Pedido"
      },
      {
        id: "truffle-ribs",
        nome: "Truffle Premium Ribs",
        descricao: "Blend de costela bovina premium de 180g grelhado no fogo, queijo gouda derretido, rúcula fresca e nossa maionese trufada artesanal de alho negro no pão brioche.",
        preco: 42.90,
        imagem: "/images/truffle_ribs.png",
        tag: "⭐ Chef Indica"
      }
    ]
  },
  {
    id: "hamburgueres",
    nome: "Hambúrgueres",
    itens: [
      {
        id: "smash-crush-menu",
        nome: "Smash Crush Duplo",
        descricao: "Dois blends smash de 90g ultra prensados com crostinha, muito queijo cheddar derretido, fatias crocantes de bacon e maionese artesanal no pão brioche perfeitamente selado.",
        preco: 34.90,
        imagem: "/images/smash_double.png",
        tag: "🔥 Mais Pedido"
      },
      {
        id: "truffle-ribs-menu",
        nome: "Truffle Premium Ribs",
        descricao: "Blend de costela bovina premium de 180g grelhado no fogo, queijo gouda derretido, rúcula fresca e nossa maionese trufada artesanal de alho negro no pão brioche.",
        preco: 42.90,
        imagem: "/images/truffle_ribs.png",
        tag: "⭐ Chef Indica"
      },
      {
        id: "crush-classic",
        nome: "Crush Classic Burger",
        descricao: "Blend artesanal bovino de 150g grelhado no fogo, queijo prato derretido, alface americana fresca, tomate italiano, cebola roxa picadinha e molho Crush secreto da casa no pão de brioche.",
        preco: 29.90,
        imagem: "/images/hero_burger.png"
      }
    ]
  },
  {
    id: "porcoes",
    nome: "Porções",
    itens: [
      {
        id: "rusticas",
        nome: "Batatas Rústicas com Alecrim",
        descricao: "Batatas rústicas douradas e super crocantes, salpicadas com flor de sal, páprica defumada e ramos de alecrim fresco. Acompanha maionese verde artesanal.",
        preco: 22.90,
        imagem: "/images/rustica_fries.png",
        tag: "🍟 Crocante"
      },
      {
        id: "wings",
        nome: "Sticky BBQ Chicken Wings",
        descricao: "Coxinhas da asa de frango super crocantes vitrificadas com nosso molho barbecue defumado artesanal levemente adocicado e salpicadas com sementes de gergelim.",
        preco: 28.90,
        imagem: "/images/chicken_wings.png"
      }
    ]
  },
  {
    id: "bebidas",
    nome: "Bebidas",
    itens: [
      {
        id: "shake",
        nome: "Shake Doce de Leite Trufado",
        descricao: "Milkshake ultra cremoso preparado com doce de leite premium, coberto com chantilly fresco, calda de caramelo e crocantes de biscoito de especiarias.",
        preco: 24.90,
        imagem: "/images/shake_caramel.png",
        tag: "🥤 Sobremesa"
      },
      {
        id: "soda",
        nome: "Soda Citrus Artesanal",
        descricao: "Refresco gaseificado natural com infusão de capim-limão, suco de limão siciliano e tahiti espremidos na hora, muito gelo e rodelas de limão.",
        preco: 12.90,
        imagem: "/images/cold_soda.png",
        tag: "🍃 Refrescante"
      }
    ]
  }
];

interface CartItem {
  id: string;
  nome: string;
  preco: number;
  quantidade: number;
}

export default function DigitalMenu() {
  const [cart, setCart] = useState<CartItem[]>([]);
  const [activeCategory, setActiveCategory] = useState("destaques");
  const categoryRefs = useRef<{ [key: string]: HTMLElement | null }>({});
  const tabContainerRef = useRef<HTMLDivElement>(null);

  // Calcula itens totais e subtotal
  const totalItems = cart.reduce((sum, item) => sum + item.quantidade, 0);
  const subtotal = cart.reduce((sum, item) => sum + item.preco * item.quantidade, 0);

  // Manipulação de itens no carrinho
  const addToCart = (item: MenuItem) => {
    setCart((prevCart) => {
      const existing = prevCart.find((i) => i.id === item.id);
      if (existing) {
        return prevCart.map((i) =>
          i.id === item.id ? { ...i, quantidade: i.quantidade + 1 } : i
        );
      }
      return [...prevCart, { id: item.id, nome: item.nome, preco: item.preco, quantidade: 1 }];
    });
  };

  const removeFromCart = (itemId: string) => {
    setCart((prevCart) => {
      const existing = prevCart.find((i) => i.id === itemId);
      if (existing && existing.quantidade > 1) {
        return prevCart.map((i) =>
          i.id === itemId ? { ...i, quantidade: i.quantidade - 1 } : i
        );
      }
      return prevCart.filter((i) => i.id !== itemId);
    });
  };

  const getItemQty = (itemId: string): number => {
    const item = cart.find((i) => i.id === itemId);
    return item ? item.quantidade : 0;
  };

  // Scroll suave para a seção da categoria correspondente
  const scrollToCategory = (categoryId: string) => {
    setActiveCategory(categoryId);
    const element = categoryRefs.current[categoryId];
    if (element) {
      const headerOffset = 140; // Altura aproximada do header fixo + navegação
      const elementPosition = element.getBoundingClientRect().top + window.scrollY;
      const offsetPosition = elementPosition - headerOffset;

      window.scrollTo({
        top: offsetPosition,
        behavior: "smooth",
      });
    }
  };

  // Observador para atualizar a aba ativa conforme o scroll
  useEffect(() => {
    const observers: IntersectionObserver[] = [];
    const options = {
      root: null,
      rootMargin: "-150px 0px -60% 0px", // Foca no centro/topo da tela do celular
      threshold: 0,
    };

    const handleIntersection = (entries: IntersectionObserverEntry[]) => {
      entries.forEach((entry) => {
        if (entry.isIntersecting) {
          const categoryId = entry.target.id;
          setActiveCategory(categoryId);

          // Centraliza a aba ativa no scroll horizontal
          const tabButton = document.getElementById(`tab-${categoryId}`);
          if (tabButton && tabContainerRef.current) {
            const container = tabContainerRef.current;
            const containerWidth = container.offsetWidth;
            const tabOffsetLeft = tabButton.offsetLeft;
            const tabWidth = tabButton.offsetWidth;

            container.scrollTo({
              left: tabOffsetLeft - containerWidth / 2 + tabWidth / 2,
              behavior: "smooth",
            });
          }
        }
      });
    };

    const observer = new IntersectionObserver(handleIntersection, options);

    MENU_DATA.forEach((cat) => {
      const el = document.getElementById(cat.id);
      if (el) {
        observer.observe(el);
      }
    });

    return () => {
      observer.disconnect();
    };
  }, []);

  // Enviar pedido formatado para o WhatsApp
  const handleWhatsAppCheckout = () => {
    if (cart.length === 0) return;

    // Número de telefone do restaurante mockado (pode ser configurado)
    const phone = "5511999999999"; 
    
    let message = "🍔 *NOVO PEDIDO - CRUSH BURGER* 🍔\n\n";
    message += "Olá! Gostaria de fazer o seguinte pedido:\n";
    message += "─────────────────────────\n";
    
    cart.forEach((item) => {
      const totalItem = (item.preco * item.quantidade).toFixed(2).replace(".", ",");
      const precoUnitario = item.preco.toFixed(2).replace(".", ",");
      message += `*${item.quantidade}x* ${item.nome}\n`;
      message += `└ _(R$ ${precoUnitario} cada)_ ➔ *R$ ${totalItem}*\n\n`;
    });

    message += "─────────────────────────\n";
    message += `*SUBTOTAL:* R$ ${subtotal.toFixed(2).replace(".", ",")}\n`;
    message += "*TAXA DE ENTREGA:* A combinar\n";
    message += `*TOTAL:* R$ ${subtotal.toFixed(2).replace(".", ",")}\n\n`;
    message += "💬 _Por favor, me envie o tempo estimado de entrega e chaves Pix para pagamento._";

    const encodedText = encodeURIComponent(message);
    window.open(`https://wa.me/${phone}?text=${encodedText}`, "_blank");
  };

  return (
    <div 
      className="min-h-screen text-white font-sans antialiased selection:bg-amber-500/30 bg-cover bg-center bg-no-repeat bg-fixed relative"
      style={{ backgroundImage: "linear-gradient(to bottom, rgba(0, 0, 0, 0.85), rgba(0, 0, 0, 0.8)), url('/images/site_background.png')" }}
    >
      {/* Container simulando Celular em Desktop, e 100% em Mobile */}
      <div className="max-w-md mx-auto min-h-screen bg-black/80 border-x border-white/10 shadow-[0_0_100px_rgba(0,0,0,0.95)] relative pb-32 backdrop-blur-2xl">
        
        {/* Sticky Header */}
        <header className="sticky top-0 z-40 backdrop-blur-lg bg-black/80 border-b border-white/5 transition-all duration-300">
          <div className="flex items-center justify-between px-6 py-4">
            {/* Logo */}
            <div className="flex items-center gap-2">
              <span className="text-xl font-black tracking-tighter bg-gradient-to-r from-amber-400 via-amber-500 to-orange-500 bg-clip-text text-transparent">
                CRUSH
              </span>
              <span className="text-xl font-black tracking-tighter text-white">
                BURGER
              </span>
            </div>

            {/* Status Indicator */}
            <div className="flex items-center gap-2 bg-white/5 backdrop-blur-md px-3 py-1.5 rounded-full border border-white/10 shadow-sm">
              <span className="relative flex h-2 w-2">
                <span className="animate-ping absolute inline-flex h-full w-full rounded-full bg-emerald-400 opacity-75"></span>
                <span className="relative inline-flex rounded-full h-2 w-2 bg-emerald-500"></span>
              </span>
              <span className="text-xs font-semibold text-emerald-400 tracking-wide uppercase">
                Aberto
              </span>
            </div>
          </div>

          {/* Category Navigation (Horizontal Scroll) */}
          <div 
            ref={tabContainerRef}
            className="flex items-center gap-2 px-6 pb-4 overflow-x-auto no-scrollbar scroll-smooth"
          >
            {MENU_DATA.map((cat) => {
              const isActive = activeCategory === cat.id;
              return (
                <button
                  key={cat.id}
                  id={`tab-${cat.id}`}
                  onClick={() => scrollToCategory(cat.id)}
                  className={`flex-none px-4 py-2 rounded-full text-sm font-bold tracking-wide transition-all duration-300 transform active:scale-95 ${
                    isActive
                      ? "bg-amber-500 text-black shadow-md shadow-amber-500/20 scale-105"
                      : "bg-white/5 text-slate-300 hover:bg-white/10 border border-white/5"
                  }`}
                >
                  {cat.nome}
                </button>
              );
            })}
          </div>
        </header>

        {/* Hero Section */}
        <section className="relative h-64 w-full overflow-hidden">
          <Image
            src="/images/hero_burger.png"
            alt="Delicious Premium Burger"
            fill
            priority
            className="object-cover object-center transform scale-105 motion-safe:animate-[pulse_10s_ease-in-out_infinite]"
          />
          {/* Overlay Escuro com Gradiente para fazer o texto e os cards saltarem aos olhos */}
          <div className="absolute inset-0 bg-gradient-to-t from-black via-black/40 to-transparent"></div>
          
          <div className="absolute bottom-6 left-6 right-6">
            <span className="inline-block bg-amber-500 text-black text-[10px] font-black uppercase tracking-widest px-2.5 py-1 rounded-md mb-2 shadow-sm">
              Premium Gourmet
            </span>
            <h1 className="text-3xl font-extrabold tracking-tight text-white drop-shadow-md leading-tight">
              O Melhor Burger <br />
              <span className="text-transparent bg-clip-text bg-gradient-to-r from-amber-400 to-amber-500">
                da Cidade
              </span>
            </h1>
            <p className="text-xs text-slate-300 mt-1 font-medium tracking-wide">
              Ingredientes nobres, grelhados no fogo de verdade.
            </p>
          </div>
        </section>

        {/* Menu Sections */}
        <main className="px-6 mt-6 space-y-8">
          {MENU_DATA.map((category) => (
            <section
              key={category.id}
              id={category.id}
              ref={(el) => {
                categoryRefs.current[category.id] = el;
              }}
              className="space-y-4 scroll-mt-36"
            >
              {/* Category Header */}
              <div className="flex items-center justify-between border-b border-white/5 pb-2">
                <h2 className="text-xl font-black text-white tracking-wide uppercase">
                  {category.nome}
                </h2>
                <span className="text-xs text-slate-400 font-semibold bg-white/5 px-2 py-0.5 rounded-full border border-white/5">
                  {category.itens.length} {category.itens.length === 1 ? "item" : "itens"}
                </span>
              </div>

              {/* Items List */}
              <div className="space-y-4">
                {category.itens.map((item) => {
                  const qty = getItemQty(item.id);
                  return (
                    <div
                      key={item.id}
                      className="flex items-center gap-4 p-3 rounded-2xl bg-white/[0.03] border border-white/5 backdrop-blur-md hover:border-white/10 hover:bg-white/[0.05] transition-all duration-300 group shadow-md"
                    >
                      {/* Image Left */}
                      <div className="relative w-24 h-24 flex-none overflow-hidden rounded-xl bg-slate-900 border border-white/10 group-hover:scale-[1.02] transition-transform duration-300">
                        <Image
                          src={item.imagem}
                          alt={item.nome}
                          fill
                          className="object-cover"
                          sizes="96px"
                        />
                      </div>

                      {/* Content Right */}
                      <div className="flex-1 min-w-0 space-y-1">
                        <div className="flex items-center gap-1.5 flex-wrap">
                          <h3 className="font-extrabold text-base text-white tracking-tight truncate">
                            {item.nome}
                          </h3>
                          {item.tag && (
                            <span className="text-[9px] font-bold px-1.5 py-0.5 rounded bg-amber-500/10 text-amber-400 border border-amber-500/20">
                              {item.tag}
                            </span>
                          )}
                        </div>
                        
                        <p className="text-xs text-slate-400 leading-snug line-clamp-2 pr-2">
                          {item.descricao}
                        </p>

                        <div className="flex items-center justify-between pt-1">
                          {/* Price */}
                          <span className="font-extrabold text-base text-amber-500 tracking-tight">
                            R$ {item.preco.toFixed(2).replace(".", ",")}
                          </span>

                          {/* Control Button / Counter */}
                          {qty > 0 ? (
                            <div className="flex items-center gap-3.5 bg-amber-500 text-black h-8 rounded-full px-2.5 shadow-md shadow-amber-500/15 transform scale-100 transition-all duration-300 font-bold text-sm">
                              <button
                                onClick={() => removeFromCart(item.id)}
                                className="flex items-center justify-center w-5 h-5 rounded-full hover:bg-amber-600 active:scale-90 transition-all text-black font-black text-lg focus:outline-none"
                              >
                                {/* Minus Icon */}
                                <svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 20 20" fill="currentColor" className="w-4 h-4">
                                  <path fillRule="evenodd" d="M3 10a.75.75 0 01.75-.75h12.5a.75.75 0 010 1.5H3.75A.75.75 0 013 10z" clipRule="evenodd" />
                                </svg>
                              </button>
                              <span className="w-4 text-center font-black select-none text-xs">
                                {qty}
                              </span>
                              <button
                                onClick={() => addToCart(item)}
                                className="flex items-center justify-center w-5 h-5 rounded-full hover:bg-amber-600 active:scale-90 transition-all text-black font-black text-lg focus:outline-none"
                              >
                                {/* Plus Icon */}
                                <svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 20 20" fill="currentColor" className="w-4 h-4">
                                  <path fillRule="evenodd" d="M10 3a.75.75 0 01.75.75v5.25h5.25a.75.75 0 010 1.5h-5.25v5.25a.75.75 0 01-1.5 0v-5.25H3.75a.75.75 0 010-1.5h5.25V3.75A.75.75 0 0110 3z" clipRule="evenodd" />
                                </svg>
                              </button>
                            </div>
                          ) : (
                            <button
                              onClick={() => addToCart(item)}
                              className="flex items-center justify-center w-8 h-8 rounded-full bg-white/5 border border-white/10 text-white hover:bg-amber-500 hover:text-black hover:border-amber-500 hover:shadow-lg hover:shadow-amber-500/15 active:scale-90 transition-all duration-300 focus:outline-none"
                            >
                              {/* Plus Icon */}
                              <svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 20 20" fill="currentColor" className="w-4 h-4">
                                <path fillRule="evenodd" d="M10 3a.75.75 0 01.75.75v5.25h5.25a.75.75 0 010 1.5h-5.25v5.25a.75.75 0 01-1.5 0v-5.25H3.75a.75.75 0 010-1.5h5.25V3.75A.75.75 0 0110 3z" clipRule="evenodd" />
                              </svg>
                            </button>
                          )}
                        </div>
                      </div>
                    </div>
                  );
                })}
              </div>
            </section>
          ))}
        </main>

        {/* Floating Cart Bar (Sticky Bottom) - Surge apenas se tiver itens no carrinho */}
        {totalItems > 0 && (
          <div className="fixed bottom-6 left-1/2 -translate-x-1/2 w-full max-w-md px-6 z-50 animate-[slideUp_0.4s_cubic-bezier(0.16,1,0.3,1)]">
            <div className="flex items-center justify-between p-4 rounded-2xl backdrop-blur-lg bg-slate-900/90 border border-white/10 shadow-2xl shadow-black/80">
              {/* Left Side: Items & Price */}
              <div className="flex flex-col">
                <span className="text-[10px] text-slate-400 font-extrabold uppercase tracking-widest">
                  Seu Carrinho
                </span>
                <div className="flex items-center gap-1.5">
                  <span className="text-sm font-extrabold text-white">
                    {totalItems} {totalItems === 1 ? "Item" : "Itens"}
                  </span>
                  <span className="text-slate-600 font-black">•</span>
                  <span className="text-base font-black text-amber-500">
                    R$ {subtotal.toFixed(2).replace(".", ",")}
                  </span>
                </div>
              </div>

              {/* Right Side: Checkout Button */}
              <button
                onClick={handleWhatsAppCheckout}
                className="flex items-center gap-2 px-5 py-3.5 rounded-xl bg-emerald-600 hover:bg-emerald-500 active:scale-95 transition-all duration-300 text-white font-extrabold text-sm shadow-lg shadow-emerald-600/25 focus:outline-none"
              >
                {/* WhatsApp SVG Icon */}
                <svg
                  className="w-5 h-5 fill-current"
                  viewBox="0 0 24 24"
                  xmlns="http://www.w3.org/2000/svg"
                >
                  <path d="M.057 24l1.687-6.163c-1.041-1.804-1.588-3.849-1.587-5.946C.06 5.348 5.397.01 12.008.01c3.202.001 6.212 1.246 8.477 3.514 2.266 2.268 3.507 5.28 3.505 8.484-.004 6.657-5.34 11.997-11.953 11.997-2.005-.001-3.973-.5-5.739-1.453L0 24zm6.59-4.846c1.6.95 3.188 1.449 4.825 1.451 5.436 0 9.86-4.37 9.864-9.799.002-2.63-1.023-5.101-2.885-6.965C16.49 1.977 14.032.951 11.41.951 5.975.951 1.548 5.323 1.545 10.75c-.001 1.674.452 3.3 1.311 4.757l-.955 3.486 3.576-.938c1.432.784 2.946 1.107 4.17 1.107zm11.194-6.84c-.3-.15-1.782-.876-2.057-.976-.275-.1-.475-.15-.675.15-.2.3-.775.976-.95 1.176-.175.2-.35.225-.65.075-1.025-.512-1.794-1.062-2.482-2.25-.18-.3-.18-.624-.03-.773.136-.135.3-.35.45-.525.15-.175.2-.3.3-.5.1-.2.05-.375-.025-.525-.075-.15-.675-1.625-.925-2.225-.244-.589-.493-.51-.675-.519-.175-.009-.375-.01-.575-.01-.2 0-.525.075-.8 1.05-.275.975-1.05 2.175-1.05 2.175s.825 1.45 2.375 2.1c1.55.65 2.225.5 2.7.425.475-.075 1.782-.725 2.032-1.425.25-.7.25-1.3 1.75-1.425zm-2.007-.075z" />
                </svg>
                Pedir no WhatsApp
              </button>
            </div>
          </div>
        )}

      </div>

      {/* Estilos e Keyframes de Animação locais embutidos */}
      <style jsx global>{`
        @keyframes slideUp {
          from {
            transform: translate(-50%, 100%) scale(0.9);
            opacity: 0;
          }
          to {
            transform: translate(-50%, 0) scale(1);
            opacity: 1;
          }
        }
      `}</style>
    </div>
  );
}
