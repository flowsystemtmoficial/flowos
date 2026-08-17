import { createClerkClient } from '@clerk/clerk-sdk-node';

const clerk = createClerkClient({ secretKey: process.env.CLERK_SECRET_KEY });

async function main() {
  const hashHex = "059fd3a818529ca8ebcf86e9658ba46953270ffa618274609f725684e187e23d";
  const hashB64 = Buffer.from(hashHex, 'hex').toString('base64');
  const saltHex = "ab00eaf058571d84504023f280522a1d";
  
  // Actually clerk pbkdf2_sha256 format usually expects salt as string, but maybe it expects the salt to be base64 if it's binary?
  // Let's try raw string first.
  const saltRaw = Buffer.from(saltHex, 'hex').toString('utf8');
  const iterations = "100000";

  const password_digest = `pbkdf2_sha256$${iterations}$${saltRaw}$${hashB64}`;

  try {
    const user = await clerk.users.createUser({
      emailAddress: ["test_migration2@gmail.com"],
      firstName: "Test",
      lastName: "Migration",
      passwordDigest: password_digest,
      passwordHasher: "pbkdf2_sha256"
    });
    console.log("Success:", user.id);
  } catch (err) {
    console.error("Error:", JSON.stringify(err, null, 2));
  }
}
main();
