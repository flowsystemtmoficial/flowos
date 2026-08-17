import { describe, expect, it } from "vitest";
import { buildPixCopiaECola, crc16Ccitt, formatEmvAmount } from "./pixEmv";

describe("formatEmvAmount", () => {
  it("formats positive amounts with two decimals", () => {
    expect(formatEmvAmount(10)).toBe("10.00");
    expect(formatEmvAmount(99.9)).toBe("99.90");
  });

  it("rejects invalid amounts", () => {
    expect(() => formatEmvAmount(0)).toThrow("Valor Pix inválido.");
    expect(() => formatEmvAmount(-1)).toThrow("Valor Pix inválido.");
  });
});

describe("crc16Ccitt", () => {
  it("returns 4-char uppercase hex", () => {
    const crc = crc16Ccitt("000201");
    expect(crc).toMatch(/^[0-9A-F]{4}$/);
  });
});

describe("buildPixCopiaECola", () => {
  it("builds payload starting with EMV header and ending with CRC", () => {
    const payload = buildPixCopiaECola({
      key: "test@example.com",
      merchantName: "Academia Teste",
      amount: 50,
    });
    expect(payload.startsWith("000201")).toBe(true);
    expect(payload).toContain("6304");
  });

  it("requires pix key", () => {
    expect(() => buildPixCopiaECola({ key: "", merchantName: "CT" })).toThrow(
      "Chave Pix obrigatória.",
    );
  });
});
