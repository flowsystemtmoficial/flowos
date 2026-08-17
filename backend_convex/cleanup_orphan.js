// Remove o registro de usuário que aponta para um CT inexistente
const CONVEX_URL = "https://zany-cricket-430.convex.cloud";

async function cleanupOrphanUser() {
  // O userId do registro órfão (CT inexistente)
  const orphanUserId = "jx71x4kpkzvx12g77v15h4jaz5875w9n";
  
  const res = await fetch(`${CONVEX_URL}/api/mutation`, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({
      path: "auth:debugDeleteOrphanUser",
      args: { userId: orphanUserId },
      format: "json",
    }),
  });

  const data = await res.json();
  console.log("Resultado:", JSON.stringify(data, null, 2));
}

cleanupOrphanUser().catch(console.error);
