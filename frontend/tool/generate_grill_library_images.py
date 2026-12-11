#!/usr/bin/env python3
"""Gera imagens da biblioteca de cardápio GrillFlow."""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

OUT = Path(__file__).resolve().parent.parent / "assets" / "grillflow" / "biblioteca"
SIZE = 512

CATEGORY_STYLE = {
    "Carnes": ((139, 37, 0), (255, 69, 0), "🥩"),
    "Acompanhamentos": ((180, 120, 0), (255, 179, 0), "🍚"),
    "Bebidas": ((13, 71, 161), (66, 165, 245), "🥤"),
    "Sobremesas": ((136, 14, 79), (244, 143, 177), "🍮"),
    "Entradas": ((27, 94, 32), (102, 187, 106), "🧄"),
}

ITEMS = [
    ("picanha", "Picanha", "Carnes"),
    ("alcatra", "Alcatra", "Carnes"),
    ("maminha", "Maminha", "Carnes"),
    ("fraldinha", "Fraldinha", "Carnes"),
    ("costela_porco", "Costela de Porco", "Carnes"),
    ("linguica_toscana", "Linguiça Toscana", "Carnes"),
    ("coracao_frango", "Coração de Frango", "Carnes"),
    ("medalhao_file", "Medalhão de Filé", "Carnes"),
    ("cupim", "Cupim", "Carnes"),
    ("contrafile", "Contrafilé", "Carnes"),
    ("queijo_coalho", "Queijo Coalho", "Carnes"),
    ("picanha_maturata", "Picanha Maturata", "Carnes"),
    ("arroz_branco", "Arroz Branco", "Acompanhamentos"),
    ("farofa_bacon", "Farofa de Bacon", "Acompanhamentos"),
    ("vinagrete", "Vinagrete", "Acompanhamentos"),
    ("mandioca_frita", "Mandioca Frita", "Acompanhamentos"),
    ("polenta", "Polenta", "Acompanhamentos"),
    ("batata_frita", "Batata Frita", "Acompanhamentos"),
    ("salada_tropical", "Salada Tropical", "Acompanhamentos"),
    ("torrada_alho", "Torrada com Alho", "Acompanhamentos"),
    ("coca_cola_lata", "Coca-Cola Lata", "Bebidas"),
    ("guarana_antarctica", "Guaraná Antarctica", "Bebidas"),
    ("agua_mineral", "Água Mineral", "Bebidas"),
    ("suco_limao", "Suco de Limão", "Bebidas"),
    ("cerveja_original", "Cerveja Original", "Bebidas"),
    ("cerveja_heineken", "Cerveja Heineken", "Bebidas"),
    ("caipirinha", "Caipirinha", "Bebidas"),
    ("agua_coco", "Água de Coco", "Bebidas"),
    ("suco_abacaxi", "Suco de Abacaxi", "Bebidas"),
    ("cha_gelado", "Chá Gelado", "Bebidas"),
    ("pudim_leite", "Pudim de Leite", "Sobremesas"),
    ("petit_gateau", "Petit Gateau", "Sobremesas"),
    ("romeu_julieta", "Romeu e Julieta", "Sobremesas"),
    ("sorvete_creme", "Sorvete de Creme", "Sobremesas"),
    ("bananada", "Bananada", "Sobremesas"),
    ("pao_alho", "Pão de Alho", "Entradas"),
    ("bolinho_mandioca", "Bolinho de Mandioca", "Entradas"),
    ("escondidinho_cupim", "Escondidinho de Cupim", "Entradas"),
    ("caldo_mandioca", "Caldo de Mandioca", "Entradas"),
    ("torresmo", "Torresmo", "Entradas"),
]


def gradient(draw, c1, c2):
    for y in range(SIZE):
        t = y / (SIZE - 1)
        r = int(c1[0] + (c2[0] - c1[0]) * t)
        g = int(c1[1] + (c2[1] - c1[1]) * t)
        b = int(c1[2] + (c2[2] - c1[2]) * t)
        draw.line([(0, y), (SIZE, y)], fill=(r, g, b))


def load_font(size):
    for path in (
        "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
        "/usr/share/fonts/truetype/liberation/LiberationSans-Bold.ttf",
    ):
        p = Path(path)
        if p.exists():
            return ImageFont.truetype(str(p), size)
    return ImageFont.load_default()


def wrap_text(draw, text, font, max_width):
    words = text.split()
    lines, current = [], words[0] if words else ""
    for word in words[1:]:
        test = f"{current} {word}"
        if draw.textlength(test, font=font) <= max_width:
            current = test
        else:
            lines.append(current)
            current = word
    if current:
        lines.append(current)
    return lines


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    title_font = load_font(42)
    cat_font = load_font(24)
    emoji_font = load_font(96)

    for slug, name, category in ITEMS:
        c1, c2, _ = CATEGORY_STYLE[category]
        img = Image.new("RGB", (SIZE, SIZE))
        draw = ImageDraw.Draw(img)
        gradient(draw, c1, c2)

        overlay = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
        od = ImageDraw.Draw(overlay)
        od.rounded_rectangle((24, SIZE - 170, SIZE - 24, SIZE - 24), radius=28, fill=(0, 0, 0, 150))
        img = Image.alpha_composite(img.convert("RGBA"), overlay)
        draw = ImageDraw.Draw(img)

        cat_lines = wrap_text(draw, category.upper(), cat_font, SIZE - 80)
        y_cat = SIZE - 155
        for line in cat_lines:
            draw.text((40, y_cat), line, fill=(255, 255, 255, 180), font=cat_font)
            y_cat += 28

        name_lines = wrap_text(draw, name, title_font, SIZE - 80)
        y_name = SIZE - 115
        for line in name_lines:
            draw.text((40, y_name), line, fill=(255, 255, 255, 255), font=title_font)
            y_name += 46

        img.convert("RGB").save(OUT / f"{slug}.png", optimize=True)
        print(f"generated {slug}.png")

    print(f"Done: {len(ITEMS)} images in {OUT}")


if __name__ == "__main__":
    main()
