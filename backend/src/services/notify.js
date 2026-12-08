const db = require('../db');
const config = require('../config');
let messaging = null;
try {
  if (config.firebaseServiceAccount) {
    const admin = require('firebase-admin');
    admin.initializeApp({ credential: admin.credential.cert(require(config.firebaseServiceAccount)) });
    messaging = admin.messaging();
  }
} catch (e) { console.warn('FCM désactivé :', e.message); }

// Enregistre la notification en base puis envoie un push FCM si disponible
async function notify(client, userId, title, body, link) {
  await (client || db).query(
    'INSERT INTO notifications (user_id, title, body, link) VALUES ($1,$2,$3,$4)',
    [userId, title, body, link]);
  if (!messaging) return;
  const { rows } = await db.query('SELECT token FROM device_tokens WHERE user_id=$1', [userId]);
  if (rows.length)
    messaging.sendEachForMulticast({ tokens: rows.map(r => r.token), notification: { title, body }, data: { link: link || '' } })
      .catch(e => console.warn('FCM:', e.message));
}
module.exports = { notify };
