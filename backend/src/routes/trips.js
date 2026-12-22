const router = require('express').Router();
const db = require('../db');
const auth = require('../middleware/auth');
const { requireVerified } = auth;
const { validate, likeEscape, uuid, z } = require('../middleware/validate');
const { notify } = require('../services/notify');
router.use(auth);

const TZ = 'Africa/Tunis';
const lat = z.number().min(-90).max(90), lng = z.number().min(-180).max(180);
const tripSchema = z.object({
  originLabel: z.string().trim().min(2).max(120), exactMeetingPoint: z.string().trim().max(200).optional(),
  destinationLabel: z.string().trim().min(2).max(120), departureTime: z.string().datetime({ offset: true }),
  seats: z.number().int().min(1).max(8), pricePerSeat: z.number().min(0).max(10000),
  originLat: lat.optional(), originLng: lng.optional(), destLat: lat.optional(), destLng: lng.optional(),
});

// Vie privée : coordonnées arrondies à ~1 km tant que la réservation n'est pas acceptée
const fuzz = v => v == null ? null : Math.round(v * 100) / 100;

// Publier un trajet (conducteur vérifié, avec véhicule)
router.post('/', requireVerified, validate(tripSchema), async (req, res) => {
  const d = req.body;
  const dep = new Date(d.departureTime);
  if (dep < new Date()) return res.status(400).json({ error: 'Date dans le passé' });
  if (dep > new Date(Date.now() + 90 * 864e5)) return res.status(400).json({ error: 'Date trop lointaine (90 jours max.)' });
  const { rows: v } = await db.query('SELECT seats FROM vehicles WHERE user_id=$1', [req.user.sub]);
  if (!v.length) return res.status(409).json({ error: 'Ajoute ton véhicule dans ton profil avant de publier', code: 'NO_VEHICLE' });
  if (d.seats > v[0].seats) return res.status(400).json({ error: `Ton véhicule n'a que ${v[0].seats} places` });
  const { rows } = await db.query(
    `INSERT INTO trips (driver_id,origin_label,exact_meeting_point,destination_label,departure_time,seats_total,seats_left,price_per_seat,
                        origin_lat,origin_lng,dest_lat,dest_lng)
     VALUES ($1,$2,$3,$4,$5,$6,$6,$7,$8,$9,$10,$11) RETURNING id,origin_label,destination_label,departure_time,seats_left,price_per_seat`,
    [req.user.sub, d.originLabel, d.exactMeetingPoint || null, d.destinationLabel, d.departureTime, d.seats, d.pricePerSeat,
      d.originLat ?? null, d.originLng ?? null, d.destLat ?? null, d.destLng ?? null]);
  res.status(201).json(rows[0]);
});

// Mes publications (conducteur) — déclaré avant /:id
router.get('/mine/published', async (req, res) => {
  const { rows } = await db.query(
    `SELECT t.*,
       (SELECT COUNT(*)::int FROM bookings b WHERE b.trip_id=t.id AND b.status='pending') AS pending_count,
       (SELECT COUNT(*)::int FROM bookings b WHERE b.trip_id=t.id AND b.status IN ('accepted','done')) AS passengers_count
     FROM trips t WHERE driver_id=$1 ORDER BY departure_time DESC`, [req.user.sub]);
  res.json(rows);
});

// Prochain trajet (conducteur ou passager) pour la carte « Mon prochain trajet » de l'accueil
router.get('/mine/next', async (req, res) => {
  const { rows } = await db.query(
    `SELECT * FROM (
       SELECT t.id AS trip_id, t.origin_label, t.destination_label, t.departure_time, 'driver' AS role, t.status,
              NULL AS other_name, (SELECT COUNT(*)::int FROM bookings b WHERE b.trip_id=t.id AND b.status='pending') AS pending_count
       FROM trips t WHERE t.driver_id=$1 AND t.status IN ('open','full') AND t.departure_time > now() - interval '2 hours'
       UNION ALL
       SELECT t.id, t.origin_label, t.destination_label, t.departure_time, 'passenger', b.status,
              u.first_name||' '||LEFT(u.last_name,1)||'.', 0
       FROM bookings b JOIN trips t ON t.id=b.trip_id JOIN users u ON u.id=t.driver_id
       WHERE b.passenger_id=$1 AND b.status IN ('pending','accepted') AND t.status IN ('open','full')
         AND t.departure_time > now() - interval '2 hours'
     ) x ORDER BY departure_time LIMIT 1`, [req.user.sub]);
  res.json(rows[0] || null);
});

const searchQuery = z.object({
  from: z.string().max(120).default(''), to: z.string().max(120).default(''),
  date: z.string().regex(/^\d{4}-\d{2}-\d{2}$/).optional(),
  seats: z.coerce.number().int().min(1).max(8).default(1),
  institution: z.string().max(60).optional(),
});

const SEARCH_SELECT = `
  SELECT t.id,t.origin_label,t.destination_label,t.departure_time,t.seats_left,t.price_per_seat,t.origin_lat,t.origin_lng,
         u.id AS driver_id,u.first_name||' '||LEFT(u.last_name,1)||'.' AS driver_name,u.institution,u.verified AS driver_verified,
         COALESCE((SELECT ROUND(AVG(rating),1) FROM reviews WHERE target_id=u.id),0) AS rating,
         (SELECT COUNT(*)::int FROM reviews WHERE target_id=u.id) AS reviews_count
  FROM trips t JOIN users u ON u.id=t.driver_id
  WHERE t.status='open' AND t.departure_time > now() AND NOT u.blocked AND t.driver_id <> $1`;

// Rechercher : ?from=&to=&date=YYYY-MM-DD&seats=1&institution=SUP'COM (date interprétée à l'heure de Tunis)
router.get('/search', async (req, res) => {
  const p = searchQuery.safeParse(req.query);
  if (!p.success) return res.status(400).json({ error: 'Paramètres invalides' });
  const q = p.data;
  const { rows } = await db.query(
    `${SEARCH_SELECT} AND t.seats_left >= $2
       AND t.origin_label ILIKE $3 AND t.destination_label ILIKE $4
       AND ($5::date IS NULL OR (t.departure_time AT TIME ZONE '${TZ}')::date = $5::date)
       AND ($6::text IS NULL OR u.institution = $6)
     ORDER BY t.departure_time LIMIT 100`,
    [req.user.sub, q.seats, `%${likeEscape(q.from)}%`, `%${likeEscape(q.to)}%`, q.date || null, q.institution || null]);
  res.json(rows.map(t => ({ ...t, origin_lat: fuzz(t.origin_lat), origin_lng: fuzz(t.origin_lng) })));
});

// Trajets près de moi : départ à moins de radiusKm de la position GPS (formule de haversine)
router.get('/nearby', async (req, res) => {
  const p = z.object({ lat: z.coerce.number().min(-90).max(90), lng: z.coerce.number().min(-180).max(180),
    radiusKm: z.coerce.number().min(0.5).max(30).default(5) }).safeParse(req.query);
  if (!p.success) return res.status(400).json({ error: 'Position invalide' });
  const { lat: la, lng: lo, radiusKm } = p.data;
  const dist = `(6371 * acos(LEAST(1, cos(radians($2)) * cos(radians(t.origin_lat)) * cos(radians(t.origin_lng) - radians($3))
                + sin(radians($2)) * sin(radians(t.origin_lat)))))`;
  const { rows } = await db.query(
    `SELECT * FROM (${SEARCH_SELECT.replace('SELECT t.id', `SELECT ${dist} AS distance_km, t.id`)} AND t.origin_lat IS NOT NULL) x
     WHERE distance_km <= $4 ORDER BY departure_time LIMIT 100`, [req.user.sub, la, lo, radiusKm]);
  res.json(rows.map(t => ({ ...t, distance_km: Math.round(t.distance_km * 10) / 10, origin_lat: fuzz(t.origin_lat), origin_lng: fuzz(t.origin_lng) })));
});

// Détail : l'adresse exacte, la position précise et le téléphone ne sont renvoyés qu'au conducteur ou à un passager accepté
router.get('/:id', async (req, res) => {
  if (!uuid.safeParse(req.params.id).success) return res.status(404).json({ error: 'Trajet introuvable' });
  const { rows } = await db.query(
    `SELECT t.*,u.first_name||' '||LEFT(u.last_name,1)||'.' AS driver_name,u.institution,u.study_year,u.phone AS driver_phone,
            u.verified AS driver_verified,
            (SELECT row_to_json(v) FROM (SELECT model,color,seats FROM vehicles WHERE user_id=u.id) v) AS vehicle,
            COALESCE((SELECT ROUND(AVG(rating),1) FROM reviews WHERE target_id=u.id),0) AS rating,
            (SELECT COUNT(*)::int FROM reviews WHERE target_id=u.id) AS reviews_count,
            (SELECT status FROM bookings b WHERE b.trip_id=t.id AND b.passenger_id=$2) AS my_booking_status,
            (SELECT id FROM bookings b WHERE b.trip_id=t.id AND b.passenger_id=$2) AS my_booking_id
     FROM trips t JOIN users u ON u.id=t.driver_id WHERE t.id=$1`, [req.params.id, req.user.sub]);
  const t = rows[0];
  if (!t) return res.status(404).json({ error: 'Trajet introuvable' });
  t.is_driver = t.driver_id === req.user.sub;
  const canSeeExact = t.is_driver || ['accepted', 'done'].includes(t.my_booking_status);
  if (!canSeeExact) {
    t.exact_meeting_point = null;
    t.driver_phone = null;
    t.origin_lat = fuzz(t.origin_lat); t.origin_lng = fuzz(t.origin_lng);
  }
  t.exact_address_hidden = !canSeeExact;
  res.json(t);
});

// Annuler un trajet (conducteur) : les passagers sont prévenus
router.patch('/:id/cancel', async (req, res) => {
  const client = await db.pool.connect();
  try {
    await client.query('BEGIN');
    const { rows } = await client.query('SELECT * FROM trips WHERE id=$1 AND driver_id=$2 FOR UPDATE', [req.params.id, req.user.sub]);
    const t = rows[0];
    if (!t) { await client.query('ROLLBACK'); return res.status(404).json({ error: 'Trajet introuvable' }); }
    if (!['open', 'full'].includes(t.status)) { await client.query('ROLLBACK'); return res.status(409).json({ error: 'Trajet déjà terminé ou annulé' }); }
    await client.query(`UPDATE trips SET status='cancelled' WHERE id=$1`, [t.id]);
    const { rows: bs } = await client.query(
      `UPDATE bookings SET status='cancelled' WHERE trip_id=$1 AND status IN ('pending','accepted') RETURNING passenger_id`, [t.id]);
    for (const b of bs) await notify(client, b.passenger_id, 'Trajet annulé', `Le trajet ${t.origin_label} → ${t.destination_label} a été annulé par le conducteur`, `/trips/${t.id}`);
    await client.query('COMMIT');
    res.json({ id: t.id, status: 'cancelled' });
  } catch (e) { await client.query('ROLLBACK'); throw e; }
  finally { client.release(); }
});

// Terminer un trajet (conducteur, après l'heure de départ) : ouvre les évaluations
router.patch('/:id/complete', async (req, res) => {
  const client = await db.pool.connect();
  try {
    await client.query('BEGIN');
    const { rows } = await client.query('SELECT * FROM trips WHERE id=$1 AND driver_id=$2 FOR UPDATE', [req.params.id, req.user.sub]);
    const t = rows[0];
    if (!t) { await client.query('ROLLBACK'); return res.status(404).json({ error: 'Trajet introuvable' }); }
    if (!['open', 'full'].includes(t.status)) { await client.query('ROLLBACK'); return res.status(409).json({ error: 'Trajet déjà terminé ou annulé' }); }
    if (new Date(t.departure_time) > new Date()) { await client.query('ROLLBACK'); return res.status(409).json({ error: 'Le trajet n\'a pas encore commencé' }); }
    await client.query(`UPDATE trips SET status='done' WHERE id=$1`, [t.id]);
    await client.query(`UPDATE bookings SET status='refused' WHERE trip_id=$1 AND status='pending'`, [t.id]);
    const { rows: bs } = await client.query(`UPDATE bookings SET status='done' WHERE trip_id=$1 AND status='accepted' RETURNING passenger_id`, [t.id]);
    for (const b of bs) await notify(client, b.passenger_id, 'Trajet terminé', 'Comment s\'est passé ton trajet ? Évalue ton conducteur', `/trips/${t.id}`);
    await client.query('COMMIT');
    res.json({ id: t.id, status: 'done' });
  } catch (e) { await client.query('ROLLBACK'); throw e; }
  finally { client.release(); }
});

module.exports = router;
