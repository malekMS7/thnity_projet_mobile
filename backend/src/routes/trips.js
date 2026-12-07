const router = require('express').Router();
const { z } = require('zod');
const db = require('../db');
const auth = require('../middleware/auth');
router.use(auth);

const tripSchema = z.object({
  originLabel: z.string().min(2), exactMeetingPoint: z.string().optional(),
  destinationLabel: z.string().min(2), departureTime: z.string().datetime(),
  seats: z.number().int().min(1).max(8), pricePerSeat: z.number().min(0).max(50),
});

// Publier un trajet (conducteur)
router.post('/', async (req, res) => {
  const p = tripSchema.safeParse(req.body);
  if (!p.success) return res.status(400).json({ error: 'Données invalides', details: p.error.flatten() });
  const d = p.data;
  if (new Date(d.departureTime) < new Date()) return res.status(400).json({ error: 'Date dans le passé' });
  const { rows } = await db.query(
    `INSERT INTO trips (driver_id,origin_label,exact_meeting_point,destination_label,departure_time,seats_total,seats_left,price_per_seat)
     VALUES ($1,$2,$3,$4,$5,$6,$6,$7) RETURNING id,origin_label,destination_label,departure_time,seats_left,price_per_seat`,
    [req.user.sub, d.originLabel, d.exactMeetingPoint, d.destinationLabel, d.departureTime, d.seats, d.pricePerSeat]);
  res.status(201).json(rows[0]);
});

// Mes publications (conducteur) — déclaré avant /:id
router.get('/mine/published', async (req, res) => {
  const { rows } = await db.query(
    `SELECT t.*,(SELECT COUNT(*) FROM bookings b WHERE b.trip_id=t.id AND b.status='pending') AS pending_count
     FROM trips t WHERE driver_id=$1 ORDER BY departure_time DESC`, [req.user.sub]);
  res.json(rows);
});

// Rechercher : ?from=&to=&date=YYYY-MM-DD&seats=1&institution=SUP'COM
router.get('/search', async (req, res) => {
  const { from = '', to = '', date, seats = 1, institution } = req.query;
  const { rows } = await db.query(
    `SELECT t.id,t.origin_label,t.destination_label,t.departure_time,t.seats_left,t.price_per_seat,
            u.id AS driver_id,u.first_name||' '||LEFT(u.last_name,1)||'.' AS driver_name,u.institution,
            COALESCE(ROUND(AVG(r.rating),1),0) AS rating, COUNT(r.id) AS reviews_count
     FROM trips t JOIN users u ON u.id=t.driver_id LEFT JOIN reviews r ON r.target_id=u.id
     WHERE t.status='open' AND t.seats_left >= $1 AND t.departure_time > now()
       AND t.origin_label ILIKE $2 AND t.destination_label ILIKE $3
       AND ($4::date IS NULL OR t.departure_time::date = $4::date)
       AND ($5::text IS NULL OR u.institution = $5)
       AND t.driver_id <> $6
     GROUP BY t.id,u.id ORDER BY t.departure_time`,
    [seats, `%${from}%`, `%${to}%`, date || null, institution || null, req.user.sub]);
  res.json(rows);
});

// Détail : l'adresse exacte n'est renvoyée qu'au conducteur ou à un passager accepté
router.get('/:id', async (req, res) => {
  const { rows } = await db.query(
    `SELECT t.*,u.first_name||' '||LEFT(u.last_name,1)||'.' AS driver_name,u.institution,u.study_year,
            (SELECT row_to_json(v) FROM vehicles v WHERE v.user_id=u.id LIMIT 1) AS vehicle,
            COALESCE((SELECT ROUND(AVG(rating),1) FROM reviews WHERE target_id=u.id),0) AS rating,
            (SELECT status FROM bookings b WHERE b.trip_id=t.id AND b.passenger_id=$2) AS my_booking_status
     FROM trips t JOIN users u ON u.id=t.driver_id WHERE t.id=$1`, [req.params.id, req.user.sub]);
  const t = rows[0];
  if (!t) return res.status(404).json({ error: 'Trajet introuvable' });
  const canSeeExact = t.driver_id === req.user.sub || t.my_booking_status === 'accepted';
  if (!canSeeExact) t.exact_meeting_point = null; // vie privée : adresse masquée
  t.exact_address_hidden = !canSeeExact;
  res.json(t);
});

module.exports = router;
