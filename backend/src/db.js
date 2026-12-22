const { Pool } = require('pg');
const config = require('./config');

let pool;
function getPool() {
  if (!pool) {
    pool = new Pool({
      connectionString: config.databaseUrl,
      max: process.env.VERCEL ? 3 : 10,
      idleTimeoutMillis: 10_000,
      connectionTimeoutMillis: 10_000,
    });
  }
  return pool;
}

module.exports = {
  get pool() { return getPool(); },
  query: (t, p) => getPool().query(t, p),
};
