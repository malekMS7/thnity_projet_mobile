const router = require('express').Router();
const db = require('../db');
const auth = require('../middleware/auth');
router.use(auth);

router.get('/', async (req, res) => {
  const { rows } = await db.query('SELECT * FROM notifications WHERE user_id=$1 ORDER BY created_at DESC LIMIT 50', [req.user.sub]);
  res.json(rows);
});
router.get('/unread-count', async (req, res) => {
  const { rows } = await db.query('SELECT COUNT(*)::int AS count FROM notifications WHERE user_id=$1 AND NOT read', [req.user.sub]);
  res.json(rows[0]);
});
router.patch('/read-all', async (req, res) => {
  await db.query('UPDATE notifications SET read=TRUE WHERE user_id=$1 AND NOT read', [req.user.sub]);
  res.sendStatus(204);
});
router.patch('/:id/read', async (req, res) => {
  await db.query('UPDATE notifications SET read=TRUE WHERE id=$1 AND user_id=$2', [req.params.id, req.user.sub]);
  res.sendStatus(204);
});
module.exports = router;
