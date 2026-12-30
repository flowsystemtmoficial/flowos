// Sinal de uso do painel do corretor (tela ImobGrowth Web). Espelha imob_app_heartbeat.dart do APK.
import { createHeartbeat } from "../heartbeat";
import { mutate } from "./api";

export const sendHeartbeat = createHeartbeat("imob_device_id", (args) => mutate("imob:appHeartbeat", args));
