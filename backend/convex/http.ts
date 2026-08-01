import { httpRouter } from "convex/server";
import { httpAction } from "./_generated/server";
import { internal } from "./_generated/api";

const http = httpRouter();

// Escuta os eventos enviados pelo webhook do Clerk
http.route({
  path: "/clerk-webhook",
  method: "POST",
  handler: httpAction(async (ctx, request) => {
    // NOTA: Em produção é estritamente necessário validar a assinatura do Svix
    const payload = await request.json();
    
    // Tratamos tanto criação quanto atualização de perfil
    if (payload.type === "user.created" || payload.type === "user.updated") {
      const { id, email_addresses, first_name, last_name } = payload.data;
      
      const email = email_addresses?.[0]?.email_address || "";
      const name = `${first_name || ""} ${last_name || ""}`.trim() || "Usuário";

      // Dispara a mutação interna burlando as regras de autenticação normais
      await ctx.runMutation(internal.api.storeUser, {
        clerkId: id,
        email: email,
        name: name,
      });
    }

    return new Response(null, { status: 200 });
  }),
});

export default http;
