const router = require('express').Router();
const bcrypt = require('bcryptjs');
const jwt = require('jsonwebtoken');
const { z } = require('zod');
const db = require('../db');
const auth = require('../middleware/auth');

const registerSchema = z.object({
  firstName: z.string().min(1), lastName: z.string().min(1),
  email: z.string().email(), password: z.string().min(8),
  phone: z.string().optional(), institution: z.string().default("SUP'COM"),
  rolePref: z.enum(['passenger', 'driver', 'both']).default('both'),
});

const sign = u => jwt.sign({ sub: u.id, email: u.email }, process.env.JWT_SECRET,
  { expiresIn: process.env.JWT_EXPIRES_IN || '7d' });

// Inscription : réservée aux e-mails universitaires
router.post('/register', async (req, res) => {
  const p = registerSchema.safeParse(req.body);
  if (!p.success) return res.status(400).json({ error: 'Données invalides', details: p.error.flatten() });
  const d = p.data;
  const domain = d.email.split('@')[1].toLowerCase();
  const allowed = (process.env.ALLOWED_EMAIL_DOMAINS || 'supcom.tn').split(',');
  if (!allowed.includes(domain)) return res.status(403).json({ error: 'E-mail universitaire requis' });
  try {
    const hash = await bcrypt.hash(d.password, 10);
    const { rows } = await db.query(
      `INSERT INTO users (first_name,last_name,email,password_hash,phone,institution,role_pref)
       VALUES ($1,$2,$3,$4,$5,$6,$7) RETURNING id,first_name,last_name,email,institution,verified`,
      [d.firstName, d.lastName, d.email.toLowerCase(), hash, d.phone, d.institution, d.rolePref]);
    res.status(201).json({ token: sign(rows[0]), user: rows[0] });
  } catch (e) {
    if (e.code === '23505') return res.status(409).json({ error: 'Compte déjà existant' });
    throw e;
  }
});

// Connexion : retourne un JWT
router.post('/login', async (req, res) => {
  const { email, password } = req.body || {};
  const { rows } = await db.query('SELECT * FROM users WHERE email=$1', [String(email || '').toLowerCase()]);
  const u = rows[0];
  if (!u || !(await bcrypt.compare(password || '', u.password_hash)))
    return res.status(401).json({ error: 'Identifiants incorrects' });
  delete u.password_hash;
  res.json({ token: sign(u), user: u });
});

// Profil courant (+ note moyenne, nombre de trajets, véhicule)
router.get('/me', auth, async (req, res) => {
  const { rows } = await db.query(
    `SELECT u.id,u.first_name,u.last_name,u.email,u.institution,u.study_year,u.verified,
            COALESCE(ROUND(AVG(r.rating),1),0) AS rating, COUNT(r.id) AS reviews_count,
            (SELECT COUNT(*) FROM trips t WHERE t.driver_id=u.id AND t.status='done') AS trips_count,
            (SELECT row_to_json(v) FROM vehicles v WHERE v.user_id=u.id LIMIT 1) AS vehicle
     FROM users u LEFT JOIN reviews r ON r.target_id=u.id WHERE u.id=$1 GROUP BY u.id`, [req.user.sub]);
  res.json(rows[0]);
});

// Enregistrement du jeton FCM de l'appareil
router.post('/device-token', auth, async (req, res) => {
  await db.query(`INSERT INTO device_tokens (token,user_id) VALUES ($1,$2)
                  ON CONFLICT (token) DO UPDATE SET user_id=EXCLUDED.user_id`, [req.body.token, req.user.sub]);
  res.sendStatus(204);
});

module.exports = router;
