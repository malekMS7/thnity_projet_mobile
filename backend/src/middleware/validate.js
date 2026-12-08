const { z } = require('zod');

// Valide req.body avec un schéma zod ; renvoie 400 avec le détail des champs
const validate = schema => (req, res, next) => {
  const p = schema.safeParse(req.body ?? {});
  if (!p.success) return res.status(400).json({ error: 'Données invalides', details: p.error.flatten().fieldErrors });
  req.body = p.data;
  next();
};

const uuid = z.string().uuid();

// Échappe % et _ pour les recherches ILIKE (évite les jokers injectés par l'utilisateur)
const likeEscape = s => String(s).replace(/[\\%_]/g, c => '\\' + c);

module.exports = { validate, uuid, likeEscape, z };
