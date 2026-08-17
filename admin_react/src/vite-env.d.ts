/// <reference types="vite/client" />

interface ImportMetaEnv {
  readonly VITE_FIGHTFLOW_WHATSAPP?: string;
  readonly VITE_NATIVE_BUILD?: string;
}

interface ImportMeta {
  readonly env: ImportMetaEnv;
}
/// <reference types="vite-plugin-pwa/client" />
/// <reference types="vite-plugin-pwa/react" />
