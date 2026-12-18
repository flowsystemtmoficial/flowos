# docs — Documentação do Ecossistema FlowOS

Documentação de negócio, operação e produtos do ecossistema FlowOS.

## Estrutura

```
docs/
├── MONOREPO.md        → CI/deploy do monorepo (fonte de verdade do fluxo atual)
├── PRODUCT-MAP.md     → Produtos, jornadas e rotas
├── ROADMAP.md         → Milestones
├── A360-FABRICA.md    → Fábrica de software multi-agente (CLI A360)
├── produtos/          → Documentação por produto
│   ├── fitflow/       → Oferta atual, DNS/PWA, infraestrutura e dados
│   ├── grillflow/     → Oferta atual
│   ├── imobgrowth/    → Planos e teste de Pix
│   └── triforce/      → Mentor, memória, mapa da empresa, mercados e infraestruturas de IA
├── operacao/          → Acesso à VPS, WhatsApp, Instagram e comunicação com IA
├── manuais/           → Manuais operacionais dos produtos
├── mindmaps/          → Fluxos de mapas mentais
├── conteudo/          → Conteúdo de marketing e artigos de referência
└── templates/         → Templates de sites (projetos completos, não são documentos)
```

Arquivos citados por agentes e skills (`MONOREPO.md`, `PRODUCT-MAP.md`, `ROADMAP.md`, `A360-FABRICA.md`) ficam na raiz de `docs/` para manter os caminhos estáveis.
