// Exécute un fichier SQL sur DATABASE_URL (fonctionne aussi sous Windows, sans psql)
require('dotenv').config();
const fs = require('fs');
const path = require('path');
const { Client } = require('pg');

(async () => {
  const file = process.argv[2] || 'schema.sql';
  const client = new Client({ connectionString: process.env.DATABASE_URL });
  await client.connect();
  await client.query(fs.readFileSync(path.resolve(__dirname, '..', file), 'utf8'));
  await client.end();
  console.log(`✔ ${file} appliqué`);
})().catch(e => { console.error(e.message); process.exit(1); });
