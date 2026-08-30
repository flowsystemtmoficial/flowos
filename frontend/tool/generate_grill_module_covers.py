#!/usr/bin/env python3
"""Capas Cardápio, Financeiro e Delivery são geradas por IA — não sobrescrever aqui."""

from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "assets" / "capas" / "grillflow"


def main() -> None:
    print("Capas cover_cardapio.jpg, cover_financeiro.jpg e cover_delivery.jpg são mantidas via IA.")
    print(f"Diretório: {OUT}")


if __name__ == "__main__":
    main()
