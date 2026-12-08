// Tests d'intégration de l'API sur une vraie base PostgreSQL embarquée : npm test
process.env.NODE_ENV = 'test';
process.env.JWT_SECRET = 'test-secret-'.padEnd(48, 'x');
process.env.ALLOWED_EMAIL_DOMAINS = 'supcom.tn';

const { test, before, after } = require('node:test');
const assert = require('node:assert/strict');
const fs = require('fs');
const os = require('os');
const path = require('path');
const EmbeddedPostgres = require('embedded-postgres').default;

const PORT_PG = 54329;
let pg, server, base, db;

before(async () => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'thniyti-pg-'));
  pg = new EmbeddedPostgres({ databaseDir: dir, user: 'postgres', password: 'postgres', port: PORT_PG, persistent: false, initdbFlags: ['--encoding=UTF8', '--locale=C'], onLog: () => {} });
  await pg.initialise();
  await pg.start();
  await pg.createDatabase('thniyti_test');
  process.env.DATABASE_URL = `postgres://postgres:postgres@localhost:${PORT_PG}/thniyti_test`;
  db = require('../src/db');
  await db.query(fs.readFileSync(path.join(__dirname, '..', 'schema.sql'), 'utf8'));
  const app = require('../src/app');
  await new Promise(r => { server = app.listen(0, r); });
  base = `http://localhost:${server.address().port}/api`;
});

after(async () => {
  server?.close();
  await db?.pool.end();
  await pg?.stop();
});

async function api(method, p, body, token) {
  const res = await fetch(base + p, {
    method, headers: { 'Content-Type': 'application/json', ...(token ? { Authorization: `Bearer ${token}` } : {}) },
    body: body ? JSON.stringify(body) : undefined,
  });
  const text = await res.text();
  return { status: res.status, body: text ? JSON.parse(text) : null };
}

const reg = (email, extra = {}) => api('POST', '/auth/register', { firstName: 'Test', lastName: 'User', email, password: 'secret123', ...extra });
const inOneDay = () => new Date(Date.now() + 864e5).toISOString();
const S = {};

test('inscription : domaine, mot de passe, doublon', async () => {
  assert.equal((await reg('a@gmail.com')).status, 403);
  assert.equal((await api('POST', '/auth/register', { firstName: 'A', lastName: 'B', email: 'x@supcom.tn', password: 'short' })).status, 400);
  const d = await reg('karim.b@supcom.tn', { firstName: 'Karim', lastName: 'Ben Ali', phone: '+216 22 333 444', studyYear: 3 });
  assert.equal(d.status, 201);
  assert.equal(d.body.user.verified, false);
  assert.equal(d.body.user.password_hash, undefined);
  S.driver = d.body.token; S.driverCode = d.body.devCode; S.driverId = d.body.user.id;
  const p = await reg('yasmine.y@supcom.tn', { firstName: 'Yasmine', lastName: 'Yahia' });
  S.pass = p.body.token; S.passCode = p.body.devCode; S.passId = p.body.user.id;
  assert.equal((await reg('karim.b@supcom.tn')).status, 409);
});

test('jeton absent, invalide ou falsifié -> 401', async () => {
  assert.equal((await api('GET', '/auth/me')).status, 401);
  assert.equal((await api('GET', '/auth/me', null, 'abc.def.ghi')).status, 401);
  const [h, , s] = S.driver.split('.');
  const forged = Buffer.from(JSON.stringify({ sub: S.passId, email: 'x' })).toString('base64url');
  assert.equal((await api('GET', '/auth/me', null, `${h}.${forged}.${s}`)).status, 401);
});

test('vérification e-mail obligatoire pour publier', async () => {
  const r = await api('POST', '/trips', { originLabel: 'Ennasr', destinationLabel: "SUP'COM", departureTime: inOneDay(), seats: 2, pricePerSeat: 3 }, S.driver);
  assert.equal(r.status, 403); assert.equal(r.body.code, 'NOT_VERIFIED');
  assert.equal((await api('POST', '/auth/verify', { code: S.driverCode === '000000' ? '111111' : '000000' }, S.driver)).status, 400);
  assert.equal((await api('POST', '/auth/verify', { code: S.driverCode }, S.driver)).body.verified, true);
  assert.equal((await api('POST', '/auth/verify', { code: S.passCode }, S.pass)).body.verified, true);
});

test('véhicule requis puis publication', async () => {
  const t = { originLabel: 'Ennasr 2', exactMeetingPoint: 'Station Agil, Ennasr 2', destinationLabel: "SUP'COM", departureTime: inOneDay(),
    seats: 3, pricePerSeat: 3.5, originLat: 36.8601, originLng: 10.1652, destLat: 36.8919, destLng: 10.1859 };
  assert.equal((await api('POST', '/trips', t, S.driver)).body.code, 'NO_VEHICLE');
  assert.equal((await api('PUT', '/vehicles/mine', { model: 'Clio 4', color: 'Grise', seats: 4 }, S.driver)).status, 200);
  assert.equal((await api('POST', '/trips', { ...t, seats: 6 }, S.driver)).status, 400);
  assert.equal((await api('POST', '/trips', { ...t, departureTime: '2020-01-01T08:00:00Z' }, S.driver)).status, 400);
  const r = await api('POST', '/trips', t, S.driver);
  assert.equal(r.status, 201); S.tripId = r.body.id;
});

test('recherche, jokers échappés, position floutée, trajets proches', async () => {
  const date = new Date(Date.now() + 864e5).toLocaleDateString('en-CA', { timeZone: 'Africa/Tunis' });
  const r = await api('GET', `/trips/search?from=ennasr&to=sup&date=${date}`, null, S.pass);
  assert.equal(r.status, 200); assert.equal(r.body.length, 1);
  assert.equal(r.body[0].origin_lat, 36.86); // arrondi ~1 km
  assert.equal((await api('GET', '/trips/search?from=%25%25', null, S.pass)).body.length, 0);
  assert.equal((await api('GET', '/trips/search?seats=abc', null, S.pass)).status, 400);
  assert.equal((await api('GET', '/trips/search', null, S.driver)).body.length, 0); // pas ses propres trajets
  const n = await api('GET', '/trips/nearby?lat=36.862&lng=10.168&radiusKm=2', null, S.pass);
  assert.equal(n.body.length, 1); assert.ok(n.body[0].distance_km < 2);
  assert.equal((await api('GET', '/trips/nearby?lat=36.4&lng=10.6&radiusKm=2', null, S.pass)).body.length, 0);
});

test('réservation, adresse masquée puis révélée, sur-réservation', async () => {
  let d = await api('GET', `/trips/${S.tripId}`, null, S.pass);
  assert.equal(d.body.exact_meeting_point, null); assert.equal(d.body.driver_phone, null); assert.equal(d.body.exact_address_hidden, true);
  assert.equal((await api('POST', '/bookings', { tripId: S.tripId, seats: 9 }, S.pass)).status, 400);
  const b = await api('POST', '/bookings', { tripId: S.tripId, seats: 1 }, S.pass);
  assert.equal(b.status, 201); S.bookingId = b.body.id;
  assert.equal((await api('POST', '/bookings', { tripId: S.tripId }, S.pass)).status, 409);
  assert.equal((await api('POST', '/bookings', { tripId: S.tripId }, S.driver)).status, 400);
  assert.equal((await api('PATCH', `/bookings/${S.bookingId}/decision`, { decision: 'accepted' }, S.pass)).status, 404); // pas son trajet
  assert.equal((await api('PATCH', `/bookings/${S.bookingId}/decision`, { decision: 'maybe' }, S.driver)).status, 400);
  assert.equal((await api('PATCH', `/bookings/${S.bookingId}/decision`, { decision: 'accepted' }, S.driver)).status, 200);
  d = await api('GET', `/trips/${S.tripId}`, null, S.pass);
  assert.equal(d.body.exact_meeting_point, 'Station Agil, Ennasr 2'); assert.equal(d.body.seats_left, 2);
  assert.equal(d.body.driver_phone, '+216 22 333 444');
  const next = await api('GET', '/trips/mine/next', null, S.pass);
  assert.equal(next.body.trip_id, S.tripId); assert.equal(next.body.status, 'accepted');
  const notifs = await api('GET', '/notifications/unread-count', null, S.pass);
  assert.ok(notifs.body.count >= 1);
});

test('annulation puis nouvelle demande', async () => {
  assert.equal((await api('PATCH', `/bookings/${S.bookingId}/cancel`, null, S.pass)).status, 200);
  assert.equal((await api('GET', `/trips/${S.tripId}`, null, S.pass)).body.seats_left, 3);
  assert.equal((await api('POST', '/bookings', { tripId: S.tripId }, S.pass)).status, 201);
  assert.equal((await api('PATCH', `/bookings/${S.bookingId}/decision`, { decision: 'accepted' }, S.driver)).status, 200);
});

test('terminer le trajet puis évaluations mutuelles', async () => {
  assert.equal((await api('PATCH', `/trips/${S.tripId}/complete`, null, S.driver)).status, 409); // pas encore parti
  assert.equal((await api('POST', '/reviews', { bookingId: S.bookingId, rating: 5 }, S.pass)).status, 409);
  await db.query(`UPDATE trips SET departure_time = now() - interval '1 hour' WHERE id=$1`, [S.tripId]);
  assert.equal((await api('PATCH', `/trips/${S.tripId}/complete`, null, S.pass)).status, 404);
  assert.equal((await api('PATCH', `/trips/${S.tripId}/complete`, null, S.driver)).status, 200);
  assert.equal((await api('POST', '/reviews', { bookingId: S.bookingId, rating: 6 }, S.pass)).status, 400);
  assert.equal((await api('POST', '/reviews', { bookingId: S.bookingId, rating: 5, tags: ['ponctuel', 'sympa'], comment: 'Top' }, S.pass)).status, 201);
  assert.equal((await api('POST', '/reviews', { bookingId: S.bookingId, rating: 5 }, S.pass)).status, 409);
  assert.equal((await api('POST', '/reviews', { bookingId: S.bookingId, rating: 4 }, S.driver)).status, 201);
  const me = await api('GET', '/auth/me', null, S.driver);
  assert.equal(Number(me.body.rating), 5); assert.equal(me.body.trips_count, 1); assert.equal(me.body.vehicle.model, 'Clio 4');
  const mine = await api('GET', '/bookings/mine', null, S.pass);
  assert.equal(mine.body[0].status, 'done'); assert.equal(mine.body[0].reviewed, true);
  assert.equal((await api('GET', `/reviews/user/${S.driverId}`, null, S.pass)).body.length, 1);
  const pub = await api('GET', `/users/${S.driverId}`, null, S.pass);
  assert.equal(pub.body.name, 'Karim B.'); assert.equal(pub.body.email, undefined);
});

test('annulation d\'un trajet par le conducteur', async () => {
  const t = await api('POST', '/trips', { originLabel: 'La Marsa', destinationLabel: "SUP'COM", departureTime: inOneDay(), seats: 2, pricePerSeat: 4 }, S.driver);
  await api('POST', '/bookings', { tripId: t.body.id }, S.pass);
  assert.equal((await api('PATCH', `/trips/${t.body.id}/cancel`, null, S.driver)).status, 200);
  const mine = await api('GET', '/bookings/mine', null, S.pass);
  assert.equal(mine.body.find(b => b.trip_id === t.body.id).status, 'cancelled');
});

test('profil : modification et validation', async () => {
  assert.equal((await api('PATCH', '/auth/me', { studyYear: 2, phone: '+216 55 111 222' }, S.pass)).body.study_year, 2);
  assert.equal((await api('PATCH', '/auth/me', { phone: '<script>' }, S.pass)).status, 400);
  assert.equal((await api('PATCH', '/auth/me', { role: 'admin' }, S.pass)).status, 400); // champ non autorisé ignoré -> aucune modification
});

test('signalement et administration', async () => {
  assert.equal((await api('POST', '/reports', { targetId: S.passId, reason: 'no_show' }, S.pass)).status, 400);
  assert.equal((await api('POST', '/reports', { targetId: S.passId, reason: 'no_show', details: 'Absent' }, S.driver)).status, 201);
  assert.equal((await api('GET', '/admin/stats', null, S.driver)).status, 403);
  await db.query(`UPDATE users SET role='admin' WHERE id=$1`, [S.driverId]);
  const st = await api('GET', '/admin/stats', null, S.driver);
  assert.equal(st.status, 200); assert.equal(st.body.open_reports, 1); assert.equal(st.body.users, 2);
  const reps = await api('GET', '/admin/reports?status=open', null, S.driver);
  assert.equal(reps.body.length, 1);
  assert.equal((await api('PATCH', `/admin/reports/${reps.body[0].id}`, { status: 'resolved' }, S.driver)).status, 200);
  assert.equal((await api('GET', '/admin/users?q=yasm', null, S.driver)).body.length, 1);
  assert.equal((await api('PATCH', `/admin/users/${S.passId}/block`, { blocked: true }, S.driver)).status, 200);
  const blocked = await api('GET', '/auth/me', null, S.pass);
  assert.equal(blocked.status, 403); assert.equal(blocked.body.code, 'BLOCKED');
  assert.equal((await api('POST', '/auth/login', { email: 'yasmine.y@supcom.tn', password: 'secret123' })).status, 403);
  assert.equal((await api('PATCH', `/admin/users/${S.passId}/block`, { blocked: false }, S.driver)).status, 200);
});

test('connexion : verrouillage après 5 échecs', async () => {
  assert.equal((await api('POST', '/auth/login', { email: 'yasmine.y@supcom.tn', password: 'secret123' })).status, 200);
  for (let i = 0; i < 5; i++) assert.equal((await api('POST', '/auth/login', { email: 'yasmine.y@supcom.tn', password: 'wrong' })).status, 401);
  assert.equal((await api('POST', '/auth/login', { email: 'yasmine.y@supcom.tn', password: 'secret123' })).status, 429);
  assert.equal((await api('POST', '/auth/login', { email: 'nobody@supcom.tn', password: 'x' })).status, 401);
});

test('robustesse : erreurs gérées sans planter le serveur', async () => {
  assert.equal((await api('GET', '/trips/not-a-uuid', null, S.driver)).status, 404);
  assert.equal((await api('PATCH', '/trips/not-a-uuid/cancel', null, S.driver)).status, 400);
  const bad = await fetch(base + '/auth/login', { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: '{bad json' });
  assert.equal(bad.status, 400);
  assert.equal((await api('GET', '/nope', null, S.driver)).status, 404);
  const h = await fetch(base.replace('/api', '/health'));
  assert.equal(h.headers.get('x-powered-by'), null);
  assert.ok(h.headers.get('strict-transport-security'));
});

test('suppression du compte', async () => {
  assert.equal((await api('DELETE', '/auth/me', { password: 'wrong' }, S.driver)).status, 401);
  assert.equal((await api('DELETE', '/auth/me', { password: 'secret123' }, S.driver)).status, 204);
  assert.equal((await api('GET', '/auth/me', null, S.driver)).status, 401);
});
