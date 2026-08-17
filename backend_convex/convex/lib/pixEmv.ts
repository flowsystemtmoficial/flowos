export type BuildPixCopiaEColaArgs = {
  key: string;
  merchantName: string;
  merchantCity?: string;
  amount?: number;
  txid?: string;
};

const DEFAULT_CITY = "BRASILIA";

function tlv(id: string, value: string): string {
  const len = value.length.toString().padStart(2, "0");
  return `${id}${len}${value}`;
}

function normalizeEmvText(value: string, maxLen: number): string {
  const normalized = value
    .normalize("NFD")
    .replace(/[\u0300-\u036f]/g, "")
    .trim();
  if (!normalized) return "NA";
  return normalized.slice(0, maxLen);
}

/** Formata valor monetário para o campo 54 do EMV Pix. */
export function formatEmvAmount(amount: number): string {
  if (!Number.isFinite(amount) || amount <= 0) {
    throw new Error("Valor Pix inválido.");
  }
  return amount.toFixed(2);
}

/** CRC16-CCITT-FALSE usado no campo 63 do payload Pix. */
export function crc16Ccitt(payload: string): string {
  let crc = 0xffff;
  for (let i = 0; i < payload.length; i++) {
    crc ^= payload.charCodeAt(i) << 8;
    for (let j = 0; j < 8; j++) {
      if ((crc & 0x8000) !== 0) {
        crc = ((crc << 1) ^ 0x1021) & 0xffff;
      } else {
        crc = (crc << 1) & 0xffff;
      }
    }
  }
  return crc.toString(16).toUpperCase().padStart(4, "0");
}

/** Monta copia e cola Pix estático (EMV) a partir da chave e metadados. */
export function buildPixCopiaECola(args: BuildPixCopiaEColaArgs): string {
  const key = args.key.trim();
  if (!key) {
    throw new Error("Chave Pix obrigatória.");
  }

  const merchantName = normalizeEmvText(args.merchantName || "RECEBEDOR", 25);
  const merchantCity = normalizeEmvText(args.merchantCity || DEFAULT_CITY, 15);

  const merchantAccount = tlv("26", `${tlv("00", "br.gov.bcb.pix")}${tlv("01", key)}`);

  let payload = tlv("00", "01");
  payload += tlv("01", "11");
  payload += merchantAccount;
  payload += tlv("52", "0000");
  payload += tlv("53", "986");

  if (args.amount !== undefined && args.amount > 0) {
    payload += tlv("54", formatEmvAmount(args.amount));
  }

  payload += tlv("58", "BR");
  payload += tlv("59", merchantName);
  payload += tlv("60", merchantCity);

  const txid = args.txid
    ?.trim()
    .replace(/[^a-zA-Z0-9]/g, "")
    .slice(0, 25);
  if (txid) {
    payload += tlv("62", tlv("05", txid));
  }

  payload += "6304";
  payload += crc16Ccitt(payload);

  return payload;
}

/** Extrai o valor em reais do campo 54 do payload EMV Pix (copia e cola). */
export function parsePixEmvAmount(copiaECola: string): number | null {
  const trimmed = copiaECola.trim();
  if (!trimmed) return null;

  const match = trimmed.match(/54(\d{2})(\d+\.\d{2})/);
  if (!match) return null;

  const length = parseInt(match[1]!, 10);
  const valueStr = match[2]!;
  if (valueStr.length !== length) return null;

  const amount = parseFloat(valueStr);
  return Number.isFinite(amount) ? amount : null;
}

export function pixEmvAmountMatchesPlan(emvAmount: number | null, planAmount: number): boolean {
  if (emvAmount === null) return true;
  return Math.abs(emvAmount - planAmount) < 0.01;
}
