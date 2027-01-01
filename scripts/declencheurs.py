"""Un workflow (en JSON, sur l'entrée standard) se lance-t-il sur cet événement ? Code de sortie 0 si oui.

    declencheurs.py push main        # sur un push vers la branche main
    declencheurs.py pull_request     # sur chaque pull request

Accepte les trois formes de « on: » : une chaîne (« on: push »), une liste (« on: [push, pull_request] ») et le
détail (« on: » puis « push: » avec « branches: [main] »). Un push sans filtre de branches vaut pour toutes, main
comprise.
"""
import fnmatch
import json
import sys


def motifs(valeur):
    if valeur is None:
        return None
    return [valeur] if isinstance(valeur, str) else [str(v) for v in valeur]


def branche_visee(branche, filtre):
    # Sur GitHub, « * » ne traverse pas les « / » et « ** » traverse tout : pour « main », fnmatch suffit.
    inclus = motifs(filtre.get("branches"))
    exclus = motifs(filtre.get("branches-ignore")) or []
    if inclus is not None and not any(fnmatch.fnmatchcase(branche, m) for m in inclus):
        return False
    return not any(fnmatch.fnmatchcase(branche, m) for m in exclus)


def se_lance(workflow, evenement, branche=None):
    on = workflow.get("on") if isinstance(workflow, dict) else None
    if isinstance(on, str):
        return on == evenement
    if isinstance(on, list):
        return evenement in on
    if not isinstance(on, dict) or evenement not in on:
        return False
    filtre = on[evenement] or {}
    return branche is None or branche_visee(branche, filtre)


if __name__ == "__main__":
    evenement = sys.argv[1]
    branche = sys.argv[2] if len(sys.argv) > 2 else None
    sys.exit(0 if se_lance(json.load(sys.stdin), evenement, branche) else 1)
