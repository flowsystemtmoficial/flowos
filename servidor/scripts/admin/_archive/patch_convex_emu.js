const fs = require('fs');
const file = '/home/dass/Desktop/flowOS/servidor/src/convex_emu.js';
let content = fs.readFileSync(file, 'utf8');

const queryMatch = "else if (path === 'grill:getEmployees') {";
const replacement = `else if (path === 'grill:listOrganizations') {
      const { rows } = await grillPool.query('SELECT * FROM organizations ORDER BY created_at DESC');
      res.json({
        status: 'success',
        value: rows.map(r => ({
          _id: r.id,
          name: r.name,
          slug: r.slug,
          created_at: r.created_at
        }))
      });
    }
    else if (path === 'grill:getEmployees') {`;

if (!content.includes("path === 'grill:listOrganizations'")) {
  content = content.replace(queryMatch, replacement);
  fs.writeFileSync(file, content);
  console.log("Added grill:listOrganizations");
} else {
  console.log("Already exists");
}
