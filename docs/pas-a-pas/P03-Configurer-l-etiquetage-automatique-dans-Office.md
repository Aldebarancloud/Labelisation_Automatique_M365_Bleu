# P03 — Configurer l'étiquetage automatique dans Office

**Objectif** : Ajouter aux trois sous-étiquettes du segment automatique les conditions qui les appliquent dans Word, Excel, PowerPoint et Outlook.

**Tests de recette** : T04  
**Comptes** : Administrateur  
**Documents d'essai** : aucun

## Étapes

1. Portail Purview > Protection des informations > Étiquettes de confidentialité > C2 - Confidentiel > Détection automatique (LBL-C2-Auto) > Modifier ; aller à la page « Étiquetage automatique pour les fichiers et les e-mails ».

    Résultat attendu : Page affichée avec l'option d'étiquetage automatique.

    _Capture P03-01 à insérer_

2. Activer l'option, ajouter la condition « Le contenu contient » : LAB - Projet Delta (précision élevée), Credit Card Number, International Banking Account Number (IBAN), France Social Security Number (INSEE), France Passport Number ; 1 instance et plus ; « l'un de ces éléments ».

    Résultat attendu : Cinq types listés, reliés par OU.

    _Capture P03-02 à insérer_

3. Lorsque le contenu correspond : « Appliquer automatiquement l'étiquette » ; message : texte de 03-configuration.md. Terminer sans créer de stratégie d'étiquetage automatique (elles existent déjà).

    Résultat attendu : Étiquette enregistrée ; l'assistant propose de créer une stratégie : ne pas le faire.

    _Capture P03-03 à insérer_

4. C3 - Très confidentiel > Détection automatique (LBL-C3-Auto) : LAB - Projet Saturne et LAB - Projet Pégase (précision élevée, 1 et plus) OU France Social Security Number (INSEE) (10 et plus) ; application automatique.

    Résultat attendu : Étiquette enregistrée.

    _Capture P03-04 à insérer_

5. C3 - Très confidentiel > Restreint (LBL-C3-Restreint, profil complet) : LAB - Projet Pégase (précision élevée) ; application automatique.

    Résultat attendu : Étiquette enregistrée. Un document Pégase correspond aussi à C3 > Détection automatique : Restreint, plus haute, l'emporte.

    _Capture P03-05 à insérer_

6. Relancer ./scripts/Get-AutoLabelInventory.ps1 ; attendre la propagation vers Office (fermer et rouvrir les applications).

    Résultat attendu : Lignes « Conditions Office » à Présent pour les trois étiquettes.

    _Capture P03-06 à insérer_

## Vidéo d'usage

V03 — à enregistrer sur le tenant, durée visée 3 min. Plan :

1. Modification de LBL-C2-Auto
2. Choix des types et précision élevée
3. Application automatique et message
4. Même opération pour C3 Détection automatique et C3 Restreint
5. Inventaire : conditions présentes

## Points d'attention

- Ne mettez de condition que sur ces trois sous-étiquettes : elles sont publiées au seul GRP-ALB-Pilote. Une condition sur une étiquette commune toucherait aussi le lab manuel.
- Doliprane (C1) n'a pas de condition Office : C1 est déjà l'étiquette par défaut.
- Security & Compliance PowerShell ne documente pas le format de ces conditions : elles se configurent dans le portail, le dépôt les décrit et vérifie leur présence.

---
[Sommaire des pas-à-pas](README.md) · [Dossier du lab](../lab/README.md)
