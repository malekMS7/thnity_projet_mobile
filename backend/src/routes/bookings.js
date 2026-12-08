const router = require('express').Router();
const db = require('../db');
const auth = require('../middleware/auth');
const { requireVerified } = auth;
const { validate, uuid, z } = require('../middleware/validate');
const { notify } = require('../services/notify');
router.use(auth);

// Demander une place (passager vérifié) — séquence « réserver une place »
router.post('/', requireVerified, validate(z.object({ tripId: uuid, seats: z.number().int().min(1).max(8).default(1) })), async (req, res) => {
  const { tripId, seats } = req.body;
  const { rows } = await db.query('SELECT * FROM trips WHERE id=$1', [tripId]);
  const trip = rows[0];
  if (!trip) return res.status(404).json({ error: 'Trajet introuvable' });
  if (trip.driver_id === req.user.sub) return res.status(400).json({ error: "C'est votre propre trajet" });
  if (new Date(trip.departure_time) < new Date()) return res.status(409).json({ error: 'Ce trajet est déjà parti' });
  if (trip.status !== 'open' || trip.seats_left < seats) return res.status(409).json({ error: 'Plus de place disponible' });
  // Une demande annulée peut être renvoyée ; sinon une seule demande par trajet
  const b = await db.query(
    `INSERT INTO bookings (trip_id,passenger_id,seats) VALUES ($1,$2,$3)
     ON CONFLICT (trip_id,passenger_id) DO UPDATE SET status='pending', seats=EXCLUDED.seats, created_at=now()
       WHERE bookings.status='cancelled'
     RETURNING *`, [tripId, req.user.sub, seats]);
  if (!b.rows.length) return res.status(409).json({ error: 'Demande déjà envoyée' });
  await notify(null, trip.driver_id, 'Nouvelle demande', 'Un étudiant demande une place dans ton trajet', `/requests/${tripId}`);
  res.status(201).json(b.rows[0]);
});

// Mes réservations (passager) ; le point de rencontre n'apparaît qu'une fois acceptée
router.get('/mine', async (req, res) => {
  const { rows } = await db.query(
    `SELECT b.id,b.status,b.seats,t.id AS trip_id,t.origin_label,t.destination_label,t.departure_time,t.status AS trip_status,
            t.price_per_seat,u.id AS driver_id,u.first_name||' '||LEFT(u.last_name,1)||'.' AS driver_name,
            CASE WHEN b.status='accepted' THEN t.exact_meeting_point END AS meeting_point,
            CASE WHEN b.status='accepted' THEN u.phone END AS driver_phone,
            EXISTS (SELECT 1 FROM reviews r WHERE r.booking_id=b.id AND r.author_id=$1) AS reviewed
     FROM bookings b JOIN trips t ON t.id=b.trip_id JOIN users u ON u.id=t.driver_id
     WHERE b.passenger_id=$1 ORDER BY t.departure_time DESC`, [req.user.sub]);
  res.json(rows);
});

// Demandes reçues pour un trajet (conducteur)
router.get('/trip/:tripId', async (req, res) => {
  if (!uuid.safeParse(req.params.tripId).success) return res.status(404).json({ error: 'Trajet introuvable' });
  const { rows } = await db.query(
    `SELECT b.id,b.status,b.seats,u.id AS passenger_id,u.first_name||' '||LEFT(u.last_name,1)||'.' AS passenger_name,u.study_year,u.institution,
            CASE WHEN b.status='accepted' THEN u.phone END AS phone,
            COALESCE((SELECT ROUND(AVG(rating),1) FROM reviews WHERE target_id=u.id),0) AS rating,
            (SELECT COUNT(*)::int FROM reviews WHERE target_id=u.id) AS reviews_count,
            EXISTS (SELECT 1 FROM reviews r WHERE r.booking_id=b.id AND r.author_id=$2) AS reviewed
     FROM bookings b JOIN trips t ON t.id=b.trip_id JOIN users u ON u.id=b.passenger_id
     WHERE b.trip_id=$1 AND t.driver_id=$2 ORDER BY b.created_at`, [req.params.tripId, req.user.sub]);
  res.json(rows);
});

// Accepter / refuser (conducteur) — transaction + verrou pour éviter la sur-réservation
router.patch('/:id/decision', validate(z.object({ decision: z.enum(['accepted', 'refused']) })), async (req, res) => {
  const { decision } = req.body;
  const client = await db.pool.connect();
  try {
    await client.query('BEGIN');
    const { rows } = await client.query(
      `SELECT b.*,t.driver_id,t.seats_left,t.status AS trip_status FROM bookings b JOIN trips t ON t.id=b.trip_id
       WHERE b.id=$1 FOR UPDATE OF t,b`, [req.params.id]);
    const b = rows[0];
    if (!b || b.driver_id !== req.user.sub) { await client.query('ROLLBACK'); return res.status(404).json({ error: 'Demande introuvable' }); }
    if (b.status !== 'pending') { await client.query('ROLLBACK'); return res.status(409).json({ error: 'Déjà traitée' }); }
    if (!['open', 'full'].includes(b.trip_status)) { await client.query('ROLLBACK'); return res.status(409).json({ error: 'Trajet terminé ou annulé' }); }
    if (decision === 'accepted') {
      if (b.seats_left < b.seats) { await client.query('ROLLBACK'); return res.status(409).json({ error: 'Plus assez de places' }); }
      await client.query(
        `UPDATE trips SET seats_left=seats_left-$1, status=CASE WHEN seats_left-$1=0 THEN 'full' ELSE status END WHERE id=$2`,
        [b.seats, b.trip_id]);
    }
    await client.query('UPDATE bookings SET status=$1 WHERE id=$2', [decision, b.id]);
    await notify(client, b.passenger_id,
      decision === 'accepted' ? 'Demande acceptée' : 'Demande refusée',
      decision === 'accepted' ? 'Le point de rencontre est maintenant visible' : 'Cherche un autre trajet à la même heure',
      `/trips/${b.trip_id}`);
    await client.query('COMMIT');
    res.json({ id: b.id, status: decision });
  } catch (e) { await client.query('ROLLBACK'); throw e; }
  finally { client.release(); }
});

// Annuler (passager) : libère les places si la demande était acceptée et prévient le conducteur
router.patch('/:id/cancel', async (req, res) => {
  const client = await db.pool.connect();
  try {
    await client.query('BEGIN');
    const { rows } = await client.query(
      `SELECT b.*,t.driver_id,t.status AS trip_status FROM bookings b JOIN trips t ON t.id=b.trip_id
       WHERE b.id=$1 AND b.passenger_id=$2 FOR UPDATE OF b,t`, [req.params.id, req.user.sub]);
    const b = rows[0];
    if (!b || !['pending', 'accepted'].includes(b.status) || !['open', 'full'].includes(b.trip_status))
      { await client.query('ROLLBACK'); return res.status(409).json({ error: 'Annulation impossible' }); }
    if (b.status === 'accepted')
      await client.query(`UPDATE trips SET seats_left=seats_left+$1, status='open' WHERE id=$2`, [b.seats, b.trip_id]);
    await client.query(`UPDATE bookings SET status='cancelled' WHERE id=$1`, [b.id]);
    await notify(client, b.driver_id, 'Réservation annulée', 'Un passager a annulé sa place', `/requests/${b.trip_id}`);
    await client.query('COMMIT');
    res.json({ id: b.id, status: 'cancelled' });
  } catch (e) { await client.query('ROLLBACK'); throw e; }
  finally { client.release(); }
});

module.exports = router;
