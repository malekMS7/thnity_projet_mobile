# Thniyti — Application mobile de covoiturage étudiant (Objectifs 5 & 6)

Stack : **Flutter (Dart)** · **Node.js / Express 5** · **PostgreSQL** · **JWT** · **OpenStreetMap (`flutter_map` + GPS)** · **Firebase FCM (optionnel)** · **Audit MobSF**

## 1. Lancer le backend
```bash
cd backend
cp .env.example .env        # renseigner DATABASE_URL et un JWT_SECRET >= 32 caractères
createdb thniyti
npm install
npm run db:init             # ou npm run db:migrate sur une base existante
npm run dev                 # http://localhost:3000/health
```

### Commandes utiles
- **Tests d'intégration automatisés** (PostgreSQL embarqué, 14 scénarios) : `npm test`
- **Promouvoir un compte administrateur** : `npm run make-admin -- prenom.nom@supcom.tn`

## 2. Lancer l'application mobile
```bash
cd mobile
flutter pub get
# Développement (émulateur Android)
flutter run --dart-define=API_URL=http://10.0.2.2:3000/api
# Build release durci (HTTPS obligatoire, offuscation Dart + R8, signature release)
flutter build apk --release --obfuscate --split-debug-info=build/symbols --dart-define=API_URL=https://api.thniyti.tn/api
```

## 3. Endpoints principaux de l'API REST
| Méthode | Route | Rôle |
|---|---|---|
| `POST` | `/api/auth/register` · `/login` | Inscription (`@supcom.tn`), verrouillage anti-force brute, JWT |
| `POST` | `/api/auth/verify` · `/resend-code` | Vérification de l'adresse universitaire (code à 6 chiffres) |
| `GET` · `PATCH` · `DELETE` | `/api/auth/me` | Profil, statistiques, modification, suppression du compte |
| `POST` | `/api/auth/change-password` | Changement sécurisé de mot de passe |
| `GET` · `PUT` · `DELETE` | `/api/vehicles/mine` | Gestion du véhicule conducteur |
| `POST` | `/api/trips` | Publier un trajet (conducteur vérifié avec véhicule) |
| `GET` | `/api/trips/search` · `/nearby` | Recherche multicritères (fuseau `Africa/Tunis`) & trajets proches par GPS |
| `GET` | `/api/trips/mine/published` · `/mine/next` | Publications du conducteur & prochain trajet sur l'accueil |
| `GET` | `/api/trips/:id` | Détail (adresse exacte, position précise et téléphone masqués avant acceptation) |
| `PATCH` | `/api/trips/:id/complete` · `/cancel` | Terminer un trajet (ouvre les avis) · annuler en prévenant les passagers |
| `POST` | `/api/bookings` | Demander une ou plusieurs places |
| `GET` | `/api/bookings/mine` · `/trip/:tripId` | Mes réservations · demandes reçues |
| `PATCH` | `/api/bookings/:id/decision` · `/cancel` | Accepter/refuser (`SELECT ... FOR UPDATE`) · annuler |
| `POST` · `GET` | `/api/reviews` · `/user/:id` | Évaluations mutuelles après trajet terminé |
| `GET` | `/api/users/:id` | Profil public & avis reçus (sans e-mail ni téléphone) |
| `POST` | `/api/reports` | Signaler un utilisateur à la modération |
| `GET` · `PATCH` | `/api/notifications` · `/read-all` · `/:id/read` | Centre de notifications in-app (+ push FCM si configuré) |
| `GET` · `PATCH` | `/api/admin/stats` · `/users` · `/reports` | Espace administrateur : statistiques, vérification, blocage, modération |

## 4. Mesures de sécurité (Objectif 6 — MobSF)
- **Transport & réseau** : `network_security_config.xml` interdisant tout trafic HTTP en clair (`cleartextTrafficPermitted="false"`), garde HTTPS côté Dart en mode `kReleaseMode`, en-têtes `Helmet` et CORS strict côté API.
- **Signature & binaire Android** : signature dédiée V2/V3 (`key.properties`, fin du certificat debug Android), `applicationId` propre `tn.supcom.thniyti`, rétrécissement R8 (`isMinifyEnabled = true`, `isShrinkResources = true`, `proguard-rules.pro`) et offuscation Dart (`--obfuscate --split-debug-info`).
- **Manifeste & surface d'attaque** : `android:allowBackup="false"`, `android:dataExtractionRules` désactivant l'extraction cloud/USB du stockage local, `FLAG_SECURE` sur les écrans sensibles, permissions minimales.
- **Authentification & données** : mots de passe hachés (`bcrypt`, coût 12), JWT `HS256` stocké via `EncryptedSharedPreferences` / Keychain, limitation de débit (`express-rate-limit`), verrouillage temporaire après 5 échecs, validation stricte `zod`, masquage serveur du point de rencontre exact et floutage GPS (~1 km) avant acceptation.
