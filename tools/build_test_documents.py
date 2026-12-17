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
# Les textes n'emploient le mot « projet » qu'à côté du nom de code visé, pour ne déclencher que le type attendu.
WORD = [
    ("Note-de-service.docx", "Note de service — fermeture du bâtiment le 26 décembre",
     ["Le bâtiment principal sera fermé le vendredi 26 décembre. Le télétravail est la règle ce jour-là.",
      "Le delta de stock constaté à l'inventaire sera régularisé en janvier.",
      "Aucune donnée sensible : le mot « delta » seul, sans contexte, ne suffit pas (confiance moyenne). Aucune étiquette automatique attendue."]),
    ("Fiche-client.docx", "Fiche client — Société Exemple Démo",
     ["Client : Société Exemple Démo (fictive). Interlocuteur : Mme Démo (fictive).",
      f"Coordonnées bancaires pour prélèvement — IBAN : {IBAN} — BIC : DEMOFRPPXXX (fictif).",
      f"Carte bancaire Visa enregistrée pour les frais de dossier : {CARD_TXT}, date d'expiration 12/28.",
      "Attendu : données bancaires → niveau C2."]),
    ("Dossier-salarie.docx", "Dossier salarié — fiche administrative",
     ["Nom : Salarié Fictif. Service : Exploitation.",
      f"Numéro de sécurité sociale : {NIR_BASE} {NIR_KEY}.",
      f"Numéro de passeport : {PASSPORT} (passeport français, fictif).",
      "Attendu : données personnelles → niveau C2."]),
    ("Note-projet-Doliprane.docx", "Note d'information — projet Doliprane",
     ["Le projet Doliprane réorganise l'accueil du site principal : nouvelle signalétique et horaires étendus.",
      "Document interne sans caractère confidentiel. Attendu : niveau C1 (classement de l'existant par le service)."]),
    ("Compte-rendu-projet-Delta.docx", "Compte rendu — comité de pilotage du projet Delta",
     ["Le projet Delta (refonte de la chaîne logistique) avance conformément au planning.",
      "Décisions : choix du prestataire reporté au prochain comité ; budget confirmé.",
      "Attendu : niveau C2, appliqué automatiquement."]),
    ("Strategie-projet-Pegase.docx", "Stratégie — projet Pégase",
     ["Le projet Pégase (nom de code d'une opération de rapprochement) est le plus sensible du portefeuille.",
      "Liste de diffusion restreinte ; aucune copie hors du cercle des initiés.",
      "Attendu : plus haut niveau, C3 > Restreint (liste fermée, chiffré) ; sans chiffrement disponible, C3 > Détection automatique."]),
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
    ws["A2"] = "Export RH — numéros de sécurité sociale (INSEE) des salariés fictifs. Attendu : niveau C3 (10 occurrences ou plus)."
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


# ------------------------------------------------------------------ PowerPoint : projet Saturne
def powerpoint():
    prs = Presentation(); prs.slide_width = Inches(13.333); prs.slide_height = Inches(7.5)
    s = prs.slides.add_slide(prs.slide_layouts[0])
    s.shapes.title.text = "Comité stratégique — projet Saturne"
    s.placeholders[1].text = BANNER + "\nAttendu : niveau C3"
    s = prs.slides.add_slide(prs.slide_layouts[1])
    s.shapes.title.text = "Calendrier (fictif)"
    tf = s.placeholders[1].text_frame
    tf.text = "T1 : étude d'opportunité"
    for t in ("T2 : négociation", "T3 : annonce", "T4 : intégration"):
        tf.add_paragraph().text = t
    for shape in s.placeholders:
        for para in shape.text_frame.paragraphs:
            for run in para.runs:
                run.font.size = PPt(24)
    prs.core_properties.title = "Comité stratégique"
    prs.save(OUT / "Comite-projet-Saturne.pptx")


# ------------------------------------------------------------------ PDF : étiqueté par le service seulement
def pdf():
    c = canvas.Canvas(str(OUT / "Releve-bancaire.pdf"), pagesize=A4)
    c.setTitle("Relevé bancaire fictif"); c.setAuthor("Lab labellisation")
    y = 800
    for line, size in [(BANNER, 8), ("Relevé de compte — Société Exemple Démo (fictive)", 14),
                       (f"IBAN : {IBAN2}", 11), ("BIC : TESTFRPPXXX (fictif)", 11),
                       ("Attendu : niveau C2 par le service (OneDrive, SharePoint), si la prise en charge des PDF est activée.", 9),
                       ("L'étiquetage dans Office ne s'applique pas aux PDF.", 9)]:
        c.setFont("Helvetica", size); c.drawString(50, y, line); y -= size + 14
    c.save()


# ------------------------------------------------------------------ courriels et attendus
MAILS = f"""# Modèles de courriels (tests Exchange et Outlook)

Contenu fictif. Copier-coller dans Outlook (bureau ou web).

| Compte | Groupe | Rôle |
| --- | --- | --- |
| **A**, **B** | `GRP-ALB-Pilote` | segment étiqueté automatiquement (ce lab) |
| **C** | `GRP-LBL-Pilote` | segment du lab manuel, pour comparer |
| **H** | aucun | hors pilote |

L'étiquetage automatique d'Exchange ne concerne que les courriels **envoyés ou reçus** pendant que la stratégie tourne
(en simulation ou en application), jamais ceux déjà présents dans les boîtes. Seuls les messages **envoyés par A ou B**
sont dans le périmètre.

## M1 — Données bancaires (POL-ALB-C2-Delta)

- De : A — À : B — Objet : Coordonnées de prélèvement
- Corps : Bonjour, voici l'IBAN du client pour le prélèvement : {IBAN}. Cordialement.
- Attendu : C2 - Confidentiel > Tous les collaborateurs (repli : Détection automatique).

## M2 — Projet Pégase dans l'objet (POL-ALB-C3-Pegase, règle Objet)

- De : A — À : B — Objet : Point d'étape projet Pégase
- Corps : Bonjour, point d'étape jeudi 10 h. Merci.
- Attendu : C3 - Très confidentiel > Restreint, chiffré pour la liste fermée (membres de GRP-ALB-Pilote) : B l'ouvre, sans
  pouvoir le transférer, l'imprimer ni le copier (repli : Détection automatique).
- Variante : même message de A vers **C** (hors liste). En application, C reçoit le message mais **ne peut pas l'ouvrir** :
  c'est l'effet « liste fermée », qui vaut même pour un collègue de l'organisation.

## M3 — Fichier de masse en pièce jointe (POL-ALB-C3-Saturne)

- De : A — À : B — Objet : Export RH du mois — Pièce jointe : Export-RH.xlsx
- Attendu : C3 - Très confidentiel > Détection automatique (le message est étiqueté, pas la pièce jointe). La stratégie C2 correspond aussi : la plus sensible l'emporte.

## M4 — Projet Saturne dans l'objet (POL-ALB-C3-Saturne, règle Objet)

- De : A — À : B — Objet : Projet Saturne : ordre du jour du comité
- Attendu : C3 - Très confidentiel > Détection automatique.

## M5 — Projet Delta dans le corps (POL-ALB-C2-Delta)

- De : A — À : B — Objet : Avancement
- Corps : Le comité de pilotage du projet Delta est avancé à mardi.
- Attendu : C2 - Confidentiel > Tous les collaborateurs (repli : Détection automatique).

## M6 — Projet Doliprane dans le corps (POL-ALB-C1-Doliprane)

- De : A — À : B — Objet : Nouvelle signalétique
- Corps : Le projet Doliprane démarre lundi à l'accueil.
- Attendu : C1 - Interne, si A n'a pas déjà choisi d'étiquette (un choix manuel n'est jamais remplacé).

## M7 — Rien de sensible

- De : A — À : B — Objet : Planning de la recette — Corps : la recette démarre lundi à 9 h.
- Attendu : aucune étiquette automatique ; l'étiquetage obligatoire demande à A de choisir avant l'envoi.

## M8 — Hors périmètre

- De : H — À : A — même contenu que M1.
- Attendu : aucune étiquette (H n'est pas dans GRP-ALB-Pilote).

## M9 — Comparaison avec le lab manuel

- De : C (GRP-LBL-Pilote) — À : B — même objet que M2 (projet Pégase).
- Attendu : aucune étiquette automatique ; C doit choisir lui-même (étiquetage obligatoire du lab manuel). C'est le contraste à montrer avec M2.

## M10 — Dans Outlook, avant l'envoi (côté client)

- De : A, nouveau message dans Outlook pour Windows ou Outlook sur le web
- Corps : « Point sur le projet Saturne »
- Attendu : C3 - Très confidentiel > Détection automatique appliquée dans le message, avant l'envoi. Même essai avec le compte C : rien.
"""

C2A, C3A, C3R = "LBL-C2-Auto", "LBL-C3-Auto", "LBL-C3-Restreint"
def doc(f, contenu, cmode, cetq, crepli, strat, setq, srepli):
    return {"fichier": f, "contenu": contenu, "client": {"mode": cmode, "etiquette": cetq, "repli": crepli},
            "service": {"strategie": strat, "etiquette": setq, "repli": srepli}}
ATTENDUS = {
    "description": "Résultats attendus par document d'essai et par courriel, pour un compte du segment automatique (GRP-ALB-Pilote). client = étiquetage dans Office (Set-FileLabel -AutoLabel pour la batterie) ; service = stratégies d'étiquetage automatique. etiquette : profil complet ; repli : étiquette appliquée quand la première n'existe pas (profil marquage-seul). Pour un compte du lab manuel (GRP-LBL-Pilote), aucune étiquette automatique n'est attendue.",
    "niveaux": {"Pégase": "C3 > Restreint (chiffré), le plus haut niveau", "Saturne": "C3", "Delta": "C2", "Doliprane": "C1"},
    "documents": [
        doc("Note-de-service.docx", "aucune donnée sensible (« delta » sans contexte)", "Aucune", None, None, None, None, None),
        doc("Fiche-client.docx", "1 IBAN, 1 numéro de carte bancaire", "Automatic", C2A, C2A, "POL-ALB-C2-Delta", "LBL-C2-Collaborateurs", C2A),
        doc("Dossier-salarie.docx", "1 numéro de sécurité sociale, 1 numéro de passeport", "Automatic", C2A, C2A, "POL-ALB-C2-Delta", "LBL-C2-Collaborateurs", C2A),
        doc("Note-projet-Doliprane.docx", "projet Doliprane", "Aucune", None, None, "POL-ALB-C1-Doliprane", "LBL-C1", "LBL-C1"),
        doc("Compte-rendu-projet-Delta.docx", "projet Delta", "Automatic", C2A, C2A, "POL-ALB-C2-Delta", "LBL-C2-Collaborateurs", C2A),
        doc("Comite-projet-Saturne.pptx", "projet Saturne", "Automatic", C3A, C3A, "POL-ALB-C3-Saturne", C3A, C3A),
        doc("Export-RH.xlsx", "12 numéros de sécurité sociale", "Automatic", C3A, C3A, "POL-ALB-C3-Saturne", C3A, C3A),
        doc("Strategie-projet-Pegase.docx", "projet Pégase", "Automatic", C3R, C3A, "POL-ALB-C3-Pegase", C3R, C3A),
        doc("Releve-bancaire.pdf", "1 IBAN (PDF)", "NonApplicable", None, None, "POL-ALB-C2-Delta", "LBL-C2-Collaborateurs", C2A),
    ],
    "courriels": [
        {"id": "M1", "contenu": "IBAN dans le corps", "strategie": "POL-ALB-C2-Delta", "etiquette": "LBL-C2-Collaborateurs", "repli": C2A},
        {"id": "M2", "contenu": "projet Pégase dans l'objet", "strategie": "POL-ALB-C3-Pegase", "etiquette": C3R, "repli": C3A},
        {"id": "M3", "contenu": "Export-RH.xlsx en pièce jointe", "strategie": "POL-ALB-C3-Saturne", "etiquette": C3A, "repli": C3A},
        {"id": "M4", "contenu": "projet Saturne dans l'objet", "strategie": "POL-ALB-C3-Saturne", "etiquette": C3A, "repli": C3A},
        {"id": "M5", "contenu": "projet Delta dans le corps", "strategie": "POL-ALB-C2-Delta", "etiquette": "LBL-C2-Collaborateurs", "repli": C2A},
        {"id": "M6", "contenu": "projet Doliprane dans le corps", "strategie": "POL-ALB-C1-Doliprane", "etiquette": "LBL-C1", "repli": "LBL-C1"},
        {"id": "M7", "contenu": "rien de sensible", "strategie": None, "etiquette": None, "repli": None},
        {"id": "M8", "contenu": "IBAN, expéditeur hors pilote", "strategie": None, "etiquette": None, "repli": None},
        {"id": "M9", "contenu": "projet Pégase, expéditeur du lab manuel (GRP-LBL-Pilote)", "strategie": None, "etiquette": None, "repli": None},
    ],
    "valeurs": {"carte": CARD_TXT, "iban": IBAN, "iban_pdf": IBAN2, "insee": f"{NIR_BASE} {NIR_KEY}", "passeport": PASSPORT,
                "projets": ["Pégase", "Saturne", "Delta", "Doliprane"]},
}


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    for old in OUT.glob("*"):
        if old.suffix in (".docx", ".xlsx", ".pptx", ".pdf"):
            old.unlink()
    for w in WORD:
        word(*w)
    excel()
    powerpoint()
    pdf()
    (OUT / "Courriels.md").write_text(MAILS, encoding="utf-8")
    (OUT / "attendus.json").write_text(json.dumps(ATTENDUS, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print("\n".join(sorted(p.name for p in OUT.iterdir())))
