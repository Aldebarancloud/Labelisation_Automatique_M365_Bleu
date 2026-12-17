#!/usr/bin/env python3
"""
Génère depuis config/, tests/documents/attendus.json et la liste des tests ci-dessous :
  - docs/lab/03-configuration.md   (étiquettes, type sensible, stratégies d'étiquetage automatique, conditions Office)
  - docs/lab/06-recette.md         (cahier de recette et matrice des résultats attendus)
  - docs/recette/Recette_Labellisation_Automatique.xlsx (fiche à remplir ; nécessite openpyxl)
  - docs/pas-a-pas/*.md            (depuis docs/pas-a-pas/pas-a-pas.json)

    python3 docs/build_docs.py
"""
import json
import pathlib
import re
import unicodedata
import xml.etree.ElementTree as ET

ROOT = pathlib.Path(__file__).resolve().parent.parent
CONFIG = ROOT / "config"
LAB = ROOT / "docs" / "lab"
STEPS = ROOT / "docs" / "pas-a-pas"
NS = {"m": "http://schemas.microsoft.com/office/2011/mce"}

# ---------------------------------------------------------------- tests de recette
# (id, bloc, profils, test, étapes, résultat attendu, preuve à capturer)
TESTS = [
    ("T01", "Préparation", "tous", "Contrôle du tenant",
     "./scripts/Test-AutoLabelTenant.ps1 -Auth Existing -OrganizationDomain <domaine> -SharePointSiteUrl <site du lab automatique>",
     "Aucune ligne en Échec : cmdlets d'étiquetage automatique disponibles (licence), audit activé, types intégrés présents, étiquettes activées pour SharePoint et OneDrive, segment GRP-ALB-Pilote distinct de GRP-LBL-Pilote (aucun compte commun).",
     "Sortie du script."),
    ("T02", "Préparation", "tous", "Types sensibles des projets",
     "Après le déploiement : Get-DlpSensitiveInformationType 'LAB - Projet*' ; portail Purview > Classification des données > Types d'informations sensibles > LAB - Projet Pégase > Tester, avec Strategie-projet-Pegase.docx ; LAB - Projet Delta avec Compte-rendu-projet-Delta.docx puis Note-de-service.docx.",
     "Quatre types présents ; Pégase et Delta trouvés en confiance élevée dans leurs documents ; le « delta » de la note de service seulement en confiance moyenne, donc ignoré par les règles (confiance 85 exigée).",
     "Capture des résultats de test dans le portail."),
    ("T03", "Préparation", "tous", "Segment et stratégies créés",
     "./scripts/Get-AutoLabelInventory.ps1 -Auth Existing -OutputPath ./preuves",
     "POL-LBL-PiloteAuto publie 12 étiquettes (8 en marquage-seul) à GRP-ALB-Pilote ; POL-LBL-Pilote du lab manuel inchangée ; quatre stratégies POL-ALB-* en TestWithoutNotifications, seize règles (douze sans site SharePoint) ; ordre des étiquettes OK.",
     "Fichiers inventaire-* du dossier preuves/."),
    ("T04", "Office", "tous", "Conditions d'étiquetage Office configurées",
     "Portail : configurer C2 > Détection automatique, C3 > Détection automatique et C3 > Restreint selon 03-configuration.md ; relancer l'inventaire.",
     "Lignes « Conditions Office » à Présent (C3 > Restreint Ignoré en marquage-seul).",
     "Capture de la page Étiquetage automatique d'une étiquette ; inventaire."),
    ("T05", "Office", "tous", "Projet Delta et données personnelles (C2)",
     "Compte A : ouvrir des copies de Compte-rendu-projet-Delta.docx et de Fiche-client.docx dans Word, modifier, enregistrer.",
     "C2 - Confidentiel > Détection automatique appliquée, notification affichée ; en-tête et pied de page C2.",
     "Capture de la notification et des marquages."),
    ("T06", "Office", "tous", "Projet Saturne dans PowerPoint, fichier de masse dans Excel (C3)",
     "Ouvrir des copies de Comite-projet-Saturne.pptx et Export-RH.xlsx, modifier, enregistrer.",
     "C3 - Très confidentiel > Détection automatique appliquée aux deux fichiers ; en-tête et filigrane C3.",
     "Capture de chaque application."),
    ("T07", "Office", "tous", "Projet Pégase : le plus haut niveau",
     "Ouvrir une copie de Strategie-projet-Pegase.docx, modifier, enregistrer ; essayer d'imprimer et de copier un paragraphe ; envoyer le document à B puis à C.",
     "C3 - Très confidentiel > Restreint (liste fermée) appliquée automatiquement ; impression et copie impossibles ; envoyé à C (hors liste), le document ne s'ouvre pas. En marquage-seul : C3 > Détection automatique.",
     "Capture de l'étiquette et de l'impression refusée."),
    ("T08", "Office", "tous", "Étiquette par défaut remplacée, choix manuel respecté",
     "Nouveau document (C1 par défaut) : saisir « Point sur le projet Saturne ». Puis nouveau document : choisir soi-même C0 - Public, saisir la même phrase.",
     "Premier document : C1 remplacée par C3 > Détection automatique. Second : C0 conservée (un choix manuel n'est jamais remplacé).",
     "Captures de la barre de titre."),
    ("T09", "Office", "tous", "Projet Doliprane et faux positif",
     "Ouvrir des copies de Note-projet-Doliprane.docx et Note-de-service.docx, modifier, enregistrer.",
     "Aucun changement : Doliprane relève de C1, déjà l'étiquette par défaut ; « delta » sans contexte ne déclenche rien.",
     "Capture de la barre de titre."),
    ("T10", "Office", "tous", "Outlook",
     "Outlook, compte A : nouveau message avec « Point sur le projet Saturne » dans le corps (modèle M10).",
     "C3 > Détection automatique appliquée avant l'envoi.",
     "Capture du message."),
    ("T11", "Comparaison", "tous", "Même scénario dans le lab manuel",
     "Compte C (GRP-LBL-Pilote) : refaire T05, T07 et T10 avec les mêmes documents.",
     "Aucune étiquette automatique : C choisit lui-même (étiquetage obligatoire du lab manuel) ; « Détection automatique » et « Restreint » ne lui sont pas proposées.",
     "Captures côte à côte A / C."),
    ("T12", "Office", "tous", "Batterie automatisée côté client",
     "Poste Windows, compte A : powershell.exe -File .\\scripts\\Invoke-AutoLabelTestBattery.ps1 -InventoryPath <CSV>",
     "B01 à B13 OK (B12, le PDF, Ignoré).",
     "Rapport resultats-batterie.md."),
    ("T13", "Simulation", "tous", "Exchange en simulation",
     "Pendant la simulation : envoyer M1 à M9 (tests/documents/Courriels.md). Après la fin : portail > Stratégies d'étiquetage automatique > chaque stratégie > Éléments à examiner.",
     "M1 et M5 dans POL-ALB-C2-Delta ; M2 dans POL-ALB-C3-Pegase ; M3 et M4 dans POL-ALB-C3-Saturne ; M6 dans POL-ALB-C1-Doliprane ; ni M7, ni M8, ni M9.",
     "Capture des éléments à examiner de chaque stratégie."),
    ("T14", "Simulation", "tous", "OneDrive et SharePoint en simulation",
     "Avant ou pendant la simulation : déposer les documents d'essai dans le OneDrive de A et dans le site du lab ; relancer la simulation si nécessaire (Set-AutoLabelMode.ps1 -Mode Simulation).",
     "Correspondances conformes à la matrice ; pas la note de service.",
     "Capture des éléments à examiner."),
    ("T15", "Comparaison", "tous", "Hors segment",
     "Comptes C (lab manuel) et H : déposer Strategie-projet-Pegase.docx dans leur OneDrive ; envoyer M9 et M8.",
     "Aucune correspondance pour ces comptes : seul le segment GRP-ALB-Pilote est concerné.",
     "Capture des éléments à examiner (absence)."),
    ("T16", "Application", "tous", "Passage en application",
     "./scripts/Set-AutoLabelMode.ps1 -Mode Enable -Auth Existing -Apply (après examen de la simulation).",
     "Les quatre stratégies passent en Enable ; une stratégie jamais simulée est refusée.",
     "Sortie du script et inventaire."),
    ("T17", "Application", "tous", "Courriels étiquetés",
     "Renvoyer M1, M2 et M6 ; ouvrir les messages reçus avec B.",
     "M1 : C2 > Tous les collaborateurs (repli : Détection automatique) ; M2 : C3 > Restreint, transfert, impression et copie impossibles, illisible pour C dans la variante hors liste (repli : Détection automatique) ; M6 : C1 - Interne.",
     "Captures côté destinataire."),
    ("T18", "Application", "tous", "Fichiers étiquetés au repos",
     "Après application (prévoir plusieurs heures) : colonne Sensibilité de la bibliothèque OneDrive de A et du site du lab.",
     "Étiquettes conformes à la matrice : Pégase en C3 Restreint, Saturne et Export-RH en C3, Delta et données personnelles en C2, Doliprane en C1 ; note de service sans étiquette ; aucun marquage visuel ajouté par le service.",
     "Capture de la bibliothèque avec la colonne Sensibilité."),
    ("T19", "Application", "tous", "Priorité entre stratégies",
     "Export-RH.xlsx correspond aux stratégies C2 (données personnelles) et C3 (fichier de masse).",
     "Le fichier porte C3 > Détection automatique (l'étiquette la plus sensible l'emporte).",
     "Capture des propriétés du fichier."),
    ("T20", "Application", "tous", "Étiquette manuelle non remplacée par le service",
     "Avant application : étiqueter à la main une copie de Compte-rendu-projet-Delta.docx en C1 - Interne et la déposer dans OneDrive.",
     "Après application, le fichier reste en C1.",
     "Capture des propriétés du fichier."),
    ("T21", "Suivi", "tous", "Explorateur d'activités et audit",
     "Portail : Explorateur d'activités, activité Étiquette de sensibilité appliquée, comptes A, B et C ; ou Invoke-AutoLabelTestBattery.ps1 -AuditSince <heure>.",
     "Étiquetages automatiques pour A et B seulement ; pour C, des étiquetages manuels. B20 OK.",
     "Export ou capture de l'explorateur d'activités."),
    ("T22", "Fin de lab", "tous", "Retrait sans toucher au lab manuel",
     "./scripts/Remove-AutoLabeling.ps1 -Auth Existing -Apply -IncludeLabels",
     "Règles, stratégies POL-ALB-*, types sensibles, POL-LBL-PiloteAuto et sous-étiquettes du segment supprimés ; étiquettes communes « Conservé » tant que le lab manuel les publie ; POL-LBL-Pilote intacte.",
     "Sortie du script."),
]
PROFILE_TAGS = {"tous": "complet, marquage-seul", "complet": "complet"}
MODES = {"Recommend": "recommandée", "Automatic": "automatique"}


def load(path):
    return json.loads(pathlib.Path(path).read_text(encoding="utf-8"))


def labels_by_name():
    return {p.stem: load(p) for p in (CONFIG / "labels").glob("*.json")}


def label_title(labels, name):
    if not name:
        return "—"
    l = labels[name]
    return f"{labels[l['ParentId']]['DisplayName']} > {l['DisplayName']}" if l.get("ParentId") else l["DisplayName"]


def sit_text(items):
    return " **ou** ".join(f"{s.get('Name') or s.get('name')} ≥ {s.get('minCount')}" + (" (confiance élevée)" if s.get("minConfidence") == "85" or s.get("confidence") == "High" else "") for s in items)


def rule_conditions(r):
    out = []
    if r.get("ContentContainsSensitiveInformation"):
        out.append(sit_text(r["ContentContainsSensitiveInformation"]))
    if r.get("SubjectMatchesPatterns"):
        out.append("objet correspondant à " + ", ".join(f"`{x}`" for x in r["SubjectMatchesPatterns"]))
    return " ; ".join(out)


def read_package(path):
    # Fichier UTF-8 dans le dépôt, déclaré utf-16 pour l'envoi : on lit le texte sans la déclaration
    text = pathlib.Path(path).read_text(encoding="utf-8-sig")
    root = ET.fromstring(re.sub(r'^<\?xml[^>]*\?>', '', text.lstrip()))
    pack = root.find("m:RulePack", NS)
    v = pack.find("m:Version", NS).attrib
    name = pack.find("m:Details/m:LocalizedDetails/m:Name", NS).text
    ents = []
    for e in root.findall("m:Rules/m:Entity", NS):
        res = root.find(f"m:Rules/m:LocalizedStrings/m:Resource[@idRef='{e.attrib['id']}']", NS)
        pats = []
        for p in e.findall("m:Pattern", NS):
            ids = [x.attrib["idRef"] for x in p]
            pats.append((p.attrib["confidenceLevel"], ids))
        ents.append({"name": res.find("m:Name", NS).text, "desc": res.find("m:Description", NS).text, "patterns": pats,
                     "proximity": e.attrib["patternsProximity"], "recommended": e.attrib["recommendedConfidence"]})
    regex = {r.attrib["id"]: r.text for r in root.findall("m:Rules/m:Regex", NS)}
    kw = {k.attrib["id"]: [t.text for t in k.findall("m:Group/m:Term", NS)] for k in root.findall("m:Rules/m:Keyword", NS)}
    return {"name": name, "version": f"{v['major']}.{v['minor']}.{v['build']}.{v['revision']}", "entities": ents, "regex": regex, "keywords": kw}


# ---------------------------------------------------------------- 03 — configuration
def build_configuration():
    profiles = sorted((CONFIG / "profiles").glob("*.json"))
    labels = labels_by_name()
    full = load(CONFIG / "profiles" / "complet.json")
    out = ["# 03 — Configuration déployée", "",
           "> Page générée par `python3 docs/build_docs.py` depuis `config/`. Ne pas modifier à la main.", "",
           "## Profils", "", "| Profil | Étiquettes | Stratégies automatiques | Description |", "| --- | --- | --- | --- |"]
    for p in profiles:
        d = load(p)
        out.append(f"| `{d['name']}` | {len(d['labels'])} | {len(d.get('autoLabelPolicies', []))} | {d['description']} |")

    out += ["", "## Deux segments en parallèle", "",
            "| | Lab manuel | Lab automatique (ce dépôt) |", "| --- | --- | --- |",
            "| Groupe | `GRP-LBL-Pilote` | `GRP-ALB-Pilote` |",
            "| Stratégie de publication | `POL-LBL-Pilote` | `POL-LBL-PiloteAuto` |",
            "| Étiquettes publiées | les 9 étiquettes communes | les 9 communes + 3 sous-étiquettes du segment automatique |",
            "| Étiquetage automatique | aucun | Office et service, d'après le contenu |", "",
            "Les deux labs peuvent tourner en même temps : un même document traité par un compte de chaque groupe montre la "
            "différence. Aucun compte ne doit appartenir aux deux groupes (contrôlé par `Test-AutoLabelTenant.ps1`). Les conditions "
            "d'étiquetage Office sont portées par les sous-étiquettes du segment automatique, que le groupe du lab manuel ne voit pas.", "",
            "## Étiquettes", "",
            "Les étiquettes communes sont celles du lab [Labelisation_Manuelle_M365_Bleu](https://github.com/Aldebarancloud/Labelisation_Manuelle_M365_Bleu) : "
            "s'il est déjà déployé, le déploiement les trouve (« Existant ») et ne les modifie pas. Les trois sous-étiquettes du "
            "segment automatique sont propres à ce lab.", "",
            "| Nom technique | Affiché | Chiffrement | Profils |", "| --- | --- | --- | --- |"]
    for f in full["labels"]:
        name = pathlib.Path(f).stem
        l = labels[name]
        enc = "—"
        if l.get("EncryptionEnabled"):
            rights = l.get("EncryptionRightsDefinitions", "")
            who = "organisation" if "organizationDomain" in rights else (f"liste fermée : membres de `{rights.split('{{group:')[1].split('}}')[0]}`" if "{{group:" in rights else "liste")
            enc = f"modèle, {who}, sans expiration" if l.get("EncryptionProtectionType") == "Template" else "défini par l'utilisateur"
            if l.get("EncryptionProtectionType") == "Template" and "PRINT" not in l.get("EncryptionRightsDefinitions", ""):
                enc += " ; ni impression, ni copie, ni transfert"
        prof = ", ".join(load(p)["name"] for p in profiles if f in load(p)["labels"])
        out.append(f"| `{name}` | {label_title(labels, name)} | {enc} | {prof} |")
    pol = load(CONFIG / full["policy"])
    s = pol["Settings"]
    out += ["", f"`{pol['Name']}` publie ces étiquettes au seul groupe `{full['pilotGroup']['displayName']}`, avec **C1 - Interne par défaut** sur les documents, "
            f"l'étiquetage obligatoire (`mandatory` = {s['mandatory']}) et la justification des baisses de niveau. "
            "L'étiquette par défaut compte ici : quand l'étiquetage obligatoire et l'étiquetage automatique dans Office "
            "s'appliquent au même utilisateur, Office peut demander une étiquette avant que la condition automatique ne se "
            "déclenche ; une étiquette **par défaut** évite ce conflit, car l'étiquetage automatique peut la remplacer, "
            "alors qu'il ne remplace jamais une étiquette choisie à la main."]

    # Types sensibles
    out += ["", "## Projets sensibles et niveaux", "",
            "| Projet (nom de code) | Niveau | Étiquette appliquée (repli sans chiffrement) |", "| --- | --- | --- |",
            "| Pégase | le plus haut | C3 - Très confidentiel > Restreint : chiffré pour une **liste fermée** (membres de `GRP-ALB-Pilote`), un collègue hors liste ne peut pas ouvrir (repli : C3 > Détection automatique) |",
            "| Saturne | C3 | C3 - Très confidentiel > Détection automatique : marquage seul, sans chiffrement, comme C3 > Marquage uniquement |",
            "| Delta | C2 | service : C2 > Tous les collaborateurs, chiffré (C2 > Détection automatique) ; Office : C2 > Détection automatique |",
            "| Doliprane | C1 | C1 - Interne (service seulement : C1 est déjà l'étiquette par défaut dans Office) |", "",
            "Pourquoi pas C3 > Destinataires spécifiques pour Pégase : avec cette étiquette, c'est l'utilisateur qui choisit les "
            "destinataires au moment de l'étiqueter ; l'étiquetage automatique du service ne peut pas l'appliquer aux fichiers "
            "de OneDrive et SharePoint. C3 > Restreint fixe la liste à l'avance (un groupe) : même effet — seuls les membres "
            "de la liste ouvrent le document —, appliqué partout, dans Office comme par le service. Pour une vraie démonstration "
            "de « cercle des initiés », remplacez `GRP-ALB-Pilote` par un groupe dédié dans `config/labels/LBL-C3-Restreint.json`.", "",
            "Pourquoi « Détection automatique » et pas C3 > Marquage uniquement pour Saturne : même protection (marquage sans "
            "chiffrement), mais une sous-étiquette publiée au seul segment automatique, pour que les conditions d'Office ne "
            "touchent pas le lab manuel.", "",
            "## Types d'informations sensibles personnalisés", ""]
    for rel in full.get("sensitiveTypes", []):
        pk = read_package(CONFIG / rel)
        out += [f"Paquet de règles `{pk['name']}` (version {pk['version']}, fichier [`config/{rel}`](../../config/{rel})).", ""]
        for e in pk["entities"]:
            out += [f"**{e['name']}** — {e['desc']}", "", "| Confiance | Preuve exigée (à moins de " + e["proximity"] + " caractères) |", "| --- | --- |"]
            for conf, ids in e["patterns"]:
                parts = []
                for i in ids:
                    if i in pk["regex"]:
                        parts.append(f"expression `{pk['regex'][i]}`")
                    elif i in pk["keywords"]:
                        parts.append("un mot-clé parmi : " + ", ".join(f"« {k} »" for k in pk["keywords"][i]))
                out.append(f"| {conf}{' (recommandée)' if conf == e['recommended'] else ''} | {' + '.join(parts)} |")
            out.append("")
    out += ["Les autres types utilisés sont intégrés à Microsoft Purview : Credit Card Number, International Banking Account "
            "Number (IBAN), France Social Security Number (INSEE), France Passport Number. `Test-AutoLabelTenant.ps1` vérifie "
            "qu'ils existent sur le tenant."]

    # Stratégies automatiques
    out += ["", "## Stratégies d'étiquetage automatique (côté service)", "",
            "Créées **en simulation** (`TestWithoutNotifications`) : rien n'est étiqueté avant `Set-AutoLabelMode.ps1 -Mode Enable`. "
            "Une stratégie par niveau ; une stratégie applique une seule étiquette ; ses règles (une par charge de travail, plus "
            "l'objet des courriels) sont reliées par **ou**, et dans une règle les types listés sont aussi reliés par **ou**. "
            "Les types des projets exigent la confiance élevée (85 : nom de code **et** mot de contexte), pour que « delta » "
            "seul ne suffise pas.", "",
            "| Stratégie | Étiquette (repli) | Emplacements | Règles et conditions |", "| --- | --- | --- | --- |"]
    for rel in full["autoLabelPolicies"]:
        d = load(CONFIG / rel)
        locs = []
        if "ExchangeLocation" in d:
            locs.append("Exchange — courriels envoyés par les membres de `GRP-ALB-Pilote`")
        if "OneDriveLocation" in d:
            locs.append("OneDrive — comptes membres de `GRP-ALB-Pilote`")
        if "SharePointLocation" in d:
            locs.append("SharePoint — site du lab (`-SharePointSiteUrl`)")
        rules = "<br>".join(f"`{r['Name']}` ({r['Workload']}) : {rule_conditions(r)}" for r in d["Rules"])
        lab = label_title(labels, d["ApplySensitivityLabel"])
        if d.get("FallbackLabel"):
            lab += f" (repli : {label_title(labels, d['FallbackLabel'])})"
        out.append(f"| `{d['Name']}` | {lab} | {'<br>'.join(locs)} | {rules} |")
    out += ["", "L'**étiquette de repli** sert quand l'étiquette cible n'existe pas : profil `marquage-seul`, ou Azure Rights "
            "Management inactif (étiquettes chiffrées ignorées). Le service n'ajoute pas les marquages visuels (en-tête, pied de page, "
            "filigrane) aux documents qu'il étiquette, seulement aux courriels ; le chiffrement, lui, s'applique.", "",
            "Contraintes vérifiées avant toute écriture : étiquette non parente ; pour OneDrive et SharePoint, chiffrement "
            "par modèle sans expiration uniquement (« Destinataires spécifiques » est réservée à Exchange) ; portée Exchange "
            "et OneDrive restreinte au groupe pilote ; SharePoint limité à des sites nommés ; conditions propres à Exchange "
            "(objet, destinataires…) refusées ailleurs. Les règles « Objet » cherchent « projet » suivi du nom de code."]

    # Conditions Office
    client = load(CONFIG / full["clientAutoLabeling"])
    out += ["", "## Étiquetage automatique dans Office (côté client) — à configurer dans le portail", "",
            client["description"], "",
            "| Étiquette | Mode | Conditions (au moins une) | Message à l'utilisateur |", "| --- | --- | --- | --- |"]
    for c in client["conditions"]:
        conds = sit_text(c["sensitiveTypes"])
        out.append(f"| {label_title(labels, c['label'])} (`{c['label']}`) | {MODES[c['mode']]} | {conds} | {c['message']} |")
    out += ["", "Mode opératoire : [pas-à-pas P03](../pas-a-pas/P03-Configurer-l-etiquetage-automatique-dans-Office.md).", "",
            "## Groupe pilote", "",
            f"`{full['pilotGroup']['displayName']}` : {full['pilotGroup']['description']}. Créé vide s'il n'existe pas. Le groupe "
            f"du lab manuel (`{full['comparisonGroup']}`) n'est jamais modifié.", "",
            "---", "[← Prérequis](02-prerequis.md) · [Sommaire](README.md) · [Déploiement →](04-deploiement.md)", ""]
    (LAB / "03-configuration.md").write_text("\n".join(out), encoding="utf-8")


# ---------------------------------------------------------------- 06 — recette
def build_recette_md():
    labels = labels_by_name()
    att = load(ROOT / "tests" / "documents" / "attendus.json")
    out = ["# 06 — Recette", "",
           "> Page générée par `python3 docs/build_docs.py`. La même liste est disponible en fiche Excel à remplir : "
           "[`docs/recette/Recette_Labellisation_Automatique.xlsx`](../recette/Recette_Labellisation_Automatique.xlsx).", "",
           "Comptes : A et B dans `GRP-ALB-Pilote` (segment automatique), C dans `GRP-LBL-Pilote` (lab manuel, pour comparer), "
           "H hors pilote. Les tests de simulation (T13 à T15) se font **pendant** la simulation, qui peut durer jusqu'à "
           "12 heures ; les tests d'application (T17 à T20) peuvent demander plusieurs heures après T16. Chaque preuve est "
           "collée dans la fiche.", "",
           "## Matrice des résultats attendus", "",
           "Source : [`tests/documents/attendus.json`](../../tests/documents/attendus.json). Pour un compte du segment automatique, profil `complet` ; entre parenthèses, l'étiquette du profil `marquage-seul`. Pour un compte du lab manuel : aucune étiquette automatique.", "",
           "| Document | Contenu | Office (client) | Service | Stratégie |", "| --- | --- | --- | --- | --- |"]
    for d in att["documents"]:
        c = d["client"]
        cl = {"Aucune": "aucune", "NonApplicable": "non applicable (PDF)"}.get(c["mode"]) or f"{label_title(labels, c['etiquette'])} — {MODES[c['mode']]}" + (f" ({label_title(labels, c['repli'])})" if c.get("repli") and c["repli"] != c["etiquette"] else "")
        sv = d["service"]
        se = "aucune" if not sv["etiquette"] else label_title(labels, sv["etiquette"]) + (f" ({label_title(labels, sv['repli'])})" if sv["repli"] != sv["etiquette"] else "")
        out.append(f"| `{d['fichier']}` | {d['contenu']} | {cl} | {se} | {('`' + sv['strategie'] + '`') if sv['strategie'] else '—'} |")
    out += ["", "| Courriel | Contenu | Service | Stratégie |", "| --- | --- | --- | --- |"]
    for m in att["courriels"]:
        se = "aucune" if not m["etiquette"] else label_title(labels, m["etiquette"]) + (f" ({label_title(labels, m['repli'])})" if m["repli"] != m["etiquette"] else "")
        out.append(f"| {m['id']} | {m['contenu']} | {se} | {('`' + m['strategie'] + '`') if m['strategie'] else '—'} |")
    out += ["", "Modèles de courriels : [`tests/documents/Courriels.md`](../../tests/documents/Courriels.md).", "",
            "## Tests", "",
            "| ID | Bloc | Profils | Test | Étapes | Résultat attendu | Preuve |", "| --- | --- | --- | --- | --- | --- | --- |"]
    for t in TESTS:
        out.append("| " + " | ".join([t[0], t[1], PROFILE_TAGS[t[2]], t[3], t[4].replace("|", "/"), t[5], t[6]]) + " |")
    out += ["", "## Batterie automatisée (côté client)", "",
            "Les tests B01 à B13 laissent le client Purview Information Protection analyser chaque document d'essai "
            "(`Set-FileLabel -AutoLabel`) avec les conditions configurées sur les étiquettes, et comparent l'étiquette obtenue "
            "à la matrice ; B20 contrôle l'audit : [`scripts/Invoke-AutoLabelTestBattery.ps1`](../../scripts/Invoke-AutoLabelTestBattery.ps1). "
            "Mode opératoire : [pas-à-pas P09](../pas-a-pas/P09-Batterie-de-tests-automatisee.md). Elle se lance avec un compte du "
            "segment automatique ; l'étiquette attendue est celle du profil complet si elle est publiée, sinon l'étiquette de repli. "
            "L'étiquetage côté service ne se teste pas par script : il s'observe dans la simulation et l'explorateur d'activités.", "",
            "---", "[← Exercices](05-exercices.md) · [Sommaire](README.md) · [Exploitation et Bleu →](07-exploitation-et-bleu.md)", ""]
    (LAB / "06-recette.md").write_text("\n".join(out), encoding="utf-8")


def build_recette_xlsx():
    try:
        from openpyxl import Workbook
        from openpyxl.styles import Alignment, Font, PatternFill, Border, Side
        from openpyxl.worksheet.datavalidation import DataValidation
        from openpyxl.formatting.rule import CellIsRule
    except ImportError:
        print("openpyxl absent : fiche Excel non régénérée (pip install openpyxl)")
        return
    labels = labels_by_name()
    att = load(ROOT / "tests" / "documents" / "attendus.json")
    wb = Workbook()
    ws = wb.active
    ws.title = "Recette"
    head = ["ID", "Bloc", "Profils", "Test", "Étapes", "Résultat attendu", "Preuve à capturer",
            "Statut", "Date", "Testeur", "Résultat observé / correction", "Capture"]
    widths = [6, 13, 14, 30, 48, 48, 32, 13, 12, 14, 40, 40]
    ws.append(head)
    navy, thin = "1F3864", Side(style="thin", color="BFBFBF")

    def style_head(sheet, n):
        for i in range(1, n + 1):
            c = sheet.cell(1, i)
            c.font = Font(bold=True, color="FFFFFF")
            c.fill = PatternFill("solid", fgColor=navy)
            c.alignment = Alignment(vertical="center", wrap_text=True)

    for i, w in enumerate(widths, 1):
        ws.column_dimensions[ws.cell(1, i).column_letter].width = w
    style_head(ws, len(head))
    for t in TESTS:
        ws.append([t[0], t[1], PROFILE_TAGS[t[2]], t[3], t[4], t[5], t[6], "À faire", None, None, None, None])
    for row in ws.iter_rows(min_row=1, max_row=ws.max_row):
        for c in row:
            c.border = Border(top=thin, bottom=thin, left=thin, right=thin)
            if c.row > 1:
                c.alignment = Alignment(vertical="top", wrap_text=True)
    last = ws.max_row
    dv = DataValidation(type="list", formula1='"À faire,OK,KO,Non applicable,Bloqué"', allow_blank=True)
    ws.add_data_validation(dv)
    dv.add(f"H2:H{last}")
    for val, color in [("OK", "C6EFCE"), ("KO", "FFC7CE"), ("Bloqué", "FFEB9C"), ("Non applicable", "EDEDED")]:
        ws.conditional_formatting.add(f"H2:H{last}", CellIsRule(operator="equal", formula=[f'"{val}"'], fill=PatternFill("solid", fgColor=color)))
    for r in range(2, last + 1):
        ws.cell(r, 9).number_format = "dd/mm/yyyy"
    ws.freeze_panes = "E2"
    ws.page_setup.orientation = "landscape"
    ws.page_setup.paperSize = ws.PAPERSIZE_A4
    ws.page_setup.fitToWidth = 1
    ws.page_setup.fitToHeight = 0
    ws.sheet_properties.pageSetUpPr.fitToPage = True
    ws.print_title_rows = "1:1"
    ws.auto_filter.ref = f"A1:L{last}"

    m = wb.create_sheet("Matrice")
    mh = ["Élément", "Contenu", "Office (client)", "Service (complet)", "Service (marquage-seul)", "Stratégie", "Observé en simulation", "Observé en application"]
    m.append(mh)
    for d in att["documents"]:
        c = d["client"]; sv = d["service"]
        cl = {"Aucune": "aucune", "NonApplicable": "non applicable (PDF)"}.get(c["mode"]) or f"{label_title(labels, c['etiquette'])} — {MODES[c['mode']]}"
        m.append([d["fichier"], d["contenu"], cl, label_title(labels, sv["etiquette"]) if sv["etiquette"] else "aucune",
                  label_title(labels, sv["repli"]) if sv["repli"] else "aucune", sv["strategie"] or "—", None, None])
    for x in att["courriels"]:
        m.append([f"Courriel {x['id']}", x["contenu"], "voir T10", label_title(labels, x["etiquette"]) if x["etiquette"] else "aucune",
                  label_title(labels, x["repli"]) if x["repli"] else "aucune", x["strategie"] or "—", None, None])
    for i, w in enumerate([32, 34, 40, 40, 40, 28, 30, 30], 1):
        m.column_dimensions[m.cell(1, i).column_letter].width = w
    style_head(m, len(mh))
    for row in m.iter_rows(min_row=2, max_row=m.max_row):
        for c in row:
            c.alignment = Alignment(vertical="top", wrap_text=True)
            c.border = Border(top=thin, bottom=thin, left=thin, right=thin)
    m.freeze_panes = "B2"

    s = wb.create_sheet("Synthèse")
    s.column_dimensions["A"].width = 22
    s.column_dimensions["B"].width = 12
    s.append(["Statut", "Nombre"])
    style_head(s, 2)
    for v in ["OK", "KO", "Bloqué", "Non applicable", "À faire"]:
        s.append([v, f'=COUNTIF(Recette!H2:H{last},"{v}")'])
    s.append(["Total", f"=COUNTA(Recette!A2:A{last})"])
    s["A8"].font = Font(bold=True)

    p = wb.create_sheet("Contexte")
    p.column_dimensions["A"].width = 34
    p.column_dimensions["B"].width = 60
    for k in ["Tenant", "Cloud (Bleu / Global)", "Profil déployé", "Licence (E5, E5 Compliance…)", "Date de déploiement",
              "Début de la simulation", "Fin de la simulation", "Date de passage en application", "Site SharePoint du lab",
              "Compte pilote A", "Compte pilote B", "Compte hors pilote", "Version Microsoft 365 Apps",
              "Prise en charge des PDF activée (oui / non)", "Observations"]:
        p.append([k, None])
    for c in p["A"]:
        c.font = Font(bold=True)
    out = ROOT / "docs" / "recette" / "Recette_Labellisation_Automatique.xlsx"
    out.parent.mkdir(parents=True, exist_ok=True)
    wb.save(out)


# ---------------------------------------------------------------- pas-à-pas
def capture_ids(subject):
    n = 0
    out = []
    for e in subject["etapes"]:
        if e["capture"]:
            n += 1
            out.append(f"{subject['id']}-{n:02d}")
        else:
            out.append(None)
    return out


def slug(subject):
    t = unicodedata.normalize("NFKD", subject["titre"]).encode("ascii", "ignore").decode()
    return f"{subject['id']}-" + re.sub(r"[^A-Za-z0-9]+", "-", t).strip("-")


def build_steps_md():
    data = load(STEPS / "pas-a-pas.json")
    index = ["# Pas-à-pas par sujet", "",
             "> Pages générées par `python3 docs/build_docs.py` depuis `pas-a-pas.json`. Version Word : dossier "
             "[`word/`](word/) (`node docs/pas-a-pas/build_word.js`).", "",
             "Chaque sujet : objectif, comptes et documents d'essai ([`tests/documents`](../../tests/documents)), étapes avec "
             "résultat attendu et capture, plan de la vidéo d'usage. Les captures vont dans [`captures/`](captures/) "
             "(`P01-01.png`…), les vidéos dans [`videos/`](videos/) (`V01.mp4`…) : elles apparaissent ici dès qu'elles existent.", "",
             "Préparer les captures et vidéos sur le tenant : [session de capture](session-capture.md).", "",
             "| Sujet | Tests | Vidéo |", "| --- | --- | --- |"]
    for sj in data["sujets"]:
        name = slug(sj)
        vid = f"[{sj['video']['id']}](videos/{sj['video']['id']}.mp4)" if (STEPS / "videos" / f"{sj['video']['id']}.mp4").exists() else f"{sj['video']['id']} (à enregistrer)"
        index.append(f"| [{sj['id']} — {sj['titre']}]({name}.md) | {', '.join(sj['tests'])} | {vid} |")
        ids = capture_ids(sj)
        out = [f"# {sj['id']} — {sj['titre']}", "", f"**Objectif** : {sj['objectif']}", "",
               f"**Tests de recette** : {', '.join(sj['tests'])}  ", f"**Comptes** : {', '.join(sj['comptes'])}  ",
               f"**Documents d'essai** : {', '.join(sj['documents']) if sj['documents'] else 'aucun'}", "", "## Étapes", ""]
        for i, (e, cid) in enumerate(zip(sj["etapes"], ids), 1):
            out += [f"{i}. {e['action']}", "", f"    Résultat attendu : {e['attendu']}", ""]
            if cid:
                img = STEPS / "captures" / f"{cid}.png"
                out += [f"    ![{cid}](captures/{cid}.png)" if img.exists() else f"    _Capture {cid} à insérer_", ""]
        v = sj["video"]
        vfile = STEPS / "videos" / f"{v['id']}.mp4"
        out += ["## Vidéo d'usage", "",
                (f"[{v['id']}.mp4](videos/{v['id']}.mp4)" if vfile.exists() else f"{v['id']} — à enregistrer sur le tenant") + f", durée visée {v['duree']}. Plan :", ""]
        out += [f"{k}. {x}" for k, x in enumerate(v["plan"], 1)]
        out += ["", "## Points d'attention", ""] + [f"- {a}" for a in sj["attention"]]
        out += ["", "---", "[Sommaire des pas-à-pas](README.md) · [Dossier du lab](../lab/README.md)", ""]
        (STEPS / f"{name}.md").write_text("\n".join(out), encoding="utf-8")
    index += ["", "---", "[Dossier du lab](../lab/README.md)", ""]
    (STEPS / "README.md").write_text("\n".join(index), encoding="utf-8")


if __name__ == "__main__":
    build_configuration()
    build_recette_md()
    build_recette_xlsx()
    build_steps_md()
    print("Documentation générée.")
