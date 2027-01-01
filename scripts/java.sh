#!/usr/bin/env bash
# Lance les tests cachés d'une épreuve Java dans la Lanterne de l'élève (dossier « eleve »), avec le Maven de la
# machine GitHub (jamais le mvnw de l'élève), puis vérifie dans les rapports que NOS tests ont vraiment tourné.
set -euo pipefail

id="$1"
manoir="$(cd "$(dirname "$0")/.." && pwd)"
exercice="$manoir/exercices/$id"
manifest="$exercice/manifest.json"
[ -f "$manifest" ] || { echo "::error::Épreuve inconnue : $id"; exit 1; }

classes=$(jq -r '.classes | join(",")' "$manifest")
minimum=$(jq -r '.minimumTests' "$manifest")

cd eleve
[ -f pom.xml ] || { echo "::error::Pas de pom.xml à la racine de ta Lanterne."; exit 1; }
# Nos tests remplacent tout fichier du même nom (le dossier des tests peut ne pas exister : Git ignore les dossiers vides).
mkdir -p src/test/java
cp -R "$exercice/tests/." src/test/java/
rm -rf target/surefire-reports

status=0
journal=$(mktemp)
mvn -B -ntp test \
  -Dtest="$classes" \
  -Dsurefire.failIfNoSpecifiedTests=true \
  -DskipTests=false -Dmaven.test.skip=false -DfailIfNoTests=true 2>&1 | tee "$journal" || status=$?

# Nos tests n'ont pas tourné (souvent : ils ne compilent pas). Au lieu d'un log muet, un ✖ qui dit pourquoi, dans le
# bilan du run et dans le manoir : une dépendance ou une classe de la consigne qui manque, ou le code de l'élève.
sans_rapport() {
  local lignes erreur fichier message nos_tests rel a_nous=non
  lignes=$(mktemp)
  nos_tests=$(cd "$exercice/tests" && find . -type f -name '*.java' | sed 's#^\./##')
  # « [ERROR] /…/Fichier.java:[9,35] package io.github.resilience4j.circuitbreaker does not exist »
  erreur=$(grep -m1 -E '^\[ERROR\] .*\.java:\[[0-9]+,[0-9]+\] ' "$journal" || true)
  if [ -n "$erreur" ]; then
    fichier=$(sed -E 's/^\[ERROR\] (.*\.java):\[.*/\1/' <<<"$erreur")
    fichier=${fichier//\\//}
    message=$(sed -E 's/^\[ERROR\] .*\.java:\[[0-9]+,[0-9]+\] //' <<<"$erreur")
    echo "Erreurs de compilation :"
    grep -E '^\[ERROR\] .*\.java:\[[0-9]+,[0-9]+\] ' "$journal" | head -10
    while IFS= read -r rel; do
      if [ -n "$rel" ] && [[ "$fichier" == *"/$rel" ]]; then a_nous=oui; fi
    done <<<"$nos_tests"
    if [ "$a_nous" = oui ]; then
      # Le manoir garde 120 caractères : le message de Maven d'abord, le conseil ensuite.
      printf 'ko\t%s\n' "Nos tests ne compilent pas : $message. Vérifie ton pom.xml (dépendances de la consigne) et les noms de tes classes" >"$lignes"
    else
      printf 'ko\t%s\n' "Ton code ne compile pas : $message ($(basename "$fichier")). Corrige-le, puis pousse à nouveau" >"$lignes"
    fi
  else
    grep -m3 -E '^\[ERROR\] (Failed to execute goal|.*BUILD FAILURE)' "$journal" || true
    printf 'ko\t%s\n' "Nos tests ($1) n'ont pas tourné : lis l'erreur de Maven dans le log du run" >"$lignes"
  fi
  python3 "$manoir/scripts/bilan.py" "$manifest" --lignes "$lignes" || true
  echo "::error::Les tests du manoir ($1) n'ont pas tourné."
}

total=0
for classe in $(jq -r '.classes[]' "$manifest"); do
  rapport="target/surefire-reports/TEST-$classe.xml"
  if [ ! -f "$rapport" ]; then
    sans_rapport "$classe"
    exit 1
  fi
  ligne=$(grep -m1 -o '<testsuite [^>]*>' "$rapport")
  tests=$(sed -E 's/.* tests="([0-9]+)".*/\1/' <<<"$ligne")
  echecs=$(sed -E 's/.* failures="([0-9]+)".*/\1/' <<<"$ligne")
  erreurs=$(sed -E 's/.* errors="([0-9]+)".*/\1/' <<<"$ligne")
  ignores=$(sed -E 's/.* skipped="([0-9]+)".*/\1/' <<<"$ligne")
  echo "$classe : $tests tests, $echecs échecs, $erreurs erreurs, $ignores ignorés"
  if [ "$echecs" != 0 ] || [ "$erreurs" != 0 ] || [ "$ignores" != 0 ]; then status=1; fi
  total=$((total + tests))
done

python3 "$manoir/scripts/bilan.py" "$manifest" --java target/surefire-reports/TEST-*.xml || true

if [ "$total" -lt "$minimum" ]; then
  echo "::error::Seulement $total tests du manoir ont tourné (au moins $minimum attendus)."
  exit 1
fi
if [ "$status" != 0 ]; then
  echo "::error::Des tests du manoir échouent : lis les messages ci-dessus, corrige, puis pousse à nouveau."
  exit 1
fi
echo "Tous les tests du manoir passent."
