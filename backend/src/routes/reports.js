const router = require('express').Router();
const rateLimit = require('express-rate-limit');
const config = require('../config');
const db = require('../db');
const auth = require('../middleware/auth');
const { validate, uuid, z } = require('../middleware/validate');
router.use(auth);

const REASONS = ['behaviour', 'no_show', 'dangerous_driving', 'fake_profile', 'harassment', 'other'];

// Signaler un utilisateur (traité par l'administrateur)
router.post('/', rateLimit({ windowMs: 3600_000, limit: config.isTest ? 10_000 : 10, message: { error: 'Trop de signalements' } }),
  validate(z.object({ targetId: uuid, tripId: uuid.optional(), reason: z.enum(REASONS), details: z.string().trim().max(1000).optional() })),
  async (req, res) => {
    const { targetId, tripId, reason, details } = req.body;
    if (targetId === req.user.sub) return res.status(400).json({ error: 'Tu ne peux pas te signaler toi-même' });
    const { rows: t } = await db.query('SELECT 1 FROM users WHERE id=$1', [targetId]);
    if (!t.length) return res.status(404).json({ error: 'Utilisateur introuvable' });
    const { rows } = await db.query(
      `INSERT INTO reports (reporter_id,target_id,trip_id,reason,details) VALUES ($1,$2,$3,$4,$5) RETURNING id,status,created_at`,
      [req.user.sub, targetId, tripId || null, reason, details || null]);
    res.status(201).json(rows[0]);
  });

module.exports = router;
module.exports.REASONS = REASONS;
