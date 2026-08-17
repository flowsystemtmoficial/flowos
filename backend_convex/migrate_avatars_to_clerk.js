import fs from 'fs';
import readline from 'readline';

async function migrateAvatars() {
  const secretKey = process.env.CLERK_SECRET_KEY;
  if (!secretKey) {
    console.error("ERRO: A variável de ambiente CLERK_SECRET_KEY não está definida.");
    process.exit(1);
  }

  const fileStream = fs.createReadStream('convex_export/users/documents.jsonl');
  const rl = readline.createInterface({
    input: fileStream,
    crlfDelay: Infinity
  });

  let successCount = 0;
  let failCount = 0;
  let skipCount = 0;

  for await (const line of rl) {
    if (!line.trim()) continue;
    const user = JSON.parse(line);
    
    if (!user.email || !user.avatarUrl) {
      skipCount++;
      continue;
    }

    try {
      // 1. Fetch user by email to get Clerk user ID
      const userRes = await fetch(`https://api.clerk.com/v1/users?email_address=${encodeURIComponent(user.email)}`, {
        headers: {
          'Authorization': `Bearer ${secretKey}`
        }
      });
      const userData = await userRes.json();
      
      if (!userRes.ok || !userData || userData.length === 0) {
        console.error(`Usuário não encontrado no Clerk para o email ${user.email}`);
        failCount++;
        continue;
      }
      
      const clerkUserId = userData[0].id;

      // 2. Download avatar from Convex
      const convexSiteUrl = "https://zany-cricket-430.convex.site"; // Hardcoded to match your project
      const imgRes = await fetch(`${convexSiteUrl}/api/file?storageId=${user.avatarUrl}`);
      
      if (!imgRes.ok) {
        console.error(`Falha ao baixar avatar do Convex para ${user.email}`);
        failCount++;
        continue;
      }
      
      const blob = await imgRes.blob();
      
      // 3. Upload avatar to Clerk
      const form = new FormData();
      form.append('file', blob, 'avatar.jpg');

      const uploadRes = await fetch(`https://api.clerk.com/v1/users/${clerkUserId}/profile_image`, {
        method: 'POST',
        headers: {
          'Authorization': `Bearer ${secretKey}`
        },
        body: form
      });

      if (!uploadRes.ok) {
        const err = await uploadRes.json();
        console.error(`Falha ao atualizar avatar no Clerk para ${user.email}:`, err);
        failCount++;
      } else {
        console.log(`Sucesso: Avatar atualizado para ${user.email}`);
        successCount++;
      }
      
      // Delay to avoid hitting rate limits
      await new Promise(resolve => setTimeout(resolve, 500));

    } catch (err) {
      console.error(`Erro ao processar avatar para ${user.email}:`, err.message);
      failCount++;
    }
  }

  console.log('-----------------------------------');
  console.log(`Migração de avatares concluída! Sucessos: ${successCount} | Falhas: ${failCount} | Pulados: ${skipCount}`);
}

migrateAvatars();
