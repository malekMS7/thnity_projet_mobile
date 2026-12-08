const router = require('express').Router();
const db = require('../db');
const auth = require('../middleware/auth');
const { uuid } = require('../middleware/validate');
router.use(auth);

// Profil public : jamais d'e-mail ni de téléphone, nom abrégé
router.get('/:id', async (req, res) => {
  if (!uuid.safeParse(req.params.id).success) return res.status(404).json({ error: 'Utilisateur introuvable' });
  const { rows } = await db.query(
    `SELECT u.id,u.first_name||' '||LEFT(u.last_name,1)||'.' AS name,u.institution,u.study_year,u.verified,u.created_at,
            COALESCE((SELECT ROUND(AVG(rating),1) FROM reviews WHERE target_id=u.id),0) AS rating,
            (SELECT COUNT(*)::int FROM reviews WHERE target_id=u.id) AS reviews_count,
            (SELECT COUNT(*)::int FROM trips WHERE driver_id=u.id AND status='done') AS trips_as_driver,
            (SELECT row_to_json(v) FROM (SELECT model,color,seats FROM vehicles WHERE user_id=u.id) v) AS vehicle
     FROM users u WHERE u.id=$1 AND NOT u.blocked`, [req.params.id]);
  if (!rows[0]) return res.status(404).json({ error: 'Utilisateur introuvable' });
  res.json(rows[0]);
});

module.exports = router;
