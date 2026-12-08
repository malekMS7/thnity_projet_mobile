const config = require('./config');
const app = require('./app');

app.listen(config.port, () => console.log(`Thniyti API sur http://localhost:${config.port}`));
