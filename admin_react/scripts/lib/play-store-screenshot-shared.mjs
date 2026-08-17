import { existsSync, readFileSync } from "node:fs";
import { mkdir } from "node:fs/promises";
import path from "node:path";
import { fileURLToPath } from "node:url";
import sharp from "sharp";
import { devices } from "playwright";

const __dirname = path.dirname(fileURLToPath(import.meta.url));
export const root = path.resolve(__dirname, "..", "..");

export const BASE_URL =
  process.env.PLAYSTORE_SCREENSHOT_BASE_URL ?? "https://www.fightflowtm.com.br";
export const CT_SUBDOMAIN = process.env.PLAYSTORE_SCREENSHOT_CT_SUBDOMAIN ?? "ctgabriel";
export const CT_ORIGIN = `https://${CT_SUBDOMAIN}.fightflowtm.com.br`;

export const AUTH_CAPTURES = [
  {
    slug: "02-resumo",
    path: "/",
    title: "Resumo (Início)",
    ready: /Caixa de ação|Radar do dia|Atalhos do tatame|Bom dia|Boa tarde|Boa noite/,
  },
  {
    slug: "03-membros",
    path: "/membros",
    title: "Membros",
    readyFn: async (page) => {
      await page
        .getByRole("tablist", { name: /Filtrar membros por papel/i })
        .waitFor({ state: "visible", timeout: 90_000 });
      await page
        .getByRole("tab", { name: /Alunos/ })
        .first()
        .waitFor({ state: "visible", timeout: 30_000 });
      await page.getByPlaceholder(/Buscar por nome/).waitFor({ state: "visible", timeout: 30_000 });
      await Promise.race([
        page.locator("ul.divide-y li").first().waitFor({ state: "visible", timeout: 60_000 }),
        page.getByText("Nenhum membro encontrado").waitFor({ state: "visible", timeout: 60_000 }),
      ]);
    },
  },
  {
    slug: "04-academia",
    path: "/academia/turmas",
    title: "Academia",
    readyFn: async (page) => {
      await page.getByPlaceholder(/Buscar turma/).waitFor({ state: "visible", timeout: 90_000 });
      await Promise.race([
        page.locator("ul.divide-y li").first().waitFor({ state: "visible", timeout: 60_000 }),
        page.getByText(/Nenhuma turma/).waitFor({ state: "visible", timeout: 60_000 }),
      ]);
    },
  },
  {
    slug: "05-financeiro-relatorio",
    path: "/financeiro/relatorio",
    title: "Financeiro (Relatório)",
    readyFn: async (page) => {
      await page.getByText("Previsto").first().waitFor({ state: "visible", timeout: 90_000 });
      await page
        .getByRole("button", { name: /Exportar CSV/ })
        .waitFor({ state: "visible", timeout: 60_000 });
      await page.getByText("Visão geral").waitFor({ state: "visible", timeout: 90_000 });
    },
  },
  {
    slug: "06-loja-produtos",
    path: "/loja/produtos",
    title: "Loja (Produtos)",
    readyFn: async (page) => {
      await page
        .getByRole("heading", { name: "Produtos", level: 2 })
        .waitFor({ state: "visible", timeout: 90_000 });
      await page.evaluate(() => {
        const heading = [...document.querySelectorAll("h2")].find((el) =>
          el.textContent?.includes("Produtos"),
        );
        heading?.scrollIntoView({ block: "start", behavior: "instant" });
      });
      await page.waitForTimeout(800);
      await Promise.race([
        page.getByText("Preço").first().waitFor({ state: "visible", timeout: 60_000 }),
        page.getByText("Nenhum produto cadastrado").waitFor({ state: "visible", timeout: 60_000 }),
      ]);
    },
  },
  {
    slug: "07-marketing",
    path: "/marketing",
    title: "Marketing",
    readyFn: async (page) => {
      await Promise.race([
        page
          .locator(".card-accent-top")
          .filter({ hasText: "Editor visual" })
          .first()
          .waitFor({ state: "visible", timeout: 90_000 }),
        page
          .locator(".card-accent-top")
          .filter({ hasText: /no site ·|no telão/ })
          .first()
          .waitFor({ state: "visible", timeout: 90_000 }),
        page
          .locator(".card-accent-top")
          .filter({ hasText: "Planos de apoio" })
          .first()
          .waitFor({ state: "visible", timeout: 90_000 }),
      ]);
    },
  },
];

export const FORM_FACTORS = {
  phone: {
    label: "telefone",
    outDir: path.join(root, "resources", "generated", "play-store-screenshots"),
    captureViewport: { width: 390, height: 844 },
    outputSize: { width: 1080, height: 1920 },
    outputSuffix: "1080x1920",
    playConsoleHint: "Imagens do telemóvel (9:16, mín. 1080 px)",
    createContextOptions: (browser) =>
      browser.newContext({
        ...devices["iPhone 14"],
        viewport: { width: 390, height: 844 },
        deviceScaleFactor: 3,
        locale: "pt-BR",
        colorScheme: "dark",
        isMobile: true,
        hasTouch: true,
      }),
  },
  "tablet-7": {
    label: 'tablet 7"',
    outDir: path.join(root, "resources", "generated", "play-store-screenshots-tablet-7"),
    /** 9:16; largura < 768 px mantém layout mobile do app */
    captureViewport: { width: 720, height: 1280 },
    outputSize: { width: 1080, height: 1920 },
    outputSuffix: "1080x1920",
    playConsoleHint: "Capturas de ecrã do tablet de 7 polegadas (9:16, 320–3840 px)",
    createContextOptions: (browser) =>
      browser.newContext({
        ...devices["Galaxy Tab S4"],
        viewport: { width: 720, height: 1280 },
        deviceScaleFactor: 2,
        locale: "pt-BR",
        colorScheme: "dark",
        isMobile: true,
        hasTouch: true,
      }),
  },
  "tablet-10": {
    label: 'tablet 10"',
    outDir: path.join(root, "resources", "generated", "play-store-screenshots-tablet-10"),
    /** 9:16; ≥1080 px no export (requisito Play Console 10") */
    captureViewport: { width: 900, height: 1600 },
    outputSize: { width: 1440, height: 2560 },
    outputSuffix: "1440x2560",
    playConsoleHint: "Imagem em tablet de 10 polegadas (9:16, 1080–7680 px)",
    createContextOptions: (browser) =>
      browser.newContext({
        ...devices["iPad (gen 7)"],
        viewport: { width: 900, height: 1600 },
        deviceScaleFactor: 2,
        locale: "pt-BR",
        colorScheme: "dark",
        isMobile: false,
        hasTouch: true,
      }),
  },
};

export function loadLocalEnv() {
  for (const name of ["play-store-review.local.env", ".env.local"]) {
    const envFile = path.join(root, name);
    if (!existsSync(envFile)) continue;
    for (const line of readFileSync(envFile, "utf8").split("\n")) {
      const trimmed = line.trim();
      if (!trimmed || trimmed.startsWith("#")) continue;
      const eq = trimmed.indexOf("=");
      if (eq === -1) continue;
      const key = trimmed.slice(0, eq).trim();
      let value = trimmed.slice(eq + 1).trim();
      if (
        (value.startsWith('"') && value.endsWith('"')) ||
        (value.startsWith("'") && value.endsWith("'"))
      ) {
        value = value.slice(1, -1);
      }
      if (!process.env[key] && value) process.env[key] = value;
    }
  }
}

export function parseArgs(formFactorKey) {
  const args = process.argv.slice(2).filter((a) => a !== "--");
  const withAuth = args.includes("--auth");
  const onlyArg = args.find((a) => a.startsWith("--only="));
  const onlySlug = onlyArg?.slice("--only=".length);

  const urlFlag = args.indexOf("--url");
  if (urlFlag !== -1 && args[urlFlag + 1]) {
    return {
      withAuth: false,
      captures: [{ slug: "01-login", path: new URL(args[urlFlag + 1]).pathname, title: "Login" }],
    };
  }

  let captures = withAuth ? AUTH_CAPTURES : [];
  if (onlySlug && withAuth) {
    captures = AUTH_CAPTURES.filter((c) => c.slug === onlySlug);
    if (captures.length === 0) {
      throw new Error(`Slug desconhecido: ${onlySlug}. Use ex.: 07-marketing`);
    }
  }

  const formFactor = FORM_FACTORS[formFactorKey];
  if (!formFactor) {
    throw new Error(`Form factor desconhecido: ${formFactorKey}`);
  }

  return { withAuth, captures, formFactor };
}

export function createScreenshotSaver(formFactor) {
  return async function saveScreenshot(page, slug) {
    await mkdir(formFactor.outDir, { recursive: true });
    const target = path.join(formFactor.outDir, `${slug}-${formFactor.outputSuffix}.png`);
    const raw = await page.screenshot({ type: "png", fullPage: false });
    await sharp(raw)
      .resize(formFactor.outputSize.width, formFactor.outputSize.height, {
        fit: "cover",
        position: "top",
      })
      .png()
      .toFile(target);
    console.log(`  ✓ ${target} (${formFactor.outputSize.width}×${formFactor.outputSize.height})`);
    return target;
  };
}

export async function loginOnCtSubdomain(page, email, password, subdomain = CT_SUBDOMAIN) {
  const loginUrl = `https://${subdomain}.fightflowtm.com.br/login`;
  console.log(`Login no CT → ${loginUrl}`);
  await page.goto(loginUrl, { waitUntil: "load", timeout: 60_000 });
  await page.waitForTimeout(1000);

  await page.getByPlaceholder("seu@email.com").fill(email);
  await page.getByRole("button", { name: /Continuar/i }).click();
  await page.locator('input[type="password"]').fill(password);
  await page.getByRole("button", { name: /Entrar no Painel/i }).click();

  await page.waitForFunction(() => Boolean(localStorage.getItem("fightflow_token")), undefined, {
    timeout: 90_000,
  });
  await page.waitForTimeout(2500);
}

export async function waitForLoginReady(page) {
  await page
    .getByRole("heading", { name: /acesse sua conta/i })
    .waitFor({ state: "visible", timeout: 60_000 });
  await page.getByPlaceholder("seu@email.com").waitFor({ state: "visible", timeout: 15_000 });
}

export async function captureAuthenticatedPage(page, capture, saveScreenshot) {
  const { slug, path: pagePath, title, ready, readyFn } = capture;
  const url = `${CT_ORIGIN}${pagePath}`;
  console.log(`Capturando: ${title} → ${url}`);
  await page.goto(url, { waitUntil: "load", timeout: 60_000 });
  if (readyFn) {
    await readyFn(page);
  } else {
    await page.getByText(ready).first().waitFor({ state: "visible", timeout: 90_000 });
  }
  await page.waitForTimeout(2000);
  await saveScreenshot(page, slug);
}

export async function runPlayStoreCapture({ formFactorKey, chromium }) {
  loadLocalEnv();
  const { withAuth, captures, formFactor } = parseArgs(formFactorKey);
  const saveScreenshot = createScreenshotSaver(formFactor);

  const email = process.env.PLAYSTORE_SCREENSHOT_EMAIL;
  const password = process.env.PLAYSTORE_SCREENSHOT_PASSWORD;

  const browser = await chromium.launch({ headless: true });

  try {
    if (withAuth) {
      if (!email || !password) {
        throw new Error(
          "Defina PLAYSTORE_SCREENSHOT_EMAIL e PLAYSTORE_SCREENSHOT_PASSWORD para --auth",
        );
      }

      const loginContext = await formFactor.createContextOptions(browser);
      const loginPage = await loginContext.newPage();
      const loginUrl = `${BASE_URL}/login`;
      console.log(`Capturando: Login → ${loginUrl}`);
      await loginPage.goto(loginUrl, { waitUntil: "load", timeout: 60_000 });
      await waitForLoginReady(loginPage);
      await loginPage.waitForTimeout(500);
      await saveScreenshot(loginPage, "01-login");
      await loginContext.close();

      const context = await formFactor.createContextOptions(browser);
      const page = await context.newPage();
      await loginOnCtSubdomain(page, email, password, CT_SUBDOMAIN);

      for (const capture of captures) {
        await captureAuthenticatedPage(page, capture, saveScreenshot);
      }

      await context.close();
    } else {
      const context = await formFactor.createContextOptions(browser);
      const page = await context.newPage();
      const loginUrl = `${BASE_URL}/login`;
      console.log(`Capturando: Login → ${loginUrl}`);
      await page.goto(loginUrl, { waitUntil: "load", timeout: 60_000 });
      await waitForLoginReady(page);
      await page.waitForTimeout(500);
      await saveScreenshot(page, "01-login");
      await context.close();
    }
  } finally {
    await browser.close();
  }

  console.log(
    `\nPronto (${formFactor.label}). Envie os PNGs na Play Console → ${formFactor.playConsoleHint}.`,
  );
}
