const router = require('express').Router();
const db = require('../db');
const auth = require('../middleware/auth');
router.use(auth);

// Évaluer le conducteur après un trajet terminé (booking.status = 'done')
router.post('/', async (req, res) => {
  const { bookingId, rating, tags = [], comment } = req.body;
  const { rows } = await db.query(
    `SELECT b.id,b.status,b.passenger_id,t.driver_id FROM bookings b JOIN trips t ON t.id=b.trip_id WHERE b.id=$1`, [bookingId]);
  const b = rows[0];
  if (!b || b.passenger_id !== req.user.sub) return res.status(404).json({ error: 'Réservation introuvable' });
  if (b.status !== 'done') return res.status(409).json({ error: 'Trajet non terminé' });
  if (!(rating >= 1 && rating <= 5)) return res.status(400).json({ error: 'Note de 1 à 5' });
  try {
    await db.query(`INSERT INTO reviews (booking_id,author_id,target_id,rating,tags,comment) VALUES ($1,$2,$3,$4,$5,$6)`,
      [bookingId, req.user.sub, b.driver_id, rating, tags, comment]);
    res.sendStatus(201);
  } catch (e) { if (e.code === '23505') return res.status(409).json({ error: 'Avis déjà envoyé' }); throw e; }
});

module.exports = router;
