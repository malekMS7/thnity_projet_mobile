const router = require('express').Router();
const db = require('../db');
const auth = require('../middleware/auth');
const { validate, uuid, z } = require('../middleware/validate');
const { notify } = require('../services/notify');
router.use(auth);

const TAGS = ['ponctuel', 'sympa', 'conduite_sure', 'voiture_propre', 'respectueux', 'en_retard', 'conduite_dangereuse', 'absent'];

// Évaluation mutuelle après un trajet terminé (booking.status = 'done') :
// le passager note le conducteur, le conducteur note le passager
router.post('/', auth.requireVerified, validate(z.object({
  bookingId: uuid, rating: z.number().int().min(1).max(5),
  tags: z.array(z.enum(TAGS)).max(5).default([]), comment: z.string().trim().max(500).optional(),
})), async (req, res) => {
  const { bookingId, rating, tags, comment } = req.body;
  const { rows } = await db.query(
    `SELECT b.id,b.status,b.passenger_id,t.driver_id FROM bookings b JOIN trips t ON t.id=b.trip_id WHERE b.id=$1`, [bookingId]);
  const b = rows[0];
  const me = req.user.sub;
  if (!b || (b.passenger_id !== me && b.driver_id !== me)) return res.status(404).json({ error: 'Réservation introuvable' });
  if (b.status !== 'done') return res.status(409).json({ error: 'Trajet non terminé' });
  const target = me === b.passenger_id ? b.driver_id : b.passenger_id;
  try {
    await db.query(`INSERT INTO reviews (booking_id,author_id,target_id,rating,tags,comment) VALUES ($1,$2,$3,$4,$5,$6)`,
      [bookingId, me, target, rating, tags, comment || null]);
    await notify(null, target, 'Nouvel avis', `Tu as reçu une note de ${rating}/5`, `/users/${target}`);
    res.status(201).json({ ok: true });
  } catch (e) { if (e.code === '23505') return res.status(409).json({ error: 'Avis déjà envoyé' }); throw e; }
});

// Avis reçus par un utilisateur
router.get('/user/:id', async (req, res) => {
  if (!uuid.safeParse(req.params.id).success) return res.status(404).json({ error: 'Utilisateur introuvable' });
  const { rows } = await db.query(
    `SELECT r.id,r.rating,r.tags,r.comment,r.created_at,u.first_name||' '||LEFT(u.last_name,1)||'.' AS author_name
     FROM reviews r JOIN users u ON u.id=r.author_id WHERE r.target_id=$1 ORDER BY r.created_at DESC LIMIT 50`, [req.params.id]);
  res.json(rows);
});

module.exports = router;
module.exports.TAGS = TAGS;
