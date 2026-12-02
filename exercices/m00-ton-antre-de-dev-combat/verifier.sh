# shellcheck shell=bash disable=SC2016
# Combat 00.1 du manoir : ton dépôt, ton prénom, ton premier workflow vert.
verifie "Ta Lanterne vient du modèle de la formation (pom.xml de la Lanterne, workflow Manoir)" \
  bash -c 'grep -q "<artifactId>lanterne</artifactId>" pom.xml && [ -f .github/workflows/manoir.yml ]'
fichier=src/main/resources/application.properties
prenom=$(grep -aE '^nocturne\.dev\.prenom=' "$fichier" 2>/dev/null | head -1 | cut -d= -f2- | tr -d '[:space:]' || true)
# Un éditeur réglé en ISO-8859-1 (IntelliJ, par défaut, pour les .properties) enregistre « é » dans un octet que Maven,
# en UTF-8, refuse : on le dit clairement au lieu d'un « A_REMPLIR » incompréhensible.
utf8=oui
if [ -f "$fichier" ] && ! iconv -f UTF-8 -t UTF-8 "$fichier" >/dev/null 2>&1; then
  utf8=non
  ko "Ton application.properties n'est pas enregistré en UTF-8 (ton éditeur a changé l'encodage, et les accents cassent le build). IntelliJ : Settings → Editor → File Encodings → « Default encoding for properties files » = UTF-8, puis rouvre le fichier et réécris ton prénom"
else
  verifie "Ton prénom remplace A_REMPLIR (nocturne.dev.prenom, dans application.properties)" \
    bash -c '[ -n "$1" ] && [ "$1" != A_REMPLIR ]' _ "$prenom"
fi
if mvn -B -q -ntp verify >/tmp/manoir-mvn.log 2>&1; then
  ok "Le build Maven passe (mvn verify)"
else
  grep -E "ERROR" /tmp/manoir-mvn.log | head -20
  if grep -qE "MalformedInput|filtering .*application\.properties" /tmp/manoir-mvn.log; then
    ko "Le build Maven doit passer : il bute sur l'encodage d'application.properties (voir la ligne sur l'UTF-8)"
  else
    ko "Le build Maven doit passer : lance ./mvnw verify sur ta machine, et lis l'erreur ci-dessus"
  fi
fi
if [ "$utf8" = oui ] && [ -n "$prenom" ] && [ "$prenom" != A_REMPLIR ]; then
  echo "🕯 Bienvenue au manoir, $prenom. La porte du Hall s'est refermée derrière toi."
fi
