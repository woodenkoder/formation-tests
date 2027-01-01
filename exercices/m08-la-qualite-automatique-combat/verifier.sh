# shellcheck shell=bash disable=SC2016
# Combat 08.4 du manoir : la qualité automatique (analyse des dépendances, secrets, Dependabot).
texte=$(cat .github/workflows/*.y*ml 2>/dev/null | grep -v '^\s*#' || true)
verifie "La CI analyse les dépendances (OWASP Dependency-Check ou équivalent)" \
  grep -qiE "dependency-check|dependency-review-action|osv-scanner|trivy|snyk" <<<"$texte"
verifie "L'analyse échoue sur une CVE de score 7 ou plus (failBuildOnCVSS=7 / fail-on-severity: high…)" \
  grep -qiE "(failBuildOnCVSS|failOnCVSS)[^0-9]{0,10}7([^0-9]|$)|fail-on-severity: *['\"]?(high|critical)|severity[^\n]*(HIGH|CRITICAL)" <<<"$texte"
verifie "gitleaks tourne dans la CI" grep -qi "gitleaks" <<<"$texte"
verifie "Aucune règle désactivée : pas de continue-on-error" bash -c \
  '! cat .github/workflows/*.y*ml 2>/dev/null | grep -qiE "continue-on-error: *true"'
# Les failles que Spring Boot 3.4.5 apporte (Tomcat, Jackson, Spring Framework) peuvent être acceptées, avec leur
# raison, dans .trivyignore ou dans une suppression de Dependency-Check : aucune version 3.x ne les corrige toutes.
# Celle de commons-text, non : elle se corrige en montant la dépendance. Les commentaires ne comptent pas.
commons_ignoree=$(python3 - <<'PY'
import os, re
motif = re.compile(r"CVE-2022-42889|commons-text", re.I)
fichiers = [f for f in os.listdir(".") if f.startswith(".trivyignore") and os.path.isfile(f)]
for racine, dossiers, noms in os.walk("."):
    dossiers[:] = [d for d in dossiers if d not in (".git", "target")]
    for nom in noms:
        chemin = os.path.join(racine, nom)
        if "suppress" in nom.lower() or (nom.endswith(".xml") and nom != "pom.xml"):
            fichiers.append(chemin)
for chemin in fichiers:
    try:
        texte = open(chemin, encoding="utf-8", errors="replace").read()
    except OSError:
        continue
    if chemin.endswith(".xml") or "<suppress" in texte:
        if "<suppress" not in texte:
            continue
        texte = re.sub(r"<!--.*?-->|<notes>.*?</notes>", "", texte, flags=re.S)
    else:
        texte = "\n".join(l.split("#", 1)[0] for l in texte.splitlines())
    if motif.search(texte):
        print(os.path.normpath(chemin).replace(os.sep, "/"))
        break
PY
)
if [ -n "$commons_ignoree" ]; then
  ko "La faille de commons-text ne s'ignore pas : retire-la de $commons_ignoree, et monte la dépendance"
else
  ok "La faille de commons-text n'est ignorée nulle part (.trivyignore, suppressions)"
fi
if [ -f .github/dependabot.yml ] && dep=$(yaml_json .github/dependabot.yml 2>/dev/null); then
  for eco in maven github-actions; do
    verifie "Dependabot met à jour $eco une fois par semaine" jq_vrai "$dep" \
      "[.updates[]? | select(.\"package-ecosystem\" == \"$eco\" and .schedule.interval == \"weekly\")] | length > 0"
  done
else
  ko "Ajoute .github/dependabot.yml (maven et github-actions, chaque semaine)"
fi
version=$(mvn -B -q dependency:list -DincludeArtifactIds=commons-text -DoutputFile=/tmp/manoir-deps.txt >/dev/null 2>&1 \
  && grep -oE "commons-text:jar:[0-9.]+" /tmp/manoir-deps.txt | cut -d: -f3 | head -1)
verifie "La dépendance vulnérable est mise à jour (commons-text ${version:-introuvable}, 1.10.0 au moins)" \
  python3 -c "import sys; v=tuple(int(x) for x in '${version:-0}'.split('.')); sys.exit(0 if v >= (1, 10, 0) else 1)"
verifie "Le projet compile toujours (mvn package)" mvn -B -q -DskipTests package
