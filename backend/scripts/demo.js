// Lance Thniyti API en une seule commande avec PostgreSQL embarqué + données SUP'COM pré-remplies !
// Aucun serveur PostgreSQL externe requis : npm run demo
const fs = require('fs');
const os = require('os');
const path = require('path');
const EmbeddedPostgres = require('embedded-postgres').default;

const PG_PORT = Number(process.env.DEMO_PG_PORT) || 54330;
const API_PORT = Number(process.env.PORT) || 3000;

process.env.PORT = String(API_PORT);
process.env.NODE_ENV = process.env.NODE_ENV || 'development';
process.env.JWT_SECRET = process.env.JWT_SECRET || 'thniyti-demo-jwt-secret-supcom-2026-secure-key!!';
process.env.ALLOWED_EMAIL_DOMAINS = process.env.ALLOWED_EMAIL_DOMAINS || 'supcom.tn';
process.env.DATABASE_URL = `postgres://postgres:postgres@127.0.0.1:${PG_PORT}/thniyti`;

function getLocalIps() {
  const nets = os.networkInterfaces();
  const ips = [];
  for (const list of Object.values(nets)) {
    for (const net of list || []) {
      if (net.family === 'IPv4' && !net.internal) ips.push(net.address);
    }
  }
  return ips;
}

(async () => {
  const dataDir = path.join(os.tmpdir(), 'thniyti-demo-pgdata');
  const firstInit = !fs.existsSync(path.join(dataDir, 'PG_VERSION'));
  fs.mkdirSync(dataDir, { recursive: true });

  console.log('⏳ Démarrage de PostgreSQL embarqué...');
  const pg = new EmbeddedPostgres({
    databaseDir: dataDir,
    user: 'postgres',
    password: 'postgres',
    port: PG_PORT,
    persistent: true,
    initdbFlags: ['--encoding=UTF8', '--locale=C'],
    onLog: () => {},
  });
  if (firstInit) await pg.initialise();
  await pg.start();
  try { await pg.createDatabase('thniyti'); } catch (_) {}

  const db = require('../src/db');
  if (firstInit) {
    await db.query(fs.readFileSync(path.join(__dirname, '..', 'schema.sql'), 'utf8'));
  }
  const { seedDatabase } = require('./seed');
  await seedDatabase(db);

  const app = require('../src/app');
  const server = app.listen(API_PORT, '0.0.0.0', () => {
    const ips = getLocalIps();
    console.log('\n============================================================');
    console.log('🚀 THNIYTI API (MODE DÉMO PRÉ-REMPLI) EN LIGNE !');
    console.log(`   • Local / PC        : http://localhost:${API_PORT}/api`);
    console.log(`   • Émulateur Android : http://10.0.2.2:${API_PORT}/api`);
    for (const ip of ips) {
      console.log(`   • Téléphone Wi-Fi   : http://${ip}:${API_PORT}/api`);
    }
    console.log('------------------------------------------------------------');
    console.log('👤 Comptes étudiants SUP\'COM pré-créés (mot de passe : Secret123!) :');
    console.log('   • Passagère  : yasmine.yahia@supcom.tn');
    console.log('   • Conducteur : karim.benali@supcom.tn  (Clio 4 · demandes reçues)');
    console.log('   • Mixte      : amine.sassi@supcom.tn   (Peugeot 208)');
    console.log('   • Admin      : admin@supcom.tn         (mot de passe : Admin123!)');
    console.log('============================================================\n');
  });

  const shutdown = async () => {
    server.close();
    await db.pool.end().catch(() => {});
    await pg.stop().catch(() => {});
    process.exit(0);
  };
  process.on('SIGINT', shutdown);
  process.on('SIGTERM', shutdown);
})().catch(e => {
  console.error('Erreur démarrage démo :', e);
  process.exit(1);
});
