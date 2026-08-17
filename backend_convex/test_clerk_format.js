import fs from 'fs';

async function testFormat(digest) {
  const secretKey = process.env.CLERK_SECRET_KEY;
  const clerkUser = {
    email_address: [`test_${Math.random()}@gmail.com`],
    password_hasher: 'pbkdf2_sha256',
    password_digest: digest,
  };

  const response = await fetch('https://api.clerk.com/v1/users', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json', 'Authorization': `Bearer ${secretKey}` },
    body: JSON.stringify(clerkUser)
  });
  const data = await response.json();
  if (response.ok) {
    console.log(`Accepted: ${digest}`);
  } else {
    console.log(`Rejected: ${digest} - ${data.errors[0].code}`);
  }
}

async function run() {
  const hashHex = "059fd3a818529ca8ebcf86e9658ba46953270ffa618274609f725684e187e23d";
  const hashB64 = Buffer.from(hashHex, 'hex').toString('base64');
  const saltHex = "ab00eaf058571d84504023f280522a1d";
  const saltB64 = Buffer.from(saltHex, 'hex').toString('base64');
  
  await testFormat(`pbkdf2_sha256$100000$${saltHex}$${hashB64}`);
  await testFormat(`pbkdf2_sha256$100000$${saltB64}$${hashB64}`);
}
run();
