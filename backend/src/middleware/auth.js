const jwt = require('jsonwebtoken');
const config = require('../config');
const db = require('../db');

// Garde d'authentification : sans JWT valide -> 401 (le mobile renvoie vers Connexion).
// Le compte est relu en base à chaque requête : un compte bloqué ou supprimé perd l'accès immédiatement.
async function auth(req, res, next) {
  const h = req.headers.authorization || '';
  const token = h.startsWith('Bearer ') ? h.slice(7) : null;
  if (!token) return res.status(401).json({ error: 'Jeton manquant' });
  let payload;
  try {
    payload = jwt.verify(token, config.jwtSecret, { algorithms: ['HS256'] }); // { sub, email }
  } catch {
    return res.status(401).json({ error: 'Jeton invalide ou expiré' });
  }
  const { rows } = await db.query('SELECT id, email, role, verified, blocked FROM users WHERE id=$1', [payload.sub]);
  const u = rows[0];
  if (!u) return res.status(401).json({ error: 'Compte introuvable' });
  if (u.blocked) return res.status(403).json({ error: 'Compte bloqué par la modération', code: 'BLOCKED' });
  req.user = { sub: u.id, email: u.email, role: u.role, verified: u.verified };
  next();
}

// Publier / réserver / évaluer exige une adresse universitaire vérifiée
function requireVerified(req, res, next) {
  if (!req.user.verified) return res.status(403).json({ error: 'Vérifie ton e-mail universitaire pour continuer', code: 'NOT_VERIFIED' });
  next();
}

function requireAdmin(req, res, next) {
  if (req.user.role !== 'admin') return res.status(403).json({ error: 'Accès réservé à l\'administrateur' });
  next();
}

module.exports = auth;
module.exports.requireVerified = requireVerified;
module.exports.requireAdmin = requireAdmin;
