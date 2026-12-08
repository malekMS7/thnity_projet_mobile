// Donne le rôle administrateur à un compte existant : npm run make-admin -- prenom.nom@supcom.tn
require('dotenv').config();
const { Client } = require('pg');

(async () => {
  const email = (process.argv[2] || '').toLowerCase();
  if (!email) throw new Error('Usage : npm run make-admin -- email@supcom.tn');
  const client = new Client({ connectionString: process.env.DATABASE_URL });
  await client.connect();
  const { rowCount } = await client.query(`UPDATE users SET role='admin', verified=TRUE WHERE email=$1`, [email]);
  await client.end();
  if (!rowCount) throw new Error(`Aucun compte ${email}`);
  console.log(`✔ ${email} est maintenant administrateur`);
})().catch(e => { console.error(e.message); process.exit(1); });
