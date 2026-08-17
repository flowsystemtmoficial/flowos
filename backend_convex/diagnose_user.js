// Diagnóstico: lista TODOS os usuários com esse email no banco AO VIVO
const CONVEX_URL = "https://zany-cricket-430.convex.cloud";

async function diagnose() {
  // Chama checkLoginStatus para ver o retorno
  const res = await fetch(`${CONVEX_URL}/api/query`, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({
      path: "auth:checkLoginStatus",
      args: { email: "gabrielsantosoficial77@gmail.com" },
      format: "json",
    }),
  });
  const data = await res.json();
  console.log("checkLoginStatus:", JSON.stringify(data.value, null, 2));

  // Tenta listar CTs publicamente
  const ctsRes = await fetch(`${CONVEX_URL}/api/query`, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({
      path: "auth:debugUserRecords",
      args: { email: "gabrielsantosoficial77@gmail.com" },
      format: "json",
    }),
  });
  if (ctsRes.ok) {
    const ctsData = await ctsRes.json();
    console.log("debugUserRecords:", JSON.stringify(ctsData, null, 2));
  }
}

diagnose().catch(console.error);
