# Fontes do card de duelo

Coloque aqui os arquivos **woff2** (recomendado) ou **woff** das fontes licenciadas.

## 1ª linha do título (cidade — ex.: ITAPIPOCA)

| Arquivo | Fonte |
|---------|--------|
| `impact-italic.woff2` | Impact Italic |
| `machine.woff2` | Machine |
| `league-gothic-italic.woff2` | League Gothic Italic |

Padrão do app: **Impact Italic** (com fallback para Impact do sistema no Windows).

## Subtítulo (ex.: 2ª edição)

Carregado via **Google Fonts** (não precisa de arquivos locais): Bebas Neue, Oswald, Anton.

## 2ª linha do título (ex.: FIGHT)

| Arquivo | Fonte |
|---------|--------|
| `road-rage.woff2` | Road Rage |
| `true-lies.woff2` | True Lies |
| `edo-sz.woff2` | Edo SZ |
| `levi-brush.woff2` | Levi Brush |

Converta de `.otf`/`.ttf` com [fontello](https://fontello.com/) ou `woff2_compress`.

Use apenas fontes para as quais você tem licença comercial, se aplicável.

## Pôster IA (referência por evento)

No torneio, envie **uma imagem de referência** (PNG/JPG do pôster criado no ChatGPT) pelo painel **Referência do pôster**. Cada luta gera um pôster via OpenAI `images/edits` (`gpt-image-1` por padrão; opcional `OPENAI_IMAGE_MODEL` no ambiente Convex). Variáveis: `OPENAI_API_KEY` (obrigatória). A geração consome créditos OpenAI por luta.

**Fotos dos inscritos:** quando há foto na inscrição, o servidor compõe em camadas: base OpenAI (sem silhuetas) → fotos reais → camada frontal opcional → faixa de rodapé (nomes por cima das fotos). Fundo transparente ou recorte ajuda; corpo inteiro também funciona. Use **Gerar novamente** após mudar referência ou frontal (`promptVersion` 7+).

**Camada frontal (opcional):** no painel de referência do evento, envie um PNG transparente (cerca/fumaça). Mesma ideia do Pôster híbrido (`itapipoca-foreground.png` em `public/fightcards/`).

**Logo do Unidade:** enviada à OpenAI junto com a referência para aparecer no layout. Cadastre em configurações do Unidade (`logo` / `logoUrl`).
