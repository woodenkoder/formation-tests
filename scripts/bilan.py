"""Le bilan d'un combat, mis en scène : le monstre de la salle, ses points de vie, chaque vérification en clair.

Écrit dans le log et dans le résumé du run GitHub ($GITHUB_STEP_SUMMARY), que l'élève voit en premier.
  python3 bilan.py <manifest.json> --java <rapports surefire TEST-*.xml>…
  python3 bilan.py <manifest.json> --lignes <fichier de lignes « ok|ko<TAB>message »>
"""
import json
import os
import re
import sys
import xml.etree.ElementTree as ET

ICI = os.path.dirname(os.path.abspath(__file__))


# Les identifiants Java n'ont pas d'accents : on les remet pour l'affichage.
ACCENTS = {'a': 'à', 'accepte': 'accepté', 'acces': 'accès', 'activees': 'activées', 'actives': 'activés', 'ada': 'Ada', 'annule': 'annulé', 'annulee': 'annulée', 'api': 'API', 'appele': 'appelé', 'appliquees': 'appliquées', 'apres': 'après', 'arreter': 'arrêter', 'attrape': 'attrape', 'autorisee': 'autorisée', 'autowired': '@Autowired', 'bcrypt': 'BCrypt', 'calculee': 'calculée', 'caracteres': 'caractères', 'ci': 'CI', 'cle': 'clé', 'configuree': 'configurée', 'connecte': 'connecté', 'credit': 'crédit', 'credite': 'crédité', 'creee': 'créée', 'creer': 'créer', 'creux': 'creux', 'debit': 'débit', 'decrit': 'décrit', 'delai': 'délai', 'demandee': 'demandée', 'demarre': 'démarre', 'demarrer': 'démarrer', 'depasser': 'dépasser', 'dependance': 'dépendance', 'dependances': 'dépendances', 'depreciee': 'dépréciée', 'dernieres': 'dernières', 'desactive': 'désactivé', 'detourne': 'détourné', 'differentes': 'différentes', 'documentees': 'documentées', 'donnee': 'donnée', 'echec': 'échec', 'echecs': 'échecs', 'echoue': 'échoue', 'email': 'e-mail', 'enregistre': 'enregistré', 'enregistree': 'enregistrée', 'envoyer': 'envoyer', 'etat': 'état', 'etre': 'être', 'evenement': 'événement', 'exigees': 'exigées', 'expediee': 'expédiée', 'expose': 'exposé', 'failsafe': 'Failsafe', 'faq': 'FAQ', 'fidele': 'fidèle', 'fidelite': 'fidélité', 'fixe': 'fixe', 'flyway': 'Flyway', 'francais': 'français', 'ht': 'HT', 'identite': 'identité', 'ignore': 'ignoré', 'immediate': 'immédiate', 'inattendue': 'inattendue', 'indexees': 'indexées', 'installes': 'installés', 'integration': 'intégration', 'journee': 'journée', 'json': 'JSON', 'jwt': 'JWT', 'limitee': 'limitée', 'linus': 'Linus', 'livree': 'livrée', 'marquee': 'marquée', 'meme': 'même', 'metrique': 'métrique', 'modele': 'modèle', 'modifie': 'modifié', 'openapi': 'OpenAPI', 'parametre': 'paramètre', 'payee': 'payée', 'personnelle': 'personnelle', 'pieges': 'pièges', 'plafonnee': 'plafonnée', 'pourcent': '%', 'preparer': 'préparer', 'procedures': 'procédures', 'publie': 'publié', 'quantite': 'quantité', 'quatrieme': 'quatrième', 'recoit': 'reçoit', 'recu': 'reçu', 'reference': 'référence', 'refuse': 'refusé', 'refusee': 'refusée', 'refusees': 'refusées', 'regroupee': 'regroupée', 'renvoie': 'renvoie', 'repond': 'répond', 'reponse': 'réponse', 'reponses': 'réponses', 'requete': 'requête', 'requetes': 'requêtes', 'resume': 'résumé', 'retrait': 'retrait', 'reussi': 'réussi', 'reveler': 'révéler', 'scenarios': 'scénarios', 'sha256': 'SHA-256', 'signe': 'signé', 'spring': 'Spring', 'structure': 'structuré', 'systeme': 'système', 'teste': 'teste', 'triees': 'triées', 'ttc': 'TTC', 'unitaires': 'unitaires', 'url': 'URL', 'utilise': 'utilise', 'v1': 'V1', 'v2': 'V2', 'validee': 'validée', 'verifiee': 'vérifiée'}

# Nos tests cachés dont le libellé ne se déduit pas du nom, mot à mot (verbe ou participe, ponctuation, noms de
# classes ou d'en-têtes) : écrits à la main.
LIBELLES = {
    'achat_feature_decrit_deux_scenarios_en_francais': 'Le fichier achat.feature décrit deux scénarios en français',
    'appel_interne_un_compte_introuvable_annule_tout': 'Appel interne : un compte introuvable annule tout',
    'apres_10_echecs_le_transporteur_n_est_plus_appele': "Après 10 échecs, le transporteur n'est plus appelé",
    'aucun_secret_en_clair_dans_src_main': 'Aucun secret en clair dans src/main',
    'commande_repository_it_demarre_postgres_17_et_teste_le_doublon': 'CommandeRepositoryIT démarre PostgreSQL 17 et teste le doublon',
    'commande_service_a_au_moins_trois_tests_unitaires_sans_spring': 'CommandeService a au moins trois tests unitaires sans Spring',
    'commande_service_porte_la_logique': 'CommandeService porte la logique',
    'creer_renvoie_201_et_location_vers_le_produit': 'Créer renvoie 201 et Location vers le produit',
    'deux_reponses_illisibles_le_repli_jamais_une_erreur_500': 'Deux réponses illisibles : le repli, jamais une erreur 500',
    'en_prod_la_lanterne_demarre_quand_tout_est_fourni': 'En prod, la Lanterne démarre quand tout est fourni',
    'en_prod_la_lanterne_refuse_de_demarrer_sans_configuration_de_paiement': 'En prod, la Lanterne refuse de démarrer sans configuration de paiement',
    'env_est_ignore_et_env_example_liste_toutes_les_variables': '.env est ignoré, et .env.example liste toutes les variables',
    'exception_verifiee_le_plafond_annule_tout': 'Exception vérifiée : le plafond annule tout',
    'l_etat_du_circuit_est_expose_par_actuator_health': "L'état du circuit est exposé par Actuator (health)",
    'la_21e_requete_immediate_d_une_cle_recoit_429_avec_retry_after': "La 21e requête immédiate d'une clé reçoit 429 avec Retry-After",
    'le_jwt_est_signe_hs256_avec_lanterne_jwt_secret_et_expire_en_15_minutes': 'Le JWT est signé en HS256 avec lanterne.jwt.secret et expire en 15 minutes',
    'le_meme_evenement_recu_deux_fois_ne_credite_qu_une_fois': "Le même événement reçu deux fois ne crédite qu'une fois",
    'le_paiement_n_expose_que_son_service_et_ses_dto': "Le paiement n'expose que son service et ses DTO",
    'le_transporteur_repond_le_vrai_delai_est_annonce': 'Le transporteur répond : le vrai délai est annoncé',
    'le_transporteur_revenu_le_circuit_se_referme': 'Le transporteur revenu, le circuit se referme',
    'les_commandes_passent_par_paiement_service': 'Les commandes passent par PaiementService',
    'les_liens_vers_des_domaines_inconnus_sont_filtres': 'Les liens vers des domaines inconnus sont filtrés',
    'modifier_avec_put': 'Modifier avec PUT',
    'open_in_view_est_desactive': 'Open-in-view est désactivé',
    'sans_cle_de_paiement_la_lanterne_refuse_de_demarrer': 'Sans clé de paiement, la Lanterne refuse de démarrer',
    'sans_connexion_pas_d_assistant': "Sans connexion, pas d'assistant",
    'sunset_au_format_date_http': 'Sunset au format de date HTTP',
    'transporteur_en_panne_repli_et_avertissement_dans_les_logs': 'Transporteur en panne : repli et avertissement dans les logs',
    'transporteur_lent_repli_en_moins_de_3_secondes': 'Transporteur lent : repli en moins de 3 secondes',
    'un_compte_en_sha256_se_connecte_et_passe_en_bcrypt': 'Un compte en SHA-256 se connecte et passe en BCrypt',
    'un_json_invalide_selon_bean_validation_est_refuse': 'Un JSON invalide selon Bean Validation est refusé',
    'un_jwt_modifie_expire_ou_sans_signature_est_refuse': 'Un JWT modifié, expiré ou sans signature est refusé',
    'un_produit_absent_renvoie_404_en_lecture_modification_et_suppression': 'Un produit absent renvoie 404 en lecture, modification et suppression',
    'un_virement_reussi_enregistre_le_debit_et_le_credit': 'Un virement réussi enregistre le débit et le crédit',
    'une_commande_absente_renvoie_404_problem_json': 'Une commande absente renvoie 404 en problem+json',
    'une_commande_validee_credite_les_points_une_fois': 'Une commande validée crédite les points une fois',
    'une_donnee_invalide_renvoie_400_problem_json': 'Une donnée invalide renvoie 400 en problem+json',
    'une_origine_non_autorisee_ne_recoit_pas_d_access_control_allow_origin': "Une origine non autorisée ne reçoit pas d'Access-Control-Allow-Origin",
    'une_question_hors_sujet_je_ne_sais_pas_sans_appeler_le_modele': 'Une question hors sujet : « je ne sais pas », sans appeler le modèle',
    'une_reponse_illisible_puis_correcte_un_seul_nouvel_essai': 'Une réponse illisible puis correcte : un seul nouvel essai',
}



def lisible(nom):
    """apres_10_echecs_le_transporteur_n_est_plus_appele → « Après 10 échecs le transporteur n'est plus appelé »."""
    nom = re.sub(r"\(.*\)$", "", nom)
    if nom in LIBELLES:
        return LIBELLES[nom]
    texte = " ".join(ACCENTS.get(mot, mot) for mot in nom.split("_") if mot).strip()
    for mot in ("n", "l", "d", "qu", "s", "j", "c"):
        texte = re.sub(rf"\b{mot} (?=[aeiouhéèêàâîôûyAEIOUHÉ])", f"{mot}'", texte)
    # « a » devient « à » mot à mot : après « n' », c'est le verbe (« n'a pas changé »).
    texte = texte.replace("n'à ", "n'a ").replace("la lanterne", "la Lanterne")
    texte = re.sub(r"n'a pas change\b", "n'a pas changé", texte)
    return texte[:1].upper() + texte[1:]


def pourquoi(message):
    """Le message utile d'un échec : la description [entre crochets] des assertions, sinon la première ligne."""
    if not message:
        return ""
    entre_crochets = re.search(r"\[([^\]]{8,})\]", message)
    ligne = entre_crochets.group(1) if entre_crochets else message.strip().splitlines()[0]
    return ligne[:220]


def depuis_surefire(rapports):
    resultats = []
    for rapport in rapports:
        for cas in ET.parse(rapport).getroot().iter("testcase"):
            echec = cas.find("failure")
            if echec is None:
                echec = cas.find("error")
            if cas.find("skipped") is not None:
                resultats.append((False, lisible(cas.get("name", "")), "ignoré : un test du manoir ne s'ignore pas"))
            elif echec is not None:
                resultats.append((False, lisible(cas.get("name", "")), pourquoi(echec.get("message") or echec.text)))
            else:
                resultats.append((True, lisible(cas.get("name", "")), ""))
    return resultats


def depuis_lignes(fichier):
    resultats = []
    with open(fichier, encoding="utf-8") as f:
        for ligne in f:
            etat, _, message = ligne.rstrip("\n").partition("\t")
            resultats.append((etat == "ok", message, ""))
    return resultats


def main():
    manifest = json.load(open(sys.argv[1], encoding="utf-8"))
    mode, fichiers = sys.argv[2], sys.argv[3:]
    resultats = depuis_surefire(fichiers) if mode == "--java" else depuis_lignes(fichiers[0])
    salles = json.load(open(os.path.join(ICI, "salles.json"), encoding="utf-8"))
    salle = salles.get("m" + manifest.get("numero", "00.0").split(".")[0], {})
    monstre = salle.get("monstre", "Le monstre")
    e = "e" if salle.get("feminin") else ""  # L'Hydre est vaincue.
    total = len(resultats)
    coups = sum(1 for ok, _, _ in resultats if ok)
    restants = total - coups
    barre = "🟥" * restants + "⬛" * coups

    titre = f"⚔ Combat {manifest.get('numero', '')} · {manifest.get('titre', '')}"
    if total and restants == 0:
        verdict = f"☠ **{monstre} est vaincu{e}.** {coups}/{total} coups portés. Le résultat part au manoir."
    elif total:
        verdict = (f"🛡 **{monstre} résiste encore** : {restants} point(s) de vie sur {total}. "
                   "Lis les ✖ ci-dessous, corrige, puis pousse à nouveau.")
    else:
        verdict = f"🛡 **{monstre} n'a même pas été touché{e}** : aucun test du manoir n'a tourné (lis le log)."

    # Le log, pour qui le lit en entier.
    print()
    print(titre)
    print(f"{monstre} · PV {barre} ({restants}/{total})")
    for ok, message, raison in resultats:
        print(f"  {'✔' if ok else '✖'} {message}" + (f"\n      → {raison}" if raison else ""))
    print(verdict.replace("**", ""))

    # Le bilan pour le manoir (envoyé avec le résultat) : coups portés, total, au plus 5 vérifications ratées.
    sortie = os.environ.get("MANOIR_BILAN")
    if sortie and total:
        echecs = [message[:120] for ok, message, _ in resultats if not ok][:5]
        with open(sortie, "w", encoding="utf-8") as f:
            json.dump({"score": coups, "total": total, "echecs": echecs}, f, ensure_ascii=False)

    # Le résumé du run, en haut de la page.
    resume = os.environ.get("GITHUB_STEP_SUMMARY")
    if resume:
        with open(resume, "a", encoding="utf-8") as f:
            f.write(f"## {titre}\n\n**{salle.get('salle', '')}** · {monstre}  \n")
            f.write(f"Points de vie : {barre} {restants}/{total}\n\n{verdict}\n\n")
            if resultats:
                f.write("| | Vérification | Pourquoi |\n|---|---|---|\n")
                for ok, message, raison in resultats:
                    f.write(f"| {'✔' if ok else '✖'} | {message} | {raison.replace('|', '/')} |\n")
                f.write("\n")


if __name__ == "__main__":
    main()
