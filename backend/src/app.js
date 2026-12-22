const express = require('express');
const cors = require('cors');
const helmet = require('helmet');
const rateLimit = require('express-rate-limit');
const config = require('./config');

const app = express();
app.disable('x-powered-by');
if (config.trustProxy) app.set('trust proxy', config.trustProxy);

app.use(helmet());
// L'application mobile n'envoie pas d'en-tête Origin : seules les origines web listées sont acceptées
app.use(cors({ origin: config.corsOrigins.length ? config.corsOrigins : false }));
app.use(express.json({ limit: '50kb' }));

// Limitation globale du débit (anti-abus / scraping)
app.use('/api', rateLimit({ windowMs: 60_000, limit: config.isTest ? 10_000 : 120, standardHeaders: 'draft-7', legacyHeaders: false,
  message: { error: 'Trop de requêtes, réessaie dans une minute' } }));

app.get('/', (_, res) => res.json({ service: 'Thniyti API', version: '1.2.0', ok: true }));
app.get('/health', (_, res) => res.json({ ok: true }));
app.use('/api/auth', require('./routes/auth'));
app.use('/api/vehicles', require('./routes/vehicles'));
app.use('/api/trips', require('./routes/trips'));
app.use('/api/bookings', require('./routes/bookings'));
app.use('/api/reviews', require('./routes/reviews'));
app.use('/api/users', require('./routes/users'));
app.use('/api/reports', require('./routes/reports'));
app.use('/api/notifications', require('./routes/notifications'));
app.use('/api/admin', require('./routes/admin'));

app.use((req, res) => res.status(404).json({ error: 'Route introuvable' }));

// Gestion d'erreurs centralisée (Express 5 capture aussi les erreurs des handlers async)
// eslint-disable-next-line no-unused-vars
app.use((err, req, res, next) => {
  if (err.type === 'entity.parse.failed') return res.status(400).json({ error: 'JSON invalide' });
  if (err.type === 'entity.too.large') return res.status(413).json({ error: 'Requête trop volumineuse' });
  if (err.code === '22P02') return res.status(400).json({ error: 'Identifiant invalide' }); // uuid mal formé
  console.error(err);
  res.status(500).json({ error: 'Erreur serveur' }); // aucun détail interne renvoyé au client
});

module.exports = app;
