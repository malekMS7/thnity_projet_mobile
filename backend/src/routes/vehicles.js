const router = require('express').Router();
const db = require('../db');
const auth = require('../middleware/auth');
const { validate, z } = require('../middleware/validate');
router.use(auth);

// Un véhicule par conducteur
router.get('/mine', async (req, res) => {
  const { rows } = await db.query('SELECT * FROM vehicles WHERE user_id=$1', [req.user.sub]);
  res.json(rows[0] || null);
});

router.put('/mine', validate(z.object({
  model: z.string().trim().min(2).max(60), color: z.string().trim().max(30).optional().nullable(),
  plate: z.string().trim().max(20).optional().nullable(), seats: z.number().int().min(1).max(8),
})), async (req, res) => {
  const d = req.body;
  const { rows } = await db.query(
    `INSERT INTO vehicles (user_id,model,color,plate,seats) VALUES ($1,$2,$3,$4,$5)
     ON CONFLICT (user_id) DO UPDATE SET model=EXCLUDED.model,color=EXCLUDED.color,plate=EXCLUDED.plate,seats=EXCLUDED.seats
     RETURNING *`, [req.user.sub, d.model, d.color, d.plate, d.seats]);
  res.json(rows[0]);
});

router.delete('/mine', async (req, res) => {
  await db.query('DELETE FROM vehicles WHERE user_id=$1', [req.user.sub]);
  res.sendStatus(204);
});

module.exports = router;
