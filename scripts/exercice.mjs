// Quelle épreuve corriger ? Lit la branche (ou l'identifiant) passée par le dépôt de l'élève et trouve
// l'épreuve correspondante dans exercices/*/manifest.json. Écrit « id=… » pour $GITHUB_OUTPUT.
// Échoue si rien ne correspond : on ne corrige jamais une épreuve sans ses tests.
import { existsSync, readdirSync, readFileSync } from 'node:fs';
import { join } from 'node:path';

const demande = String(process.argv[2] ?? '').trim();
// --auto : lancé tout seul (push, tag, pull request) ; une branche sans combat est ignorée, sans erreur.
const auto = process.argv.includes('--auto');
const racine = join(import.meta.dirname, '..', 'exercices');
const exercices = readdirSync(racine).filter((id) => existsSync(join(racine, id, 'manifest.json')));

const trouve = exercices.find((id) => {
  const manifest = JSON.parse(readFileSync(join(racine, id, 'manifest.json'), 'utf8'));
  // L'identifiant, la branche de l'épreuve, ou son code court (lancé à la main : Actions → Manoir → Run workflow).
  return id === demande || manifest.branche === demande || manifest.code === demande;
});
if (!trouve && auto) {
  console.error(`Aucun combat du manoir pour « ${demande} » : rien à corriger.`);
  process.exit(0);
}
if (!trouve) {
  console.error(`::error::Aucune épreuve du manoir pour « ${demande} ». Pousse sur une branche exercice/… de ta Lanterne.`);
  process.exit(1);
}
console.log(`id=${trouve}`);
// Combat qui lit une pull request (sa description) : la branche de tête, pour l'étape « La pull request ».
const manifeste = JSON.parse(readFileSync(join(racine, trouve, 'manifest.json'), 'utf8'));
if (manifeste.pr === true) console.log(`pr=${manifeste.branche}`);
