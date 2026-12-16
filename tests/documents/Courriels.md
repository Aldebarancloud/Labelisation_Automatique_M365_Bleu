# Modèles de courriels (tests Exchange et Outlook)

Contenu fictif. Copier-coller dans Outlook (bureau ou web). Comptes : **A** et **B** membres de `GRP-LBL-Pilote`,
**H** hors pilote. L'étiquetage automatique d'Exchange ne concerne que les courriels **envoyés ou reçus** pendant
que la stratégie tourne (en simulation ou en application), jamais ceux déjà présents dans les boîtes.

## M1 — Données bancaires dans le corps (stratégie POL-ALB-C2-DonneesPerso)

- De : A — À : B
- Objet : Coordonnées de prélèvement
- Corps : Bonjour, voici l'IBAN du client pour le prélèvement : FR76 3000 4008 2300 0123 4567 819. Cordialement.
- Étiquette : laisser Outlook proposer (recommandation C2 dans Outlook) ; si vous choisissez vous-même C1, la stratégie ne la remplace pas.
- Attendu (service) : C2 - Confidentiel > Tous les collaborateurs (repli : Marquage uniquement).

## M2 — Code projet dans l'objet (stratégie POL-ALB-C3-Messagerie, règle Objet)

- De : A — À : B
- Objet : Point d'étape PRJ-ORIO-2027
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
- Corps : coller « Numéro de sécurité sociale : 1840575112345 78 »
- Attendu : bandeau de recommandation C2 - Confidentiel > Marquage uniquement avant l'envoi.
