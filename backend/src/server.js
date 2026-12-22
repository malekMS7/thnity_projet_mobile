const config = require('./config');
const app = require('./app');

if (!process.env.VERCEL) {
  app.listen(config.port, () => console.log(`Thniyti API sur http://localhost:${config.port}`));
}

module.exports = app;
