// Erro de autenticação com HTTP 401 (o convex_emu devolve 500 para Error sem statusCode).
// O app desktop só renova o token / volta ao login quando recebe 401.
export function unauthorizedError(message = 'Não autenticado') {
  return Object.assign(new Error(message), { statusCode: 401 });
}
