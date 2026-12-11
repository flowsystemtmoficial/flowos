import { describe, expect, it } from "vitest";
import {
  buildWhatsAppHref,
  isValidWhatsApp,
  normalizeWhatsAppPhone,
} from "./whatsapp";

describe("whatsapp", () => {
  it("normaliza telefone brasileiro com DDD", () => {
    expect(normalizeWhatsAppPhone("(11) 98765-4321")).toBe("5511987654321");
  });

  it("mantém número já com código do país", () => {
    expect(normalizeWhatsAppPhone("5511987654321")).toBe("5511987654321");
  });

  it("valida comprimento mínimo", () => {
    expect(isValidWhatsApp("11987654321")).toBe(true);
    expect(isValidWhatsApp("123")).toBe(false);
  });

  it("monta link wa.me com mensagem", () => {
    expect(buildWhatsAppHref("11987654321", "Olá")).toBe(
      "https://wa.me/5511987654321?text=Ol%C3%A1",
    );
  });
});
