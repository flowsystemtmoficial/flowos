import { sendEmail } from '../../src/email.js';

async function main() {
  // Lê o e-mail de destino como argumento da linha de comando, ou usa um padrão
  const emailDestino = process.argv[2] || 'contato@flowos.com';

  console.log(`[Teste Email] Iniciando teste de envio para: ${emailDestino}`);
  console.log(`[Teste Email] Remetente padrão: ${process.env.RESEND_FROM_EMAIL || 'onboarding@resend.dev'}`);

  try {
    const result = await sendEmail({
      to: emailDestino,
      subject: 'FlowOS — Teste de Envio do Resend',
      html: `
        <div style="font-family: sans-serif; max-width: 600px; margin: 0 auto; padding: 20px; border: 1px solid #eee; border-radius: 8px;">
          <h2 style="color: #00E5FF; text-align: center;">FlowOS Email Test</h2>
          <p>Olá,</p>
          <p>Este é um e-mail de teste disparado pelo servidor do <strong>FlowOS</strong> para validar a configuração da API Key do <strong>Resend</strong>.</p>
          <p>Se você recebeu esta mensagem, significa que o provedor foi configurado e está operacional no sistema!</p>
          <br />
          <hr style="border: none; border-top: 1px solid #eee;" />
          <p style="font-size: 12px; color: #888; text-align: center;">FlowOS - Sentinela GPS & Ecossistemas</p>
        </div>
      `,
    });
    console.log('[Teste Email] 🎉 Sucesso!', result);
  } catch (err) {
    console.error('[Teste Email] ❌ Falha no teste de envio:', err.message);
    process.exit(1);
  }
}

main();
