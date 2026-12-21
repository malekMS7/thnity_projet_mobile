// Peuple la base PostgreSQL avec un jeu de données réaliste SUP'COM / Grand Tunis (idempotent)
const bcrypt = require('bcryptjs');

async function seedDatabase(db) {
  const pwdUser = await bcrypt.hash('Secret123!', 10);
  const pwdAdmin = await bcrypt.hash('Admin123!', 10);

  const upsertUser = async (first, last, email, hash, phone, year, rolePref, role = 'user') => {
    const { rows } = await db.query(
      `INSERT INTO users (first_name,last_name,email,password_hash,phone,institution,study_year,role_pref,role,verified)
       VALUES ($1,$2,$3,$4,$5,'SUP''COM',$6,$7,$8,TRUE)
       ON CONFLICT (email) DO UPDATE SET verified=TRUE, role=EXCLUDED.role
       RETURNING id`,
      [first, last, email, hash, phone, year, rolePref, role],
    );
    return rows[0].id;
  };

  const karimId = await upsertUser('Karim', 'Ben Ali', 'karim.benali@supcom.tn', pwdUser, '+216 22 410 850', 3, 'driver');
  const yasmineId = await upsertUser('Yasmine', 'Yahia', 'yasmine.yahia@supcom.tn', pwdUser, '+216 55 320 190', 2, 'passenger');
  const amineId = await upsertUser('Amine', 'Sassi', 'amine.sassi@supcom.tn', pwdUser, '+216 98 612 340', 2, 'both');
  const malekId = await upsertUser('Malek', 'Slama', 'malek.slama@supcom.tn', pwdUser, '+216 24 778 900', 2, 'both');
  await upsertUser('Mohamed', 'Laabidi', 'admin@supcom.tn', pwdAdmin, '+216 20 100 200', 3, 'both', 'admin');

  await db.query(
    `INSERT INTO vehicles (user_id,model,color,plate,seats) VALUES ($1,'Renault Clio 4','Gris métallisé','214 TUN 4820',4)
     ON CONFLICT (user_id) DO UPDATE SET model=EXCLUDED.model,color=EXCLUDED.color,plate=EXCLUDED.plate,seats=EXCLUDED.seats`,
    [karimId],
  );
  await db.query(
    `INSERT INTO vehicles (user_id,model,color,plate,seats) VALUES ($1,'Peugeot 208','Blanc','228 TUN 1905',4)
     ON CONFLICT (user_id) DO UPDATE SET model=EXCLUDED.model,color=EXCLUDED.color,plate=EXCLUDED.plate,seats=EXCLUDED.seats`,
    [amineId],
  );

  const { rows: existingTrips } = await db.query('SELECT COUNT(*)::int AS c FROM trips');
  if (existingTrips[0].c > 0) return;

  const tomorrow = (h, m) => {
    const d = new Date(Date.now() + 86400_000);
    d.setUTCHours(h - 1, m, 0, 0); // Africa/Tunis = UTC+1
    return d.toISOString();
  };
  const yesterday = new Date(Date.now() - 86400_000).toISOString();

  // 1. Trajet terminé hier -> avec réservation terminée et avis mutuels déjà publiés
  const tDone = (await db.query(
    `INSERT INTO trips (driver_id,origin_label,exact_meeting_point,destination_label,departure_time,seats_total,seats_left,price_per_seat,status,origin_lat,origin_lng,dest_lat,dest_lng)
     VALUES ($1,'Ennasr 2, Ariana','Devant Kiosque Agil, Avenue Hédi Nouira','SUP''COM, El Ghazala',$2,3,2,3.0,'done',36.8601,10.1652,36.8919,10.1859)
     RETURNING id`,
    [karimId, yesterday],
  )).rows[0].id;

  const bDone = (await db.query(
    `INSERT INTO bookings (trip_id,passenger_id,seats,status) VALUES ($1,$2,1,'done') RETURNING id`,
    [tDone, yasmineId],
  )).rows[0].id;

  await db.query(
    `INSERT INTO reviews (booking_id,author_id,target_id,rating,tags,comment) VALUES
     ($1,$2,$3,5,ARRAY['ponctuel','conduite_sure','voiture_propre'],'Trajet très agréable et pile à l''heure devant SUP''COM !'),
     ($1,$3,$2,5,ARRAY['ponctuel','sympa','respectueux'],'Passagère ponctuelle et sympathique.')`,
    [bDone, yasmineId, karimId],
  );

  // 2. Trajet demain matin Ennasr -> SUP'COM (Yasmine déjà acceptée -> voit le point de rencontre, Malek en attente)
  const t1 = (await db.query(
    `INSERT INTO trips (driver_id,origin_label,exact_meeting_point,destination_label,departure_time,seats_total,seats_left,price_per_seat,status,origin_lat,origin_lng,dest_lat,dest_lng)
     VALUES ($1,'Ennasr 2, Ariana','Devant Kiosque Agil, Avenue Hédi Nouira','SUP''COM, El Ghazala',$2,3,2,3.0,'open',36.8601,10.1652,36.8919,10.1859)
     RETURNING id`,
    [karimId, tomorrow(7, 30)],
  )).rows[0].id;

  await db.query(`INSERT INTO bookings (trip_id,passenger_id,seats,status) VALUES ($1,$2,1,'accepted')`, [t1, yasmineId]);
  await db.query(`INSERT INTO bookings (trip_id,passenger_id,seats,status) VALUES ($1,$2,1,'pending')`, [t1, malekId]);

  // 3. Autres trajets ouverts demain autour du Grand Tunis (visibles dans la recherche et sur la carte GPS)
  await db.query(
    `INSERT INTO trips (driver_id,origin_label,exact_meeting_point,destination_label,departure_time,seats_total,seats_left,price_per_seat,status,origin_lat,origin_lng,dest_lat,dest_lng)
     VALUES
     ($1,'La Marsa','Parking Station TGM La Marsa Plage','SUP''COM, El Ghazala',$2,3,3,4.0,'open',36.8782,10.3247,36.8919,10.1859),
     ($1,'El Menzah 6','Rond-point Clinique El Menzah','SUP''COM, El Ghazala',$3,4,3,2.5,'open',36.8485,10.1678,36.8919,10.1859),
     ($4,'Tunis Centre','Avenue Habib Bourguiba, devant Horloge','SUP''COM, El Ghazala',$4_time,3,2,3.5,'open',36.8008,10.1800,36.8919,10.1859)`
      .replace('$4_time', '$5'),
    [amineId, tomorrow(7, 45), tomorrow(8, 15), karimId, tomorrow(8, 0)],
  );

  // Notifications & signalement de démonstration pour l'espace Admin
  await db.query(
    `INSERT INTO notifications (user_id,title,body,link,read) VALUES
     ($1,'Demande acceptée','Karim B. a accepté ta place pour demain 07:30. Le point de rencontre est visible.',$3,FALSE),
     ($2,'Nouvelle demande','Malek S. demande 1 place sur ton trajet Ennasr 2 -> SUP''COM.',$4,FALSE)`,
    [yasmineId, karimId, `/trips/${t1}`, `/requests/${t1}`],
  );

  await db.query(
    `INSERT INTO reports (reporter_id,target_id,trip_id,reason,details,status)
     VALUES ($1,$2,$3,'no_show','Signalement de démonstration pour l''interface de modération Admin.','open')`,
    [karimId, malekId, tDone],
  );
}

module.exports = { seedDatabase };

if (require.main === module) {
  require('dotenv').config();
  const db = require('../src/db');
  seedDatabase(db)
    .then(() => { console.log('✔ Données de démonstration SUP\'COM insérées'); return db.pool.end(); })
    .catch(e => { console.error(e); process.exit(1); });
}
