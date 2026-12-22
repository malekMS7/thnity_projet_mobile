# Thniyti (ثنيتي) — Application mobile de covoiturage étudiant

> **Module Développement Mobile — SUP'COM**  
> **Équipe :** Sassi Amine · Boufaied Moetaz · Slama Malek · Laabidi Mohamed

**Thniyti** (*« Mon chemin »* en dialecte tunisien) est une application mobile de covoiturage communautaire dédiée aux étudiants universitaires en Tunisie (campus pilote : **SUP'COM, El Ghazala**). Elle met en relation les étudiants motorisés disposant de places libres avec leurs camarades effectuant le même trajet quotidien, tout en garantissant la **confiance** (`@supcom.tn` vérifié, évaluations mutuelles) et la **vie privée** (point de rencontre exact et numéro de téléphone masqués jusqu'à l'acceptation de la réservation).

---

## 1. Fonctionnalités principales

- **Inscription & Authentification sécurisée (JWT)**
  - Ouverte à toute adresse e-mail valide (`@gmail.com`, `@supcom.tn`, `@supcom.ucar.tn`, etc., filtrable par domaine via `ALLOWED_EMAIL_DOMAINS`).
  - Vérification effective de la boîte universitaire par **code OTP à 6 chiffres** (haché HMAC-SHA256, expiration 15 min).
  - Connexion JWT (`HS256`) stockée de manière chiffrée dans le **Keystore Android (AES-GCM Tink)** / **Keychain iOS**, avec verrouillage anti-force brute après 5 échecs.
- **Profil étudiant & Gestion du véhicule**
  - Affichage du badge vérifié `✔`, de l'année d'études, de la note moyenne, du nombre de trajets et des avis reçus.
  - Ajout, modification et suppression du véhicule conducteur (modèle, couleur, matricule, nombre de places).
- **Publication & Recherche multicritères / GPS sur carte OpenStreetMap**
  - Assistant de publication en **3 étapes** (itinéraire avec sélection interactive sur carte OpenStreetMap, date/horaire, places & participation en DT).
  - Recherche par départ, arrivée, date (fuseau `Africa/Tunis`), nombre de places et filtre *« Mon établissement »*.
  - Mode **« Trajets près de moi »** combinant **GPS (`geolocator`)**, carte **`flutter_map` (OpenStreetMap)** et calcul de distance sphérique **Haversine** côté PostgreSQL (rayons 2, 5 ou 15 km).
- **Réservation atomique & « Privacy by Design »**
  - Demande de réservation passager, acceptation/refus en un geste par le conducteur et annulation avec libération automatique des places.
  - Transaction SQL avec verrouillage pessimiste **`SELECT ... FOR UPDATE`** empêchant toute sur-réservation sur la dernière place.
  - **Masquage serveur** : tant que la réservation n'est pas `accepted`, `exact_meeting_point` et `driver_phone` restent `null` et la position GPS est floutée à ~1 km (`fuzz()`).
- **Évaluations mutuelles, Notifications & Espace Administrateur**
  - Clôture d'un trajet par le conducteur après le départ, ouvrant les **évaluations croisées 1 à 5★** avec tags qualitatifs et commentaire.
  - Centre de notifications in-app avec compteur temps réel (+ notifications push **Firebase Cloud Messaging** si configuré).
  - Système de **signalement d'utilisateurs** et **tableau de bord Administrateur** (9 statistiques temps réel, traitement des signalements, vérification manuelle et blocage instantané annulant les trajets ouverts).

---

## 2. Architecture & Technologies utilisées

```
thnity_projet_mobile/
├── backend/                     # API REST Node.js / Express 5 + PostgreSQL
│   ├── schema.sql               # Schéma relationnel complet (8 tables UUID)
│   ├── migrations/              # Script de migration SQL incrémentale
│   ├── scripts/
│   │   ├── demo.js              # Serveur clé-en-main (PostgreSQL embarqué + données SUP'COM)
│   │   ├── seed.js              # Jeu de données réaliste Grand Tunis / SUP'COM
│   │   ├── db.js                # Exécuteur SQL multiplateforme (sans dépendre de psql)
│   │   └── make-admin.js        # Promotion d'un compte au rôle admin
│   ├── src/
│   │   ├── app.js               # Pipeline Express 5 (Helmet, CORS, Rate-Limit, routes, erreurs)
│   │   ├── config.js            # Validation de l'environnement (.env)
│   │   ├── db.js                # Pool de connexions PostgreSQL (pg)
│   │   ├── middleware/          # auth.js (JWT + requireVerified/Admin), validate.js (Zod)
│   │   ├── services/            # notify.js (SQL + Firebase FCM), mailer.js (SMTP / Console OTP)
│   │   └── routes/              # auth, vehicles, trips, bookings, reviews, users, reports, admin
│   └── test/api.test.js         # 14 tests d'intégration automatisés sur PostgreSQL réel
└── mobile/                      # Application mobile Flutter (Android & iOS)
    ├── lib/
    │   ├── main.dart            # Point d'entrée, thème français & garde globale JWT 401
    │   ├── core/                # api.dart (client HTTP + Keystore), theme.dart, locations.dart
    │   ├── widgets/             # trip_map.dart (carte OpenStreetMap & sélecteur GPS)
    │   └── screens/             # 13 écrans (Login, Register, OTP, Home, Nearby, Detail, Publish,
    │                            #            MyTrips/Requests, Review, Notifications, Profile, Admin)
    ├── android/                 # Configuration Android durcie (minSdk 24 / Android 7+, signature v1+v2+v3, R8, NetworkSecurityConfig)
    └── test/widget_test.dart    # Test de composant Flutter
```

- **Frontend :** Flutter 3.50 (Dart 3), Material Design 3, icône adaptative Android/iOS personnalisée, `http`, `flutter_secure_storage` v11 (Tink AES-GCM), `flutter_map` v8 (OpenStreetMap), `geolocator`, `url_launcher`, `intl`, `google_fonts`.
- **Backend & Cloud 24/7 :** Node.js ($\ge 20$), Express 5 déployé en HTTPS 24/7 sur **Vercel** (`https://thniyti-api.vercel.app/api`) + **Neon Serverless PostgreSQL 17**, `pg`, `jsonwebtoken`, `bcryptjs`, `zod`, `helmet`, `cors`, `express-rate-limit`, `nodemailer`, `firebase-admin`.
- **Base de données & Qualité :** PostgreSQL 17 (Neon Cloud en production + `embedded-postgres` pour démo/tests locaux), Node Test Runner (14/14 tests), Audit statique **MobSF v4.7.1** (score durci **85/100**, **0 vulnérabilité HIGH**).

---

## 3. Installation et exécution du Backend

Prérequis : **Node.js $\ge$ 20** (et PostgreSQL uniquement si vous choisissez l'Option B).

### Option A — Mode Démo clé-en-main (Recommandé, sans installer PostgreSQL)
Ce mode démarre automatiquement un moteur PostgreSQL embarqué en UTF-8, crée les tables, insère un jeu de données réaliste SUP'COM et affiche l'adresse IP locale pour l'émulateur et les téléphones en Wi-Fi :

```bash
cd backend
npm install
npm run demo
```

Comptes pré-créés disponibles immédiatement :
| Rôle | E-mail | Mot de passe | Particularités |
|---|---|---|---|
| **Passagère** | `yasmine.yahia@supcom.tn` | `Secret123!` | Réservation acceptée (point de rencontre visible) + trajet terminé |
| **Conducteur** | `karim.benali@supcom.tn` | `Secret123!` | Renault Clio 4, trajets publiés et demande en attente à traiter |
| **Mixte** | `amine.sassi@supcom.tn` | `Secret123!` | Peugeot 208, trajets ouverts La Marsa / El Menzah → SUP'COM |
| **Administrateur** | `admin@supcom.tn` | `Admin123!` | Accès complet à l'Espace Administrateur (statistiques & signalements) |

### Option B — Avec une instance PostgreSQL existante
```bash
cd backend
cp .env.example .env        # Renseigner DATABASE_URL et un JWT_SECRET >= 32 caractères
npm install
createdb thniyti
npm run db:init             # Crée l'ensemble des tables (schema.sql)
npm run seed                # Optionnel : insère les données de démonstration SUP'COM
npm run dev                 # Démarre l'API sur http://localhost:3000 (vérification : GET /health)
```
> En développement local sans serveur SMTP configuré, le **code OTP à 6 chiffres** généré à l'inscription s'affiche directement dans la console du terminal backend (`[DEV] Code de vérification pour ...`).

---

## 4. Installation et exécution du Frontend (Flutter & APK)

Prérequis : **Flutter SDK $\ge$ 3.30** et Android Studio (émulateur) ou un smartphone Android.

### Lancer l'application depuis le code source
```bash
cd mobile
flutter pub get

# Sur Émulateur Android (10.0.2.2 pointe vers le localhost du PC hôte) :
flutter run --dart-define=API_URL=http://10.0.2.2:3000/api

# Sur Smartphone Android physique (connecté au même réseau Wi-Fi que le PC) :
flutter run --dart-define=API_URL=http://<IP_LOCALE_DU_PC>:3000/api
```

### Utiliser directement le fichier APK fourni (Fonctionne partout en 4G / Wi-Fi, 24h/24)
L'APK `Thniyti_APK_Fonctionnel.apk` (`v1.2.0+3`) est pré-configuré par défaut sur le backend cloud HTTPS déployé 24h/24 sur Vercel + Neon PostgreSQL (**`https://thniyti-api.vercel.app/api`**) :
1. Installer `Thniyti_APK_Fonctionnel.apk` sur n'importe quel smartphone Android (aucun PC ni configuration réseau n'est requis).
2. Se connecter avec un des comptes de démonstration SUP'COM ou créer un nouveau compte avec n'importe quelle adresse e-mail valide (`@gmail.com`, `@supcom.tn`, etc. — en l'absence de serveur SMTP, le code OTP à 6 chiffres s'affiche sur l'écran de vérification avec remplissage en un clic).
3. *(Optionnel — basculer sur un backend local)* : Sur l'écran de connexion, toucher l'**icône serveur** en haut à droite pour choisir **Cloud 24/7 (Vercel)**, **Émulateur (`10.0.2.2`)** ou saisir l'IP locale d'un PC exécutant `npm run demo`.

### Recompiler l'APK release
```bash
cd mobile
# APK fonctionnel multi-architecture (arm64, armeabi-v7a, x86_64) :
flutter build apk --release

# APK durci production (HTTPS strict + offuscation Dart AOT + R8) :
flutter build apk --release --obfuscate --split-debug-info=build/symbols \
  --dart-define=STRICT_HTTPS=true --dart-define=API_URL=https://api.thniyti.tn/api
```

---

## 5. Communication Frontend ↔ Backend & Endpoints API

Tous les échanges passent par le client centralisé `mobile/lib/core/api.dart` :
1. Lecture du jeton JWT depuis `FlutterSecureStorage` et injection automatique de l'en-tête `Authorization: Bearer <jwt>`.
2. Sérialisation/désérialisation JSON UTF-8 (`Content-Type: application/json`) avec timeout de 15 s.
3. Interception globale des réponses `401 Unauthorized` ou `403 BLOCKED` : purge immédiate du Keystore et redirection automatique vers `LoginScreen`.

| Méthode | Endpoint | Rôle & Logique métier |
|---|---|---|
| `GET` | `/health` | Vérification de disponibilité du serveur (`{"ok": true}`) |
| `POST` | `/api/auth/register` · `/login` | Inscription `@supcom.tn`, anti-force brute, génération JWT |
| `POST` | `/api/auth/verify` · `/resend-code` | Validation de l'adresse universitaire par code OTP à 6 chiffres |
| `GET` · `PATCH` · `DELETE` | `/api/auth/me` | Profil complet, note moyenne, mise à jour, droit à l'effacement |
| `POST` | `/api/auth/change-password` | Modification sécurisée du mot de passe |
| `GET` · `PUT` · `DELETE` | `/api/vehicles/mine` | Consultation, enregistrement et suppression du véhicule conducteur |
| `POST` | `/api/trips` | Publication d'un trajet (exige e-mail vérifié + véhicule enregistré) |
| `GET` | `/api/trips/search` · `/nearby` | Recherche multicritères (`Africa/Tunis`) & recherche GPS Haversine |
| `GET` | `/api/trips/mine/published` · `/mine/next` | Trajets publiés par le conducteur & carte *Mon prochain trajet* |
| `GET` | `/api/trips/:id` | Détail du trajet (adresse exacte, GPS précis et téléphone masqués avant acceptation) |
| `PATCH` | `/api/trips/:id/complete` · `/cancel` | Clôture du trajet (ouvre les avis) · annulation avec notification aux passagers |
| `POST` | `/api/bookings` | Demande de réservation d'une ou plusieurs places |
| `GET` | `/api/bookings/mine` · `/trip/:tripId` | Réservations du passager · demandes reçues par le conducteur |
| `PATCH` | `/api/bookings/:id/decision` · `/cancel` | Acceptation/refus atomique (`SELECT ... FOR UPDATE`) · annulation |
| `POST` · `GET` | `/api/reviews` · `/user/:id` | Évaluations mutuelles 1–5★ après trajet terminé & liste des avis |
| `GET` | `/api/users/:id` | Profil public d'un étudiant (sans e-mail ni téléphone) |
| `POST` | `/api/reports` | Signalement d'un comportement inapproprié à la modération |
| `GET` · `PATCH` | `/api/notifications` · `/unread-count` · `/read-all` | Notifications in-app (+ push Firebase FCM si configuré) |
| `GET` · `PATCH` | `/api/admin/stats` · `/users` · `/reports` | Tableau de bord Admin : statistiques, vérification et blocage de comptes |

---

## 6. Tests automatisés

```bash
# 1. Suite complète de 14 tests d'intégration Backend (démarre sa propre base PostgreSQL isolée) :
cd backend
npm test

# 2. Analyse statique & test de composant Flutter :
cd ../mobile
flutter analyze
flutter test
```
