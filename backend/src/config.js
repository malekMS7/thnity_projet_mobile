// Configuration centralisée : l'API refuse de démarrer avec un secret faible
require('dotenv').config();

const env = process.env;
const isProd = env.NODE_ENV === 'production';
const isTest = env.NODE_ENV === 'test';

const jwtSecret = env.JWT_SECRET || '';
if (jwtSecret.length < 32 || jwtSecret === 'change-me') {
  if (isProd) throw new Error('JWT_SECRET manquant ou trop court (32 caractères minimum)');
  if (!isTest) console.warn('⚠ JWT_SECRET faible : à remplacer avant la mise en production');
}

const rawDbUrl = env.DATABASE_URL_POOLED || env.POSTGRES_URL || env.DATABASE_URL;
const databaseUrl = rawDbUrl && rawDbUrl.includes('sslmode=require') && !rawDbUrl.includes('uselibpqcompat=')
  ? rawDbUrl.replace('sslmode=require', 'sslmode=verify-full')
  : rawDbUrl;

module.exports = {
  isProd, isTest,
  port: Number(env.PORT) || 3000,
  databaseUrl,
  jwtSecret: jwtSecret || 'dev-only-secret-not-for-production-use!!',
  jwtExpiresIn: env.JWT_EXPIRES_IN || '7d',
  allowedDomains: (env.ALLOWED_EMAIL_DOMAINS || 'supcom.tn').split(',').map(s => s.trim().toLowerCase()).filter(Boolean),
  corsOrigins: (env.CORS_ORIGINS || '').split(',').map(s => s.trim()).filter(Boolean),
  trustProxy: env.TRUST_PROXY ? Number(env.TRUST_PROXY) : (env.VERCEL ? 1 : 0),
  smtp: env.SMTP_HOST ? { host: env.SMTP_HOST, port: Number(env.SMTP_PORT) || 587, user: env.SMTP_USER, pass: env.SMTP_PASS } : null,
  mailFrom: env.MAIL_FROM || 'Thniyti <no-reply@thniyti.tn>',
  firebaseServiceAccount: env.FIREBASE_SERVICE_ACCOUNT,
};
