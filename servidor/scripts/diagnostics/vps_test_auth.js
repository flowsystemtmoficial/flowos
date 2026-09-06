import fetch from 'node-fetch';
import jwt from 'jsonwebtoken';

const JWT_SECRET = 'CHANGE_ME_IN_PRODUCTION';

function generateToken(userId, email, role) {
  return jwt.sign(
    {
      sub: userId,
      email: email,
      role: role,
      app: 'fitflow',
    },
    JWT_SECRET,
    { expiresIn: '24h' }
  );
}

async function testAuthMe(email, token) {
  try {
    const response = await fetch('https://api.fgaos.com.br/api/query', {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        'X-App-Flavor': 'fitflow',
        'Authorization': `Bearer ${token}`
      },
      body: JSON.stringify({
        path: 'auth:me',
        args: {}
      })
    });
    
    if (!response.ok) {
      const errText = await response.text();
      return `HTTP error! status: ${response.status}, body: ${errText}`;
    }
    
    const result = await response.json();
    return result;
  } catch (error) {
    return `Erro ao chamar auth:me: ${error.message}`;
  }
}

async function run() {
  console.log('--- TESTANDO AUTH:ME NA VPS DE PRODUÇÃO ---');

  // Testando Gabriel (user_id = 10, email = gabriel@gmail.com, role = tracker_user)
  console.log('\n--- 1. Gabriel (gabriel@gmail.com) ---');
  const gabrielToken = generateToken(10, 'gabriel@gmail.com', 'tracker_user');
  const gabrielProfile = await testAuthMe('gabriel@gmail.com', gabrielToken);
  console.log(JSON.stringify(gabrielProfile, null, 2));

  // Testando John (user_id = 21, email = john@gmail.com, role = fitflow_admin)
  console.log('\n--- 2. John (john@gmail.com) ---');
  const johnToken = generateToken(21, 'john@gmail.com', 'fitflow_admin');
  const johnProfile = await testAuthMe('john@gmail.com', johnToken);
  console.log(JSON.stringify(johnProfile, null, 2));
}

run();
