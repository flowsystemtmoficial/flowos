const fs = require("fs");
const path = require("path");

const replacements = {
  "unidade-routing": "ct-routing",
  "use-my-unidade-landing": "use-my-ct-landing",
  "use-unidade-context": "use-ct-context",
  "unidade-domain": "ct-domain",
  "unidade-page-meta": "ct-page-meta",
  "use-public-unidade-by-domain": "use-public-ct-by-domain",
  "mobile-unidade-storage": "mobile-ct-storage",
  "post-login-unidade": "post-login-ct",
  "use-unidade-domain": "use-ct-domain",
};

function walk(dir) {
  let results = [];
  const list = fs.readdirSync(dir);
  list.forEach((file) => {
    file = path.join(dir, file);
    const stat = fs.statSync(file);
    if (stat && stat.isDirectory()) {
      results = results.concat(walk(file));
    } else {
      if (file.endsWith(".ts") || file.endsWith(".tsx")) {
        results.push(file);
      }
    }
  });
  return results;
}

const files = walk(path.join(__dirname, "../src"));
let changedCount = 0;

for (const file of files) {
  let content = fs.readFileSync(file, "utf8");
  let original = content;

  for (const [oldVal, newVal] of Object.entries(replacements)) {
    content = content.replace(new RegExp(oldVal, "g"), newVal);
  }

  if (content !== original) {
    fs.writeFileSync(file, content, "utf8");
    changedCount++;
    console.log(`Updated ${file}`);
  }
}

console.log(`Changed ${changedCount} files.`);
