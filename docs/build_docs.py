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
     "./scripts/Test-AutoLabelTenant.ps1 -Auth Existing -OrganizationDomain <domaine> -SharePointSiteUrl <site du lab>",
     "Aucune ligne en Échec : cmdlets d'étiquetage automatique disponibles (licence), audit activé, types intégrés présents, étiquettes activées pour SharePoint et OneDrive.",
     "Sortie du script."),
    ("T02", "Préparation", "tous", "Type d'information sensible personnalisé",
     "Après le déploiement : Get-DlpSensitiveInformationType 'LAB - Code projet sensible' ; portail Purview > Classification des données > Types d'informations sensibles > LAB - Code projet sensible > Tester, avec Compte-rendu-projet-ORION.docx puis Note-de-service.docx.",
     "Le type existe ; le test trouve PRJ-ORIO-2027 (confiance élevée) dans le compte rendu et rien dans la note de service.",
     "Capture du résultat du test dans le portail."),
    ("T03", "Préparation", "tous", "Stratégies créées en simulation",
     "./scripts/Get-AutoLabelInventory.ps1 -Auth Existing -OutputPath ./preuves",
     "Trois stratégies POL-ALB-* en TestWithoutNotifications, sept règles RGL-ALB-* (cinq sans site SharePoint), portée : groupe pilote et site du lab ; type « LAB - Code projet sensible » présent.",
     "Fichiers inventaire-* du dossier preuves/."),
    ("T04", "Office", "tous", "Conditions d'étiquetage Office configurées",
     "Portail : configurer C2 > Marquage uniquement (recommandée) et C3 > Marquage uniquement (automatique) selon 03-configuration.md ; relancer l'inventaire.",
     "Lignes « Conditions Office » à Présent pour LBL-C2-Marquage et LBL-C3-Marquage.",
     "Capture de la page Étiquetage automatique d'une étiquette ; inventaire."),
    ("T05", "Office", "tous", "Recommandation dans Word",
     "Compte pilote A : ouvrir une copie de Fiche-client.docx dans Word (bureau), modifier une ligne.",
     "Bandeau « étiquette recommandée » C2 - Confidentiel > Marquage uniquement, avec Afficher le contenu sensible ; l'utilisateur accepte ou ignore.",
     "Capture du bandeau de recommandation."),
    ("T06", "Office", "tous", "Application automatique dans Word",
     "Ouvrir une copie de Compte-rendu-projet-ORION.docx, modifier, enregistrer.",
     "C3 - Très confidentiel > Marquage uniquement appliquée automatiquement, notification affichée ; en-tête et filigrane C3.",
     "Capture de la notification et des marquages."),
    ("T07", "Office", "tous", "L'étiquette par défaut (C1) est remplacée",
     "Nouveau document Word (C1 - Interne par défaut) : saisir « Point sur le projet PRJ-TEST-0001 ».",
     "C1 est remplacée par C3 - Très confidentiel > Marquage uniquement sans action de l'utilisateur.",
     "Capture de la barre de titre avant et après."),
    ("T08", "Office", "tous", "Une étiquette choisie à la main est respectée",
     "Nouveau document : choisir soi-même C0 - Public (justification), puis saisir un code projet.",
     "Aucun changement automatique : l'étiquette choisie par l'utilisateur n'est pas remplacée.",
     "Capture de la barre de titre."),
    ("T09", "Office", "tous", "Excel et PowerPoint",
     "Ouvrir des copies de Export-RH.xlsx et Comite-strategique-ORION.pptx, modifier, enregistrer.",
     "C3 - Très confidentiel > Marquage uniquement appliquée automatiquement aux deux fichiers.",
     "Capture de chaque application."),
    ("T10", "Office", "tous", "Outlook",
     "Outlook (bureau ou web), compte A : nouveau message, coller le numéro de sécurité sociale du modèle M6 ; puis un autre message avec PRJ-ORIO-2027 dans le corps.",
     "Recommandation C2 pour le premier message ; C3 automatique pour le second, avant l'envoi.",
     "Captures des deux messages."),
    ("T11", "Office", "tous", "Batterie automatisée côté client",
     "Poste Windows, compte A : powershell.exe -File .\\scripts\\Invoke-AutoLabelTestBattery.ps1 -InventoryPath <CSV>",
     "B01 à B11 OK (B10, le PDF, Ignoré).",
     "Rapport resultats-batterie.md."),
    ("T12", "Simulation", "tous", "Exchange en simulation",
     "Pendant la simulation : envoyer M1 à M5 (tests/documents/Courriels.md). Après la fin de la simulation : portail > Stratégies d'étiquetage automatique > chaque stratégie > Éléments à examiner.",
     "M1 dans POL-ALB-C2-DonneesPerso ; M2 et M3 dans POL-ALB-C3-Messagerie (M3 aussi dans la C2) ; ni M4 ni M5 ; aucun message réellement étiqueté.",
     "Capture des éléments à examiner de chaque stratégie."),
    ("T13", "Simulation", "tous", "OneDrive en simulation",
     "Avant ou pendant la simulation : déposer tous les documents d'essai dans le OneDrive du compte A ; relancer la simulation si nécessaire (Set-AutoLabelMode.ps1 -Mode Simulation).",
     "Fiche-client, Dossier-salarie, Releve-bancaire (si PDF activés) en C2 ; Compte-rendu, Export-RH, Comite-strategique en C3 ; pas la note de service.",
     "Capture des éléments à examiner."),
    ("T14", "Simulation", "tous", "SharePoint en simulation",
     "Déposer les documents d'essai dans le site du lab ; examiner la simulation.",
     "Mêmes correspondances que T13 ; aucun autre site concerné.",
     "Capture des éléments à examiner."),
    ("T15", "Portée", "tous", "Hors périmètre",
     "Compte hors pilote : envoyer M5, déposer Fiche-client.docx dans son OneDrive.",
     "Aucune correspondance dans la simulation pour ce compte.",
     "Capture des éléments à examiner (absence)."),
    ("T16", "Application", "tous", "Passage en application",
     "./scripts/Set-AutoLabelMode.ps1 -Mode Enable -Auth Existing -Apply (après examen de la simulation).",
     "Les trois stratégies passent en Enable ; une stratégie jamais simulée est refusée.",
     "Sortie du script et inventaire."),
    ("T17", "Application", "tous", "Courriels étiquetés",
     "Renvoyer M1 et M2 ; ouvrir les messages reçus avec B.",
     "M1 : C2 - Confidentiel > Tous les collaborateurs (repli : Marquage uniquement) ; M2 : C3 > Destinataires spécifiques, Transférer indisponible (repli : Marquage uniquement) ; marquages d'en-tête sur le message.",
     "Captures côté destinataire."),
    ("T18", "Application", "tous", "Fichiers étiquetés au repos",
     "Après application (prévoir plusieurs heures) : colonne Sensibilité de la bibliothèque OneDrive et du site du lab.",
     "Étiquettes conformes à la matrice ; la note de service reste sans étiquette ; aucun marquage visuel ajouté au contenu par le service.",
     "Capture de la bibliothèque avec la colonne Sensibilité."),
    ("T19", "Application", "tous", "Priorité entre stratégies",
     "Export-RH.xlsx correspond à la fois à la stratégie C2 et à la stratégie C3.",
     "Le fichier porte C3 - Très confidentiel (l'étiquette la plus sensible l'emporte).",
     "Capture des propriétés du fichier."),
    ("T20", "Application", "tous", "Étiquette manuelle non remplacée par le service",
     "Avant application : étiqueter à la main une copie de Fiche-client.docx en C1 - Interne et la déposer dans OneDrive.",
     "Après application, le fichier reste en C1 (une étiquette posée à la main n'est pas remplacée par défaut).",
     "Capture des propriétés du fichier."),
    ("T21", "Suivi", "tous", "Explorateur d'activités et audit",
     "Portail : Explorateur d'activités, activité Étiquette de sensibilité appliquée ; ou Invoke-AutoLabelTestBattery.ps1 -AuditSince <heure>.",
     "Événements des comptes pilotes, avec la méthode d'application automatique ; B20 OK.",
     "Export ou capture de l'explorateur d'activités."),
    ("T22", "Fin de lab", "tous", "Retrait",
     "./scripts/Remove-AutoLabeling.ps1 -Auth Existing -Apply (ajouter -IncludeLabels seulement si le lab manuel n'utilise plus les étiquettes).",
     "Règles, stratégies POL-ALB-* et type personnalisé supprimés (relancer si une suppression attend la fin d'une autre) ; les contenus gardent leurs étiquettes.",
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
    return " **ou** ".join(f"{s.get('Name') or s.get('name')} ≥ {s.get('minCount')}" for s in items)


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

    out += ["", "## Étiquettes et stratégie de publication", "",
            "Identiques au lab [Labelisation_Manuelle_M365_Bleu](https://github.com/Aldebarancloud/Labelisation_Manuelle_M365_Bleu) : "
            "même taxonomie, mêmes noms techniques, même stratégie `POL-LBL-Pilote`. Si le lab manuel est déjà déployé, le "
            "déploiement les trouve (« Existant ») et ne les modifie pas.", "",
            "| Nom technique | Affiché | Chiffrement | Profils |", "| --- | --- | --- | --- |"]
    for f in full["labels"]:
        name = pathlib.Path(f).stem
        l = labels[name]
        enc = "—"
        if l.get("EncryptionEnabled"):
            enc = "modèle, organisation, sans expiration" if l.get("EncryptionProtectionType") == "Template" else "défini par l'utilisateur"
        prof = ", ".join(load(p)["name"] for p in profiles if f in load(p)["labels"])
        out.append(f"| `{name}` | {label_title(labels, name)} | {enc} | {prof} |")
    pol = load(CONFIG / full["policy"])
    s = pol["Settings"]
    out += ["", f"`{pol['Name']}` publie ces étiquettes au seul groupe pilote, avec **C1 - Interne par défaut** sur les documents, "
            f"l'étiquetage obligatoire (`mandatory` = {s['mandatory']}) et la justification des baisses de niveau. "
            "L'étiquette par défaut compte ici : quand l'étiquetage obligatoire et l'étiquetage automatique dans Office "
            "s'appliquent au même utilisateur, Office peut demander une étiquette avant que la condition automatique ne se "
            "déclenche ; une étiquette **par défaut** évite ce conflit, car l'étiquetage automatique peut la remplacer, "
            "alors qu'il ne remplace jamais une étiquette choisie à la main."]

    # Types sensibles
    out += ["", "## Type d'information sensible personnalisé", ""]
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
            "Une stratégie applique une seule étiquette ; ses règles (une par charge de travail) sont reliées par **ou**, et "
            "dans une règle les types listés sont aussi reliés par **ou**.", "",
            "| Stratégie | Étiquette (repli) | Emplacements | Règles et conditions |", "| --- | --- | --- | --- |"]
    for rel in full["autoLabelPolicies"]:
        d = load(CONFIG / rel)
        locs = []
        if "ExchangeLocation" in d:
            locs.append("Exchange — courriels envoyés par les membres de `GRP-LBL-Pilote`")
        if "OneDriveLocation" in d:
            locs.append("OneDrive — comptes membres de `GRP-LBL-Pilote`")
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
            "(objet, destinataires…) refusées ailleurs."]

    # Conditions Office
    client = load(CONFIG / full["clientAutoLabeling"])
    out += ["", "## Étiquetage automatique dans Office (côté client) — à configurer dans le portail", "",
            client["description"], "",
            "| Étiquette | Mode | Conditions (au moins une) | Message à l'utilisateur |", "| --- | --- | --- | --- |"]
    for c in client["conditions"]:
        conds = " ; ".join(f"{s['name']} ≥ {s['minCount']}" for s in c["sensitiveTypes"])
        out.append(f"| {label_title(labels, c['label'])} (`{c['label']}`) | {MODES[c['mode']]} | {conds} | {c['message']} |")
    out += ["", "Mode opératoire : [pas-à-pas P03](../pas-a-pas/P03-Configurer-l-etiquetage-automatique-dans-Office.md).", "",
            "## Groupe pilote", "",
            f"`{full['pilotGroup']['displayName']}` : {full['pilotGroup']['description']}. Partagé avec le lab manuel ; créé vide "
            "s'il n'existe pas.", "",
            "---", "[← Prérequis](02-prerequis.md) · [Sommaire](README.md) · [Déploiement →](04-deploiement.md)", ""]
    (LAB / "03-configuration.md").write_text("\n".join(out), encoding="utf-8")


# ---------------------------------------------------------------- 06 — recette
def build_recette_md():
    labels = labels_by_name()
    att = load(ROOT / "tests" / "documents" / "attendus.json")
    out = ["# 06 — Recette", "",
           "> Page générée par `python3 docs/build_docs.py`. La même liste est disponible en fiche Excel à remplir : "
           "[`docs/recette/Recette_Labellisation_Automatique.xlsx`](../recette/Recette_Labellisation_Automatique.xlsx).", "",
           "Comptes : deux comptes pilotes (A, B), un compte hors pilote (H). Les tests de simulation (T12 à T15) se font "
           "**pendant** la simulation, qui peut durer jusqu'à 12 heures ; les tests d'application (T17 à T20) peuvent "
           "demander plusieurs heures après T16. Chaque preuve est collée dans la fiche.", "",
           "## Matrice des résultats attendus", "",
           "Source : [`tests/documents/attendus.json`](../../tests/documents/attendus.json). Profil `complet` ; entre parenthèses, l'étiquette du profil `marquage-seul`.", "",
           "| Document | Contenu | Office (client) | Service | Stratégie |", "| --- | --- | --- | --- | --- |"]
    for d in att["documents"]:
        c = d["client"]
        cl = {"Aucune": "aucune", "NonApplicable": "non applicable (PDF)"}.get(c["mode"]) or f"{label_title(labels, c['etiquette'])} — {MODES[c['mode']]}"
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
            "Les tests B01 à B11 laissent le client Purview Information Protection analyser chaque document d'essai "
            "(`Set-FileLabel -AutoLabel`) avec les conditions configurées sur les étiquettes, et comparent l'étiquette obtenue "
            "à la matrice ; B20 contrôle l'audit : [`scripts/Invoke-AutoLabelTestBattery.ps1`](../../scripts/Invoke-AutoLabelTestBattery.ps1). "
            "Mode opératoire : [pas-à-pas P09](../pas-a-pas/P09-Batterie-de-tests-automatisee.md). Une recommandation peut ne pas "
            "être appliquée en ligne de commande : la batterie accepte alors l'absence d'étiquette, jamais une autre étiquette. "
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
