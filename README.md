# Thniyti — Objectif 5 : développement

Stack : **Flutter (Dart)** · **Node.js / Express** · **PostgreSQL** · JWT · Firebase FCM (optionnel)

## Lancer le backend
```bash
cd backend
cp .env.example .env        # renseigner DATABASE_URL et JWT_SECRET
createdb thniyti && npm run db:init
npm install && npm run dev  # http://localhost:3000/health
```

## Lancer l'application
```bash
cd mobile
flutter create . --platforms=android,ios   # génère les dossiers android/ios (une seule fois)
flutter pub get
flutter run --dart-define=API_URL=http://10.0.2.2:3000/api   # émulateur Android
```
(Appareil réel : remplacer par l'IP de votre PC, ex. `http://192.168.1.20:3000/api`.)

## Endpoints principaux
| Méthode | Route | Rôle |
|---|---|---|
| POST | /api/auth/register · /login | Inscription (@supcom.tn) · JWT |
| GET | /api/auth/me | Profil, note, véhicule |
| POST | /api/trips | Publier un trajet |
| GET | /api/trips/search | Rechercher (from, to, date, seats, institution) |
| GET | /api/trips/:id | Détail (adresse exacte masquée) |
| POST | /api/bookings | Demander une place |
| GET | /api/bookings/mine · /trip/:id | Mes réservations · demandes reçues |
| PATCH | /api/bookings/:id/decision · /cancel | Accepter/refuser · annuler |
| POST | /api/reviews | Évaluer après trajet terminé |
| GET | /api/notifications | Notifications |
