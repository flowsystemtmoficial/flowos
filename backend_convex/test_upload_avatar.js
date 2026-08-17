import fs from 'fs';

async function test() {
  const secret = process.env.CLERK_SECRET_KEY;
  if (!secret) throw new Error("No secret");

  // get user by email
  const res = await fetch("https://api.clerk.com/v1/users?email_address=michaelgplaysgmail@gmail.com", {
    headers: { Authorization: "Bearer " + secret }
  });
  const data = await res.json();
  const userId = data[0].id;
  console.log("User ID:", userId);

  // fetch image
  const imgRes = await fetch("https://zany-cricket-430.convex.site/api/file?storageId=kg26d7s9qrrkxq41nczepewfqs8871sm");
  const blob = await imgRes.blob();
  
  const form = new FormData();
  form.append("file", blob, "avatar.jpg");

  // upload
  const upRes = await fetch(`https://api.clerk.com/v1/users/${userId}/profile_image`, {
    method: "POST",
    headers: { Authorization: "Bearer " + secret },
    body: form
  });

  console.log("Upload status:", upRes.status);
  const upData = await upRes.json();
  console.log("Upload result:", upData.id || upData);
}
test().catch(console.error);
