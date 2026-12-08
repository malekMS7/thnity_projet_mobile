const config = require('../config');
let transporter = null;
if (config.smtp) {
  const nodemailer = require('nodemailer');
  transporter = nodemailer.createTransport({
    host: config.smtp.host, port: config.smtp.port, secure: config.smtp.port === 465,
    auth: config.smtp.user ? { user: config.smtp.user, pass: config.smtp.pass } : undefined,
  });
}

// Envoie le code de vérification ; sans SMTP (développement) il est affiché dans la console du serveur
async function sendVerificationCode(email, code) {
  if (!transporter) {
    if (!config.isTest) console.log(`[DEV] Code de vérification pour ${email} : ${code}`);
    return;
  }
  await transporter.sendMail({
    from: config.mailFrom, to: email, subject: 'Thniyti : ton code de vérification',
    text: `Ton code de vérification Thniyti est ${code}. Il expire dans 15 minutes.\nSi tu n'es pas à l'origine de cette demande, ignore ce message.`,
  });
}

module.exports = { sendVerificationCode };
