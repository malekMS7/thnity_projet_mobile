const router = require('express').Router();
const crypto = require('crypto');
const bcrypt = require('bcryptjs');
const jwt = require('jsonwebtoken');
const rateLimit = require('express-rate-limit');
const config = require('../config');
const db = require('../db');
const auth = require('../middleware/auth');
const { validate, z } = require('../middleware/validate');
const { sendVerificationCode } = require('../services/mailer');

const limiter = (windowMin, limit) => rateLimit({ windowMs: windowMin * 60_000, limit: config.isTest ? 10_000 : limit,
  standardHeaders: 'draft-7', legacyHeaders: false, message: { error: 'Trop de tentatives, réessaie plus tard' } });

const MAX_FAILED_LOGINS = 5, LOCK_MINUTES = 15, CODE_TTL_MIN = 15, MAX_CODE_ATTEMPTS = 5;
const DUMMY_HASH = bcrypt.hashSync('timing-equalizer', 10);

const password = z.string().min(8).max(72).regex(/[A-Za-z]/, 'Une lettre minimum').regex(/\d/, 'Un chiffre minimum');
const registerSchema = z.object({
  firstName: z.string().trim().min(1).max(50), lastName: z.string().trim().min(1).max(50),
  email: z.string().trim().toLowerCase().email().max(120), password,
  phone: z.string().trim().regex(/^\+?[0-9 ]{8,15}$/, 'Numéro invalide').optional().or(z.literal('').transform(() => undefined)),
  institution: z.string().trim().max(60).default("SUP'COM"),
  studyYear: z.number().int().min(1).max(8).optional(),
  rolePref: z.enum(['passenger', 'driver', 'both']).default('both'),
});

const sign = u => jwt.sign({ sub: u.id, email: u.email }, config.jwtSecret, { expiresIn: config.jwtExpiresIn, algorithm: 'HS256' });
const hashCode = code => crypto.createHmac('sha256', config.jwtSecret).update(code).digest('hex');

async function issueVerificationCode(user) {
  const code = String(crypto.randomInt(0, 1_000_000)).padStart(6, '0');
  await db.query(`UPDATE users SET verify_code_hash=$1, verify_expires=now() + interval '${CODE_TTL_MIN} minutes', verify_attempts=0 WHERE id=$2`,
    [hashCode(code), user.id]);
  await sendVerificationCode(user.email, code);
  return code;
}

const PUBLIC_FIELDS = 'id,first_name,last_name,email,phone,institution,study_year,role_pref,role,verified';

// Inscription : réservée aux e-mails universitaires, puis code de vérification envoyé par e-mail
router.post('/register', limiter(60, 10), validate(registerSchema), async (req, res) => {
  const d = req.body;
  const domain = d.email.split('@')[1];
  if (!config.allowedDomains.includes('*') && !config.allowedDomains.includes(domain))
    return res.status(403).json({ error: 'E-mail universitaire requis' });
  try {
    const hash = await bcrypt.hash(d.password, 12);
    const { rows } = await db.query(
      `INSERT INTO users (first_name,last_name,email,password_hash,phone,institution,study_year,role_pref)
       VALUES ($1,$2,$3,$4,$5,$6,$7,$8) RETURNING ${PUBLIC_FIELDS}`,
      [d.firstName, d.lastName, d.email, hash, d.phone, d.institution, d.studyYear, d.rolePref]);
    const code = await issueVerificationCode(rows[0]);
    const body = { token: sign(rows[0]), user: rows[0] };
    if (config.isTest) body.devCode = code; // uniquement pour les tests automatisés
    if (!config.smtp) body.demoCode = code; // mode démo sans SMTP : permet de vérifier sur mobile
    res.status(201).json(body);
  } catch (e) {
    if (e.code === '23505') return res.status(409).json({ error: 'Compte déjà existant' });
    throw e;
  }
});

// Connexion : JWT ; verrouillage temporaire après 5 échecs (anti force brute)
router.post('/login', limiter(15, 20), validate(z.object({ email: z.string().trim().toLowerCase().max(120), password: z.string().max(72) })), async (req, res) => {
  const { email, password: pwd } = req.body;
  const { rows } = await db.query('SELECT * FROM users WHERE email=$1', [email]);
  const u = rows[0];
  if (u?.locked_until && new Date(u.locked_until) > new Date())
    return res.status(429).json({ error: `Compte temporairement verrouillé, réessaie dans ${LOCK_MINUTES} minutes` });
  const ok = await bcrypt.compare(pwd, u ? u.password_hash : DUMMY_HASH); // temps constant même si l'e-mail n'existe pas
  if (!u || !ok) {
    if (u) await db.query(
      `UPDATE users SET locked_until = CASE WHEN failed_logins + 1 >= $2 THEN now() + interval '${LOCK_MINUTES} minutes' END,
         failed_logins = CASE WHEN failed_logins + 1 >= $2 THEN 0 ELSE failed_logins + 1 END
       WHERE id=$1`, [u.id, MAX_FAILED_LOGINS]);
    return res.status(401).json({ error: 'Identifiants incorrects' });
  }
  if (u.blocked) return res.status(403).json({ error: 'Compte bloqué par la modération', code: 'BLOCKED' });
  await db.query('UPDATE users SET failed_logins=0, locked_until=NULL WHERE id=$1', [u.id]);
  const user = Object.fromEntries(PUBLIC_FIELDS.split(',').map(k => [k, u[k]]));
  res.json({ token: sign(u), user });
});

// Vérification de l'adresse universitaire (code à 6 chiffres, 15 min, 5 essais)
router.post('/verify', auth, limiter(15, 10), validate(z.object({ code: z.string().regex(/^\d{6}$/) })), async (req, res) => {
  const { rows } = await db.query('SELECT verified, verify_code_hash, verify_expires, verify_attempts FROM users WHERE id=$1', [req.user.sub]);
  const u = rows[0];
  if (u.verified) return res.json({ verified: true });
  if (!u.verify_code_hash || new Date(u.verify_expires) < new Date() || u.verify_attempts >= MAX_CODE_ATTEMPTS)
    return res.status(410).json({ error: 'Code expiré, demande un nouveau code' });
  const ok = crypto.timingSafeEqual(Buffer.from(hashCode(req.body.code)), Buffer.from(u.verify_code_hash));
  if (!ok) {
    await db.query('UPDATE users SET verify_attempts = verify_attempts + 1 WHERE id=$1', [req.user.sub]);
    return res.status(400).json({ error: 'Code incorrect' });
  }
  await db.query('UPDATE users SET verified=TRUE, verify_code_hash=NULL, verify_expires=NULL WHERE id=$1', [req.user.sub]);
  res.json({ verified: true });
});

router.post('/resend-code', auth, limiter(15, 3), async (req, res) => {
  if (req.user.verified) return res.json({ verified: true });
  const code = await issueVerificationCode({ id: req.user.sub, email: req.user.email });
  const body = { sent: true };
  if (config.isTest) body.devCode = code;
  if (!config.smtp) body.demoCode = code;
  res.json(body);
});

// Profil courant (+ note moyenne, nombre de trajets, véhicule)
router.get('/me', auth, async (req, res) => {
  const { rows } = await db.query(
    `SELECT u.id,u.first_name,u.last_name,u.email,u.phone,u.institution,u.study_year,u.role_pref,u.role,u.verified,
            COALESCE(ROUND(AVG(r.rating),1),0) AS rating, COUNT(r.id)::int AS reviews_count,
            (SELECT COUNT(*)::int FROM trips t WHERE t.driver_id=u.id AND t.status='done')
              + (SELECT COUNT(*)::int FROM bookings b WHERE b.passenger_id=u.id AND b.status='done') AS trips_count,
            (SELECT row_to_json(v) FROM vehicles v WHERE v.user_id=u.id) AS vehicle
     FROM users u LEFT JOIN reviews r ON r.target_id=u.id WHERE u.id=$1 GROUP BY u.id`, [req.user.sub]);
  res.json(rows[0]);
});

// Modifier ses informations personnelles
router.patch('/me', auth, validate(z.object({
  firstName: z.string().trim().min(1).max(50).optional(), lastName: z.string().trim().min(1).max(50).optional(),
  phone: z.string().trim().regex(/^\+?[0-9 ]{8,15}$/, 'Numéro invalide').nullable().optional(),
  studyYear: z.number().int().min(1).max(8).nullable().optional(),
  rolePref: z.enum(['passenger', 'driver', 'both']).optional(),
})), async (req, res) => {
  const map = { firstName: 'first_name', lastName: 'last_name', phone: 'phone', studyYear: 'study_year', rolePref: 'role_pref' };
  const entries = Object.entries(req.body).filter(([k]) => k in map);
  if (!entries.length) return res.status(400).json({ error: 'Aucune modification' });
  const sets = entries.map(([k], i) => `${map[k]}=$${i + 2}`).join(',');  // colonnes issues d'une liste blanche
  const { rows } = await db.query(`UPDATE users SET ${sets} WHERE id=$1 RETURNING ${PUBLIC_FIELDS}`, [req.user.sub, ...entries.map(([, v]) => v)]);
  res.json(rows[0]);
});

router.post('/change-password', auth, limiter(15, 10), validate(z.object({ currentPassword: z.string().max(72), newPassword: password })), async (req, res) => {
  const { rows } = await db.query('SELECT password_hash FROM users WHERE id=$1', [req.user.sub]);
  if (!(await bcrypt.compare(req.body.currentPassword, rows[0].password_hash))) return res.status(401).json({ error: 'Mot de passe actuel incorrect' });
  await db.query('UPDATE users SET password_hash=$1 WHERE id=$2', [await bcrypt.hash(req.body.newPassword, 12), req.user.sub]);
  res.sendStatus(204);
});

// Suppression du compte et de toutes les données associées (droit à l'effacement)
router.delete('/me', auth, validate(z.object({ password: z.string().max(72) })), async (req, res) => {
  const { rows } = await db.query('SELECT password_hash FROM users WHERE id=$1', [req.user.sub]);
  if (!(await bcrypt.compare(req.body.password, rows[0].password_hash))) return res.status(401).json({ error: 'Mot de passe incorrect' });
  await db.query('DELETE FROM users WHERE id=$1', [req.user.sub]);
  res.sendStatus(204);
});

// Enregistrement du jeton FCM de l'appareil
router.post('/device-token', auth, validate(z.object({ token: z.string().min(10).max(4096) })), async (req, res) => {
  await db.query(`INSERT INTO device_tokens (token,user_id) VALUES ($1,$2)
                  ON CONFLICT (token) DO UPDATE SET user_id=EXCLUDED.user_id`, [req.body.token, req.user.sub]);
  res.sendStatus(204);
});

module.exports = router;
