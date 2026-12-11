/// <reference types="vite/client" />

interface ImportMetaEnv {
  readonly VITE_FIGHTFLOW_WHATSAPP?: string;
}

interface ImportMeta {
  readonly env: ImportMetaEnv;
}
/// <reference types="vite-plugin-pwa/client" />
/// <reference types="vite-plugin-pwa/react" />
