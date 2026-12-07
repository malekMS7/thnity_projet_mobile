const jwt = require('jsonwebtoken');

// Garde d'authentification : sans JWT valide -> 401 (le mobile renvoie vers Connexion)
module.exports = function auth(req, res, next) {
  const h = req.headers.authorization || '';
  const token = h.startsWith('Bearer ') ? h.slice(7) : null;
  if (!token) return res.status(401).json({ error: 'Jeton manquant' });
  try {
    req.user = jwt.verify(token, process.env.JWT_SECRET); // { sub, email }
    next();
  } catch {
    res.status(401).json({ error: 'Jeton invalide ou expiré' });
  }
};
