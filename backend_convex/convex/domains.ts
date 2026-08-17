import { v } from "convex/values";
import { action } from "./_generated/server";

export const checkAvailability = action({
  args: { domain: v.string() },
  handler: async (ctx, args) => {
    const domain = args.domain.toLowerCase().trim();

    // Validação básica de formato de domínio
    const domainRegex = /^[a-z0-9]+([\-\.]{1}[a-z0-9]+)*\.[a-z]{2,5}(:[0-9]{1,5})?(\/.*)?$/;
    if (!domainRegex.test(domain)) {
      return { available: false, error: "Formato de domínio inválido" };
    }

    try {
      /**
       * Usando a API do RDAP (Registration Data Access Protocol)
       * O RDAP é o sucessor do WHOIS e é suportado pelo Registro.br
       *
       * https://rdap.registro.br/domain/dominio.com.br
       * - Status 200: Domínio já registrado (indisponível)
       * - Status 404: Domínio não encontrado (disponível)
       */
      const response = await fetch(`https://rdap.registro.br/domain/${domain}`);

      if (response.status === 404) {
        return { available: true };
      } else if (response.status === 200) {
        return { available: false };
      } else {
        // Fallback ou erro na API do Registro.br
        return { available: false, error: "Não foi possível verificar no momento" };
      }
    } catch (error) {
      console.error("Erro ao verificar domínio:", error);
      return { available: false, error: "Erro na conexão com o serviço de verificação" };
    }
  },
});
