/** Validação de formato de e-mail (não 2FA / OTP). */
const EMAIL_PATTERN = /^[\w\-.+]+@([\w-]+\.)+[\w-]{2,}$/;

export function isValidEmail(value) {
  if (value == null) return false;
  const email = String(value).trim();
  if (!email || email.length > 254) return false;
  return EMAIL_PATTERN.test(email);
}

export function assertValidEmail(value, message = 'Informe um e-mail válido.') {
  if (!isValidEmail(value)) {
    const err = new Error(message);
    err.status = 400;
    throw err;
  }
  return String(value).trim().toLowerCase();
}
