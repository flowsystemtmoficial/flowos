// ============================================================
// sms_helpers.js — Serviços e Helpers de SMS / Fallback
// FlowOS / SentinelaGPS
// ============================================================

import { pool } from './db.js';

/**
 * Mapeia o modelo de rastreador e o tipo de comando para o payload de texto SMS correspondente.
 * 
 * @param {string} model - O modelo do rastreador (ex: Coban, TK103, J16)
 * @param {string} commandType - Tipo do comando (block_engine, unblock_engine)
 * @returns {string|null} Payload do SMS ou null se não aplicável
 */
export function getSmsPayloadForTracker(model, commandType) {
  const normalizedModel = (model || '').toLowerCase();
  let blockCommand = 'RELAY,1#';
  let unblockCommand = 'RELAY,0#';

  if (normalizedModel.includes('coban') || normalizedModel.includes('tk303') || normalizedModel.includes('gps103')) {
    // Coban Modern
    blockCommand = 'quickstop123456';
    unblockCommand = 'resume123456';
  } else if (normalizedModel.includes('tk103')) {
    // Coban Old
    blockCommand = 'stop123456';
    unblockCommand = 'resume123456';
  } else {
    // J16 / GT06 (Padrão)
    blockCommand = 'RELAY,1#';
    unblockCommand = 'RELAY,0#';
  }

  if (commandType === 'block_engine' || commandType === 'block_engine_force') {
    return blockCommand;
  }
  if (commandType === 'unblock_engine') {
    return unblockCommand;
  }
  return null;
}

/**
 * Envia uma mensagem SMS através do Gateway configurado no ambiente (.env).
 * 
 * @param {string} phone - O número do destinatário
 * @param {string} text - O conteúdo da mensagem SMS
 * @returns {Promise<any>} Resposta da API do Gateway
 */
export async function sendSmsGateway(phone, text) {
  const gatewayUrl = process.env.SMS_GATEWAY_URL; 
  const gatewayApiKey = process.env.SMS_GATEWAY_KEY;

  if (!gatewayUrl) {
    throw new Error('Nenhum gateway de SMS configurado no servidor. Configure a variável SMS_GATEWAY_URL no arquivo .env.');
  }

  console.log(`[SMS Service] Disparando SMS para ${phone}. Texto: "${text}" via ${gatewayUrl}`);

  const response = await fetch(gatewayUrl, {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
      ...(gatewayApiKey ? { 'Authorization': `Bearer ${gatewayApiKey}`, 'x-api-key': gatewayApiKey } : {})
    },
    body: JSON.stringify({
      to: phone,
      message: text,
      number: phone, 
      text: text
    })
  });

  if (!response.ok) {
    const errText = await response.text();
    throw new Error(`Resposta do gateway: ${response.status} - ${errText}`);
  }

  return await response.json().catch(() => ({}));
}

/**
 * Watchdog de Fallback Automático: Encontra comandos de bloqueio/desbloqueio enviados
 * via GPRS que não receberam confirmação dentro de 30 segundos e envia via SMS.
 */
export async function processSmsFallbacks() {
  try {
    // Busca comandos de bloqueio/desbloqueio em aberto ('pending') que foram disparados
    // (sent_at não nulo) há mais de 30 segundos e que precisam de fallback automático.
    const result = await pool.query(
      `SELECT c.id, c.command_type, c.tracker_id, t.model, t.sim_card, t.imei
       FROM gt_commands c
       JOIN gt_trackers t ON t.id = c.tracker_id
       WHERE c.status = 'pending'
         AND c.sent_at IS NOT NULL
         AND c.sent_at < NOW() - INTERVAL '30 seconds'
         AND (c.command_type = 'block_engine' OR c.command_type = 'unblock_engine')`
    );

    for (const row of result.rows) {
      const { id, command_type, tracker_id, model, sim_card, imei } = row;
      console.log(`[Watchdog SMS] ⏰ Comando ${command_type} (ID: ${id}) do IMEI ${imei} expirou no GPRS. Iniciando fallback automático via SMS...`);

      // 1. Marca o comando de GPRS como falhado por timeout, registrando que houve o fallback
      await pool.query(
        `UPDATE gt_commands 
         SET status = 'failed', 
             error_message = 'Timeout de GPRS (30s) - Fallback para SMS acionado automaticamente' 
         WHERE id = $1`,
        [id]
      );

      // 2. Verifica se o rastreador possui sim_card cadastrado
      if (!sim_card) {
        console.warn(`[Watchdog SMS] ⚠️ Rastreador IMEI ${imei} não possui Chip SIM. Fallback cancelado.`);
        continue;
      }

      // 3. Resolve o payload de SMS apropriado para o modelo
      const smsText = getSmsPayloadForTracker(model, command_type);
      if (!smsText) {
        console.warn(`[Watchdog SMS] ⚠️ Não foi possível determinar comando SMS para o modelo ${model}.`);
        continue;
      }

      // 4. Envia o comando via Gateway de SMS
      try {
        await sendSmsGateway(sim_card, smsText);
        console.log(`[Watchdog SMS] ✅ SMS fallback enviado com sucesso para ${sim_card}: "${smsText}"`);

        // Atualiza o estado de bloqueio no banco local do tracker (já que SMS não gera webhook de volta)
        const isBlocked = (command_type === 'block_engine' || command_type === 'block_engine_force');
        await pool.query(
          `UPDATE gt_trackers SET is_blocked = $1, updated_at = NOW() WHERE id = $2`,
          [isBlocked, tracker_id]
        );
        
        // Registra o comando SMS como confirmado no histórico
        await pool.query(
          `INSERT INTO gt_commands (id, tracker_id, command_type, payload, notes, status, sent_at, confirmed_at, created_at)
           VALUES (uuid_generate_v4(), $1, $2, $3, 'Fallback automático via SMS', 'confirmed', NOW(), NOW(), NOW())`,
          [tracker_id, command_type, smsText]
        );
        console.log(`[Watchdog SMS] Estado do motor atualizado para ${isBlocked ? 'BLOQUEADO' : 'DESBLOQUEADO'} via SMS.`);
      } catch (err) {
        console.error(`[Watchdog SMS] ❌ Falha no envio do SMS fallback para ${sim_card}:`, err.message);
        
        // Registra o comando SMS falhado no histórico
        await pool.query(
          `INSERT INTO gt_commands (id, tracker_id, command_type, payload, notes, status, sent_at, error_message, created_at)
           VALUES (uuid_generate_v4(), $1, $2, $3, 'Fallback automático via SMS', 'failed', NOW(), $4, NOW())`,
          [tracker_id, command_type, smsText, `Falha no SMS fallback: ${err.message}`]
        );
      }
    }
  } catch (err) {
    console.error('[Watchdog SMS] Erro no loop de fallback de SMS:', err.message);
  }
}
