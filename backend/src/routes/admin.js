const router = require('express').Router();
const db = require('../db');
const auth = require('../middleware/auth');
const { validate, likeEscape, z } = require('../middleware/validate');
const { notify } = require('../services/notify');
router.use(auth, auth.requireAdmin);

// Statistiques globales
router.get('/stats', async (req, res) => {
  const { rows } = await db.query(`SELECT
    (SELECT COUNT(*)::int FROM users) AS users,
    (SELECT COUNT(*)::int FROM users WHERE verified) AS verified_users,
    (SELECT COUNT(*)::int FROM users WHERE blocked) AS blocked_users,
    (SELECT COUNT(*)::int FROM trips) AS trips,
    (SELECT COUNT(*)::int FROM trips WHERE status IN ('open','full') AND departure_time > now()) AS upcoming_trips,
    (SELECT COUNT(*)::int FROM trips WHERE status='done') AS done_trips,
    (SELECT COUNT(*)::int FROM bookings) AS bookings,
    (SELECT COUNT(*)::int FROM bookings WHERE status IN ('accepted','done')) AS accepted_bookings,
    (SELECT COALESCE(ROUND(AVG(rating),2),0) FROM reviews) AS avg_rating,
    (SELECT COUNT(*)::int FROM reports WHERE status='open') AS open_reports`);
  res.json(rows[0]);
});

// Liste des utilisateurs (recherche par nom / e-mail)
router.get('/users', async (req, res) => {
  const q = String(req.query.q || '').slice(0, 60);
  const { rows } = await db.query(
    `SELECT u.id,u.first_name,u.last_name,u.email,u.institution,u.verified,u.blocked,u.role,u.created_at,
            (SELECT COUNT(*)::int FROM reports WHERE target_id=u.id) AS reports_count,
            COALESCE((SELECT ROUND(AVG(rating),1) FROM reviews WHERE target_id=u.id),0) AS rating
     FROM users u
     WHERE $1 = '' OR u.email ILIKE $2 OR (u.first_name||' '||u.last_name) ILIKE $2
     ORDER BY u.created_at DESC LIMIT 100`, [q, `%${likeEscape(q)}%`]);
  res.json(rows);
});

// Vérification manuelle d'un compte
router.patch('/users/:id/verify', async (req, res) => {
  const { rowCount } = await db.query('UPDATE users SET verified=TRUE, verify_code_hash=NULL WHERE id=$1', [req.params.id]);
  if (!rowCount) return res.status(404).json({ error: 'Utilisateur introuvable' });
  await notify(null, req.params.id, 'Compte vérifié', 'Ton profil est maintenant vérifié ✔', '/profile');
  res.json({ id: req.params.id, verified: true });
});

// Bloquer / débloquer : un compte bloqué perd l'accès immédiatement et ses trajets à venir sont annulés
router.patch('/users/:id/block', validate(z.object({ blocked: z.boolean() })), async (req, res) => {
  if (req.params.id === req.user.sub) return res.status(400).json({ error: 'Tu ne peux pas te bloquer toi-même' });
  const client = await db.pool.connect();
  try {
    await client.query('BEGIN');
    const { rowCount } = await client.query(`UPDATE users SET blocked=$1 WHERE id=$2 AND role<>'admin'`, [req.body.blocked, req.params.id]);
    if (!rowCount) { await client.query('ROLLBACK'); return res.status(404).json({ error: 'Utilisateur introuvable' }); }
    if (req.body.blocked) {
      const { rows: trips } = await client.query(
        `UPDATE trips SET status='cancelled' WHERE driver_id=$1 AND status IN ('open','full') RETURNING id`, [req.params.id]);
      for (const t of trips) {
        const { rows: bs } = await client.query(
          `UPDATE bookings SET status='cancelled' WHERE trip_id=$1 AND status IN ('pending','accepted') RETURNING passenger_id`, [t.id]);
        for (const b of bs) await notify(client, b.passenger_id, 'Trajet annulé', 'Un trajet que tu avais réservé a été annulé par la modération', `/trips/${t.id}`);
      }
    }
    await client.query('COMMIT');
    res.json({ id: req.params.id, blocked: req.body.blocked });
  } catch (e) { await client.query('ROLLBACK'); throw e; }
  finally { client.release(); }
});

// Signalements
router.get('/reports', async (req, res) => {
  const status = ['open', 'resolved', 'dismissed'].includes(req.query.status) ? req.query.status : null;
  const { rows } = await db.query(
    `SELECT r.*, a.first_name||' '||a.last_name AS reporter_name, a.email AS reporter_email,
            t.first_name||' '||t.last_name AS target_name, t.email AS target_email, t.blocked AS target_blocked
     FROM reports r JOIN users a ON a.id=r.reporter_id JOIN users t ON t.id=r.target_id
     WHERE $1::text IS NULL OR r.status=$1 ORDER BY r.created_at DESC LIMIT 100`, [status]);
  res.json(rows);
});

router.patch('/reports/:id', validate(z.object({ status: z.enum(['open', 'resolved', 'dismissed']) })), async (req, res) => {
  const { rowCount } = await db.query('UPDATE reports SET status=$1 WHERE id=$2', [req.body.status, req.params.id]);
  if (!rowCount) return res.status(404).json({ error: 'Signalement introuvable' });
  res.json({ id: req.params.id, status: req.body.status });
});

module.exports = router;
