# Modèles de courriels (tests Exchange et Outlook)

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
- Corps : Bonjour, voici l'IBAN du client pour le prélèvement : FR76 3000 4008 2300 0123 4567 819. Cordialement.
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
