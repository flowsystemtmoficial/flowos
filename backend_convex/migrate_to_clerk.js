import fs from 'fs';
import readline from 'readline';

async function migrateUsers() {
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

  for await (const line of rl) {
    if (!line.trim()) continue;
    const user = JSON.parse(line);
    
    if (!user.email) continue;
    
    const clerkUser = {
      email_address: [user.email],
      first_name: user.name ? user.name.split(' ')[0] : '',
      last_name: user.name && user.name.includes(' ') ? user.name.split(' ').slice(1).join(' ') : '',
      external_id: user._id,
      skip_password_checks: true,
      skip_password_requirement: false,
    };

    // Visto que o formato do salt do Convex (binário puro) não é compatível diretamente com o formato de string
    // exigido pelo Clerk para o pbkdf2_sha256, precisamos definir senhas aleatórias.
    // Os usuários farão o fluxo de "Esqueci a senha".
    clerkUser.password = Math.random().toString(36).slice(-10) + 'A1!';

    try {
      const response = await fetch('https://api.clerk.com/v1/users', {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          'Authorization': `Bearer ${secretKey}`
        },
        body: JSON.stringify(clerkUser)
      });

      if (!response.ok) {
        const errorData = await response.json();
        
        // Se já existe, tudo bem, conta como sucesso de certa forma.
        if (errorData.errors && errorData.errors.some(e => e.code === 'form_identifier_exists')) {
          console.log(`Usuário ${user.email} já existe no Clerk. Pulando...`);
          // successCount++; // Podemos não contar para mostrar apenas os novos
          continue;
        }

        console.error(`Falha ao criar usuário ${user.email}:`, errorData.errors || errorData);
        failCount++;
      } else {
        const data = await response.json();
        console.log(`Sucesso: Usuário ${user.email} migrado para o Clerk (ID: ${data.id})`);
        successCount++;
      }
    } catch (err) {
      console.error(`Erro de rede ao criar usuário ${user.email}:`, err.message);
      failCount++;
    }
  }

  console.log('-----------------------------------');
  console.log(`Migração concluída (parte 2)! Sucessos: ${successCount} | Falhas: ${failCount}`);
}

migrateUsers();
