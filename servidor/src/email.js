import dotenv from 'dotenv';
dotenv.config();

const RESEND_API_URL = 'https://api.resend.com/emails';

/**
 * Envia um e-mail utilizando a API do Resend.
 * 
 * @param {Object} options - Opções de envio do e-mail
 * @param {String|String[]} options.to - Destinatário(s) do e-mail
 * @param {String} options.subject - Assunto do e-mail
 * @param {String} [options.html] - Conteúdo em formato HTML
 * @param {String} [options.text] - Conteúdo em formato de texto puro
 * @param {String} [options.from] - Opcional: Remetente do e-mail (se omitido, usa a variável de ambiente)
 * @returns {Promise<Object>} Resposta da API do Resend
 */
export async function sendEmail({ to, subject, html, text, from }) {
  const apiKey = process.env.RESEND_API_KEY;
  const defaultFrom = process.env.RESEND_FROM_EMAIL || 'onboarding@resend.dev';

  if (!apiKey) {
    throw new Error('[Email] Erro: RESEND_API_KEY não está configurada no ambiente.');
  }

  const recipients = Array.isArray(to) ? to : [to];

  const payload = {
    from: from || defaultFrom,
    to: recipients,
    subject: subject,
  };

  if (html) payload.html = html;
  if (text) payload.text = text;

  try {
    const response = await fetch(RESEND_API_URL, {
      method: 'POST',
      headers: {
        'Authorization': `Bearer ${apiKey}`,
        'Content-Type': 'application/json',
      },
      body: JSON.stringify(payload),
    });

    const data = await response.json();

    if (!response.ok) {
      console.error('[Email] ❌ Erro ao enviar e-mail via Resend:', data);
      throw new Error(data.message || `Erro HTTP ${response.status}`);
    }

    console.log(`[Email] ✅ E-mail enviado com sucesso! ID: ${data.id}`);
    return data;
  } catch (error) {
    console.error('[Email] ❌ Falha na requisição de e-mail:', error.message);
    throw error;
  }
}
