# shellcheck shell=bash disable=SC2016
# Combat 01.1 du manoir : CONTRIBUTING.md arrive sur main par une pull request, avec des commits propres.
CONV='^(feat|fix|docs|chore|refactor|test|style|ci|build|perf)(\([a-z0-9-]+\))?!?: .+'
main=origin/main
if ! git cat-file -e "$main:CONTRIBUTING.md" 2>/dev/null; then
  ko "CONTRIBUTING.md doit exister sur main (après la fusion de ta pull request)"
  return 0
fi
ok "CONTRIBUTING.md existe sur main"
contenu=$(git show "$main:CONTRIBUTING.md")
verifie "Il explique comment nommer les branches et les commits" \
  bash -c 'grep -qi "branche" <<<"$1" && grep -qi "commit" <<<"$1"' _ "$contenu"
fusion=$(git log "$main" --merges --first-parent --format='%H %s' | grep "feature/contribuer" | head -1 | cut -d' ' -f1)
ecrase=$(git log "$main" --first-parent --no-merges --format='%H %s' -- CONTRIBUTING.md | grep -E ' \(#[0-9]+\)$' | head -1 | cut -d' ' -f1)
# La PR est déjà fusionnée : « pousse à nouveau » ne relance rien, et renommer les commits obligerait à réécrire main.
# On juge la dernière PR fusionnée : une nouvelle PR, avec de nouveaux commits, remplace la précédente.
REFAIRE="Ta PR est déjà fusionnée : ne réécris pas main. Sur feature/contribuer, fais de nouveaux commits au bon format, pousse, puis ouvre et fusionne une nouvelle PR"
if [ -n "$fusion" ]; then
  ok "Arrivé sur main par une pull request fusionnée depuis feature/contribuer"
  commits=$(git log --no-merges --format=%s "$fusion^1..$fusion^2")
  nb=$(grep -c . <<<"$commits" || true)
  propres=$(grep -cE "$CONV" <<<"$commits" || true)
  if [ "$nb" -ge 2 ]; then
    ok "Au moins deux commits dans la pull request ($nb)"
  else
    ko "Au moins deux commits dans la pull request ($nb). $REFAIRE"
  fi
  if [ "$propres" = "$nb" ]; then
    ok "Tous ses commits suivent Conventional Commits ($propres sur $nb, par exemple « docs: … »)"
  else
    ko "Tous ses commits suivent Conventional Commits ($propres sur $nb, par exemple « docs: … »). $REFAIRE"
  fi
elif [ -n "$ecrase" ]; then
  ok "Arrivé sur main par une pull request (Squash and merge)"
  titre=$(git log -1 --format=%s "$ecrase" | sed -E 's/ \(#[0-9]+\)$//')
  if grep -qE "$CONV" <<<"$titre"; then
    ok "Le titre de la pull request suit Conventional Commits (« $titre »)"
  else
    ko "Le titre de la pull request suit Conventional Commits (« $titre »). $REFAIRE, avec un titre au bon format"
  fi
else
  ko "CONTRIBUTING.md doit arriver par une pull request fusionnée depuis feature/contribuer (Create a merge commit ou Squash and merge), pas par un push direct sur main"
fi
