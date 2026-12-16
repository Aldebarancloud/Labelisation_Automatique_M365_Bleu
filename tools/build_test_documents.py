#!/usr/bin/env python3
"""
Génère les documents d'essai du lab d'étiquetage automatique (contenu fictif, SANS étiquette) dans tests/documents/ :
Word, Excel, PowerPoint et PDF, plus les modèles de courriels et la matrice des résultats attendus (attendus.json).

    python3 tools/build_test_documents.py      (nécessite python-docx, openpyxl, python-pptx, reportlab)

Les numéros sont FICTIFS mais calculés pour passer les contrôles des types d'informations sensibles :
clé de Luhn (cartes), clé modulo 97 (IBAN, numéro de sécurité sociale). Ils ne correspondent à aucune personne
ni à aucun compte connu. Ne les remplacez jamais par des données réelles.
"""
import json
import pathlib

from docx import Document
from docx.shared import Pt, RGBColor
from openpyxl import Workbook
from openpyxl.styles import Font, PatternFill
from pptx import Presentation
from pptx.util import Inches, Pt as PPt
from reportlab.lib.pagesizes import A4
from reportlab.pdfgen import canvas

OUT = pathlib.Path(__file__).resolve().parent.parent / "tests" / "documents"
BANNER = "Document fictif — lab de labellisation automatique. Données inventées, aucune donnée réelle."
PROJECT = "PRJ-ORIO-2027"


# ------------------------------------------------------------------ numéros fictifs valides
def luhn(prefix):
    """Complète un préfixe de 15 chiffres par sa clé de Luhn."""
    for c in "0123456789":
        digits = [int(x) for x in (prefix + c)][::-1]
        s = sum(d if i % 2 == 0 else (d * 2 - 9 if d * 2 > 9 else d * 2) for i, d in enumerate(digits))
        if s % 10 == 0:
            return prefix + c
    raise ValueError(prefix)


def iban_fr(bban):
    n = "".join(str(int(ch, 36)) for ch in bban + "FR00")
    return f"FR{98 - int(n) % 97:02d}{bban}"


def iban_display(iban):
    return " ".join(iban[i:i + 4] for i in range(0, len(iban), 4))


def insee(sex, yy, mm, dep, com, order):
    base = f"{sex}{yy:02d}{mm:02d}{dep}{com:03d}{order:03d}"
    return base, f"{97 - int(base) % 97:02d}"


CARD = luhn("497010123456789")                       # 4970 1012 3456 7893
CARD_TXT = " ".join(CARD[i:i + 4] for i in range(0, 16, 4))
IBAN = iban_display(iban_fr("30004008230001234567819"))
IBAN2 = iban_display(iban_fr("10107001750098765432156"))
NIR_BASE, NIR_KEY = insee(1, 84, 5, "75", 112, 345)
PASSPORT = "18AB12345"

# ------------------------------------------------------------------ Word
WORD = [
    ("Note-de-service.docx", "Note de service — fermeture du bâtiment le 26 décembre",
     ["Le bâtiment principal sera fermé le vendredi 26 décembre. Le télétravail est la règle ce jour-là.",
      "Les demandes d'accès exceptionnel sont à adresser à l'accueil (adresse fictive).",
      "Aucune donnée sensible : ce document ne doit recevoir aucune étiquette automatique."]),
    ("Fiche-client.docx", "Fiche client — Société Exemple Démo",
     ["Client : Société Exemple Démo (fictive). Interlocuteur : Mme Démo (fictive).",
      f"Coordonnées bancaires pour prélèvement — IBAN : {IBAN} — BIC : DEMOFRPPXXX (fictif).",
      f"Carte bancaire Visa enregistrée pour les frais de dossier : {CARD_TXT}, date d'expiration 12/28.",
      "Attendu : données bancaires (IBAN, carte) → C2 - Confidentiel recommandée dans Word, appliquée par la stratégie POL-ALB-C2-DonneesPerso."]),
    ("Dossier-salarie.docx", "Dossier salarié — fiche administrative",
     ["Nom : Salarié Fictif. Service : Exploitation.",
      f"Numéro de sécurité sociale : {NIR_BASE} {NIR_KEY}.",
      f"Numéro de passeport : {PASSPORT} (passeport français, fictif).",
      "Attendu : données personnelles → C2 - Confidentiel recommandée dans Word, appliquée par la stratégie POL-ALB-C2-DonneesPerso."]),
    ("Compte-rendu-projet-ORION.docx", f"Compte rendu — comité du projet {PROJECT}",
     [f"Projet sensible {PROJECT} (nom de code ORION) : point d'avancement du comité stratégique.",
      "Décisions : poursuite de l'étude de faisabilité, revue juridique au prochain comité.",
      "Attendu : code projet → C3 - Très confidentiel appliquée automatiquement dans Word et par POL-ALB-C3-Fichiers."]),
]


def word(name, title, paras):
    d = Document()
    st = d.styles["Normal"]; st.font.name = "Calibri"; st.font.size = Pt(11)
    p = d.add_paragraph(); r = p.add_run(BANNER); r.italic = True; r.font.size = Pt(9); r.font.color.rgb = RGBColor(0x80, 0x80, 0x80)
    d.add_heading(title, level=1)
    for t in paras:
        d.add_paragraph(t)
    d.core_properties.title = title
    d.core_properties.author = "Lab labellisation"
    d.save(OUT / name)


# ------------------------------------------------------------------ Excel : fichier de masse (12 numéros de sécurité sociale)
def excel():
    wb = Workbook(); ws = wb.active; ws.title = "Export RH"
    ws["A1"] = BANNER; ws["A1"].font = Font(italic=True, color="808080", size=9)
    ws["A2"] = "Export RH — numéros de sécurité sociale (INSEE) des salariés fictifs. Attendu : C3 - Très confidentiel (10 occurrences ou plus)."
    ws["A2"].font = Font(bold=True)
    ws.append([])
    ws.append(["Matricule", "Nom (fictif)", "Numéro de sécurité sociale", "Service"])
    for c in ws[4]:
        c.font = Font(bold=True, color="FFFFFF"); c.fill = PatternFill("solid", fgColor="1F3864")
    services = ["Exploitation", "Finances", "Achats", "Support"]
    for i in range(12):
        base, key = insee(1 + i % 2, 70 + i, 1 + i % 12, "75", 101 + i, 201 + i)
        ws.append([f"M{1001 + i}", f"Salarié Fictif {i + 1:02d}", f"{base}{key}", services[i % 4]])
    for col, w in zip("ABCD", (12, 22, 30, 16)):
        ws.column_dimensions[col].width = w
    wb.properties.title = "Export RH fictif"
    wb.save(OUT / "Export-RH.xlsx")


# ------------------------------------------------------------------ PowerPoint : code projet
def powerpoint():
    prs = Presentation(); prs.slide_width = Inches(13.333); prs.slide_height = Inches(7.5)
    s = prs.slides.add_slide(prs.slide_layouts[0])
    s.shapes.title.text = f"Comité stratégique — projet {PROJECT}"
    s.placeholders[1].text = BANNER + "\nAttendu : C3 - Très confidentiel (code projet sensible)"
    s = prs.slides.add_slide(prs.slide_layouts[1])
    s.shapes.title.text = "Calendrier (fictif)"
    tf = s.placeholders[1].text_frame
    tf.text = f"T1 : étude d'opportunité du projet {PROJECT}"
    for t in ("T2 : négociation", "T3 : annonce", "T4 : intégration"):
        tf.add_paragraph().text = t
    for shape in s.placeholders:
        for para in shape.text_frame.paragraphs:
            for run in para.runs:
                run.font.size = PPt(24)
    prs.core_properties.title = "Comité stratégique"
    prs.save(OUT / "Comite-strategique-ORION.pptx")


# ------------------------------------------------------------------ PDF : étiqueté par le service seulement
def pdf():
    c = canvas.Canvas(str(OUT / "Releve-bancaire.pdf"), pagesize=A4)
    c.setTitle("Relevé bancaire fictif"); c.setAuthor("Lab labellisation")
    y = 800
    for line, size in [(BANNER, 8), ("Relevé de compte — Société Exemple Démo (fictive)", 14),
                       (f"IBAN : {IBAN2}", 11), ("BIC : TESTFRPPXXX (fictif)", 11),
                       ("Attendu : C2 - Confidentiel par la stratégie POL-ALB-C2-DonneesPerso (OneDrive, SharePoint),", 9),
                       ("si la prise en charge des PDF est activée. L'étiquetage dans Office ne s'applique pas aux PDF.", 9)]:
        c.setFont("Helvetica", size); c.drawString(50, y, line); y -= size + 14
    c.save()


# ------------------------------------------------------------------ courriels et attendus
MAILS = f"""# Modèles de courriels (tests Exchange et Outlook)

Contenu fictif. Copier-coller dans Outlook (bureau ou web). Comptes : **A** et **B** membres de `GRP-LBL-Pilote`,
**H** hors pilote. L'étiquetage automatique d'Exchange ne concerne que les courriels **envoyés ou reçus** pendant
que la stratégie tourne (en simulation ou en application), jamais ceux déjà présents dans les boîtes.

## M1 — Données bancaires dans le corps (stratégie POL-ALB-C2-DonneesPerso)

- De : A — À : B
- Objet : Coordonnées de prélèvement
- Corps : Bonjour, voici l'IBAN du client pour le prélèvement : {IBAN}. Cordialement.
- Étiquette : laisser Outlook proposer (recommandation C2 dans Outlook) ; si vous choisissez vous-même C1, la stratégie ne la remplace pas.
- Attendu (service) : C2 - Confidentiel > Tous les collaborateurs (repli : Marquage uniquement).

## M2 — Code projet dans l'objet (stratégie POL-ALB-C3-Messagerie, règle Objet)

- De : A — À : B
- Objet : Point d'étape {PROJECT}
- Corps : Bonjour, point d'étape jeudi 10 h. Merci.
- Attendu (service) : C3 - Très confidentiel > Destinataires spécifiques, Ne pas transférer (repli : Marquage uniquement).

## M3 — Fichier de masse en pièce jointe (stratégie POL-ALB-C3-Messagerie, règle Contenu)

- De : A — À : B
- Objet : Export RH du mois
- Pièce jointe : Export-RH.xlsx
- Attendu (service) : C3 (le message est étiqueté, pas la pièce jointe). La stratégie C2 correspond aussi : la plus sensible l'emporte.

## M4 — Rien de sensible

- De : A — À : B
- Objet : Planning de la recette
- Corps : Bonjour, la recette démarre lundi à 9 h.
- Attendu : aucune étiquette automatique ; l'étiquetage obligatoire demande à A de choisir une étiquette avant l'envoi.

## M5 — Hors périmètre

- De : H (hors pilote) — À : A
- Objet : Coordonnées de prélèvement
- Corps : identique à M1.
- Attendu : aucune étiquette (l'expéditeur n'est pas membre de GRP-LBL-Pilote).

## M6 — Recommandation dans Outlook (côté client)

- De : A, nouveau message dans Outlook pour Windows ou Outlook sur le web
- Corps : coller « Numéro de sécurité sociale : {NIR_BASE} {NIR_KEY} »
- Attendu : bandeau de recommandation C2 - Confidentiel > Marquage uniquement avant l'envoi.
"""

ATTENDUS = {
    "description": "Résultats attendus par document d'essai et par courriel. client = étiquetage dans Office (Set-FileLabel -AutoLabel pour la batterie) ; service = stratégies d'étiquetage automatique (profil complet ; entre parenthèses l'étiquette de repli du profil marquage-seul).",
    "documents": [
        {"fichier": "Note-de-service.docx", "contenu": "aucune donnée sensible",
         "client": {"mode": "Aucune", "etiquette": None}, "service": {"strategie": None, "etiquette": None, "repli": None}},
        {"fichier": "Fiche-client.docx", "contenu": "1 IBAN, 1 numéro de carte bancaire",
         "client": {"mode": "Recommend", "etiquette": "LBL-C2-Marquage"},
         "service": {"strategie": "POL-ALB-C2-DonneesPerso", "etiquette": "LBL-C2-Collaborateurs", "repli": "LBL-C2-Marquage"}},
        {"fichier": "Dossier-salarie.docx", "contenu": "1 numéro de sécurité sociale, 1 numéro de passeport",
         "client": {"mode": "Recommend", "etiquette": "LBL-C2-Marquage"},
         "service": {"strategie": "POL-ALB-C2-DonneesPerso", "etiquette": "LBL-C2-Collaborateurs", "repli": "LBL-C2-Marquage"}},
        {"fichier": "Compte-rendu-projet-ORION.docx", "contenu": f"code projet {PROJECT}",
         "client": {"mode": "Automatic", "etiquette": "LBL-C3-Marquage"},
         "service": {"strategie": "POL-ALB-C3-Fichiers", "etiquette": "LBL-C3-Marquage", "repli": "LBL-C3-Marquage"}},
        {"fichier": "Export-RH.xlsx", "contenu": "12 numéros de sécurité sociale",
         "client": {"mode": "Automatic", "etiquette": "LBL-C3-Marquage"},
         "service": {"strategie": "POL-ALB-C3-Fichiers", "etiquette": "LBL-C3-Marquage", "repli": "LBL-C3-Marquage"}},
        {"fichier": "Comite-strategique-ORION.pptx", "contenu": f"code projet {PROJECT}",
         "client": {"mode": "Automatic", "etiquette": "LBL-C3-Marquage"},
         "service": {"strategie": "POL-ALB-C3-Fichiers", "etiquette": "LBL-C3-Marquage", "repli": "LBL-C3-Marquage"}},
        {"fichier": "Releve-bancaire.pdf", "contenu": "1 IBAN (PDF)",
         "client": {"mode": "NonApplicable", "etiquette": None},
         "service": {"strategie": "POL-ALB-C2-DonneesPerso", "etiquette": "LBL-C2-Collaborateurs", "repli": "LBL-C2-Marquage"}},
    ],
    "courriels": [
        {"id": "M1", "contenu": "IBAN dans le corps", "strategie": "POL-ALB-C2-DonneesPerso", "etiquette": "LBL-C2-Collaborateurs", "repli": "LBL-C2-Marquage"},
        {"id": "M2", "contenu": "code projet dans l'objet", "strategie": "POL-ALB-C3-Messagerie", "etiquette": "LBL-C3-Specifique", "repli": "LBL-C3-Marquage"},
        {"id": "M3", "contenu": "Export-RH.xlsx en pièce jointe", "strategie": "POL-ALB-C3-Messagerie", "etiquette": "LBL-C3-Specifique", "repli": "LBL-C3-Marquage"},
        {"id": "M4", "contenu": "rien de sensible", "strategie": None, "etiquette": None, "repli": None},
        {"id": "M5", "contenu": "IBAN, expéditeur hors pilote", "strategie": None, "etiquette": None, "repli": None},
    ],
    "valeurs": {"carte": CARD_TXT, "iban": IBAN, "iban_pdf": IBAN2, "insee": f"{NIR_BASE} {NIR_KEY}", "passeport": PASSPORT, "code_projet": PROJECT},
}


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    for w in WORD:
        word(*w)
    excel()
    powerpoint()
    pdf()
    (OUT / "Courriels.md").write_text(MAILS, encoding="utf-8")
    (OUT / "attendus.json").write_text(json.dumps(ATTENDUS, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print("\n".join(sorted(p.name for p in OUT.iterdir())))
