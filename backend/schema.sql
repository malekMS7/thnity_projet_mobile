-- Thniyti : schéma complet (installation neuve). Pour une base existante : migrations/002_objectif6.sql
CREATE EXTENSION IF NOT EXISTS pgcrypto;

CREATE TABLE users (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  first_name TEXT NOT NULL, last_name TEXT NOT NULL,
  email TEXT UNIQUE NOT NULL, password_hash TEXT NOT NULL,
  phone TEXT, institution TEXT NOT NULL DEFAULT 'SUP''COM',
  study_year INT CHECK (study_year BETWEEN 1 AND 8),
  role_pref TEXT NOT NULL DEFAULT 'both' CHECK (role_pref IN ('passenger','driver','both')),
  role TEXT NOT NULL DEFAULT 'user' CHECK (role IN ('user','admin')),
  verified BOOLEAN NOT NULL DEFAULT FALSE,
  verify_code_hash TEXT, verify_expires TIMESTAMPTZ, verify_attempts INT NOT NULL DEFAULT 0,
  blocked BOOLEAN NOT NULL DEFAULT FALSE,
  failed_logins INT NOT NULL DEFAULT 0, locked_until TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE vehicles (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL UNIQUE REFERENCES users(id) ON DELETE CASCADE,
  model TEXT NOT NULL, color TEXT, plate TEXT, seats INT NOT NULL CHECK (seats BETWEEN 1 AND 8)
);

CREATE TABLE trips (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  driver_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  origin_label TEXT NOT NULL,          -- visible par tous (zone approximative)
  exact_meeting_point TEXT,            -- visible uniquement après acceptation
  destination_label TEXT NOT NULL,
  origin_lat DOUBLE PRECISION, origin_lng DOUBLE PRECISION,  -- arrondis (~1 km) pour les non-acceptés
  dest_lat DOUBLE PRECISION, dest_lng DOUBLE PRECISION,
  departure_time TIMESTAMPTZ NOT NULL,
  seats_total INT NOT NULL CHECK (seats_total > 0),
  seats_left INT NOT NULL CHECK (seats_left >= 0),
  price_per_seat NUMERIC(5,2) NOT NULL CHECK (price_per_seat >= 0),
  status TEXT NOT NULL DEFAULT 'open' CHECK (status IN ('open','full','done','cancelled')),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX idx_trips_search ON trips (departure_time, status);
CREATE INDEX idx_trips_driver ON trips (driver_id);

CREATE TABLE bookings (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  trip_id UUID NOT NULL REFERENCES trips(id) ON DELETE CASCADE,
  passenger_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  seats INT NOT NULL DEFAULT 1 CHECK (seats > 0),
  status TEXT NOT NULL DEFAULT 'pending' CHECK (status IN ('pending','accepted','refused','cancelled','done')),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (trip_id, passenger_id)
);

-- Évaluations mutuelles : passager -> conducteur et conducteur -> passager, après un trajet terminé
CREATE TABLE reviews (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  booking_id UUID NOT NULL REFERENCES bookings(id) ON DELETE CASCADE,
  author_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  target_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  rating INT NOT NULL CHECK (rating BETWEEN 1 AND 5),
  tags TEXT[] DEFAULT '{}', comment TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (booking_id, author_id)
);
CREATE INDEX idx_reviews_target ON reviews (target_id);

CREATE TABLE notifications (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  title TEXT NOT NULL, body TEXT, link TEXT, read BOOLEAN NOT NULL DEFAULT FALSE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX idx_notifications_user ON notifications (user_id, created_at DESC);

CREATE TABLE device_tokens (
  token TEXT PRIMARY KEY,
  user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE
);

-- Signalements traités par l'administrateur
CREATE TABLE reports (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  reporter_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  target_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  trip_id UUID REFERENCES trips(id) ON DELETE SET NULL,
  reason TEXT NOT NULL CHECK (reason IN ('behaviour','no_show','dangerous_driving','fake_profile','harassment','other')),
  details TEXT,
  status TEXT NOT NULL DEFAULT 'open' CHECK (status IN ('open','resolved','dismissed')),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
