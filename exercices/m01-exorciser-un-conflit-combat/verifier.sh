# shellcheck shell=bash disable=SC2016
# Combat 01.3 du manoir : les deux branches sont fusionnées dans main, le conflit est résolu pour de bon.
# Le code jugé : main, une fois ta branche fusionnée. Avant la fusion (un push sur ta branche), le code que tu viens
# de pousser : main n'a pas encore ta résolution, et le tableau dirait le contraire de ta branche.
pousse=$(git rev-parse HEAD)
git checkout -q -f --detach origin/main
sujets=$(git log --format=%s origin/main)
verifie "« livraison gratuite dès 50 € » est fusionnée dans main" grep -q "livraison gratuite dès 50 €" <<<"$sujets"
verifie "« livraison gratuite pour les clients premium » est fusionnée dans main" \
  grep -q "livraison gratuite pour les clients premium" <<<"$sujets"
marqueurs="Aucun marqueur de conflit (<<<<<<<, >>>>>>>) dans le code"
if ! git merge-base --is-ancestor "$pousse" origin/main; then
  git checkout -q -f --detach "$pousse"
  echo "Ta branche n'est pas encore fusionnée dans main : le code jugé ci-dessous est celui que tu viens de pousser."
  # shellcheck disable=SC2034 # lu par tests_caches (scripts/outils.sh)
  TESTS_PREFIXE="Sur ta branche : "
  marqueurs="Sur ta branche : Aucun marqueur de conflit (<<<<<<<, >>>>>>>) dans le code"
fi
# Le code seulement : l'énoncé (exercices/, fichiers .md) montre un conflit en exemple, avec ses marqueurs.
verifie "$marqueurs" \
  bash -c '! git grep -qE "^(<<<<<<<|>>>>>>>)( |$)" HEAD -- . ":(exclude)exercices/" ":(exclude)*.md"'
tests_caches com.nocturne.lanterne.manoir.FraisPortManoirTest
