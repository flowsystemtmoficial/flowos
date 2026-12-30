// Sinal de uso do painel do dono (tela ChefGrowth Web).
import { createHeartbeat } from "../heartbeat";
import { mutate } from "./api";

export const sendHeartbeat = createHeartbeat("chefgrowth_device_id", (args) => mutate("grill:appHeartbeat", args));
