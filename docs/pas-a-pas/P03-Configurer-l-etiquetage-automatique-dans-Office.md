# P03 — Configurer l'étiquetage automatique dans Office

**Objectif** : Ajouter aux sous-étiquettes « Marquage uniquement » les conditions qui déclenchent la recommandation (C2) ou l'application automatique (C3) dans Word, Excel, PowerPoint et Outlook.

**Tests de recette** : T04  
**Comptes** : Administrateur  
**Documents d'essai** : aucun

## Étapes

1. Portail Purview > Protection des informations > Étiquettes de confidentialité > C2 - Confidentiel > Marquage uniquement (LBL-C2-Marquage) > Modifier l'étiquette ; avancer jusqu'à la page « Étiquetage automatique pour les fichiers et les e-mails ».

    Résultat attendu : Page affichée avec l'option d'étiquetage automatique.

    _Capture P03-01 à insérer_

2. Activer l'option, Ajouter une condition > Le contenu contient > Types d'informations sensibles : Credit Card Number, International Banking Account Number (IBAN), France Social Security Number (INSEE), France Passport Number, nombre d'instances 1 et plus, « l'un de ces éléments ».

    Résultat attendu : Quatre types listés, reliés par OU.

    _Capture P03-02 à insérer_

3. Lorsque le contenu correspond : « Recommander à l'utilisateur d'appliquer l'étiquette » ; message : texte de 03-configuration.md. Terminer l'assistant sans créer de stratégie d'étiquetage automatique (elles existent déjà).

    Résultat attendu : Étiquette enregistrée ; l'assistant propose de créer une stratégie : ne pas le faire.

    _Capture P03-03 à insérer_

4. Même opération pour C3 - Très confidentiel > Marquage uniquement (LBL-C3-Marquage) : LAB - Code projet sensible (1 et plus) OU France Social Security Number (INSEE) (10 et plus) ; « Appliquer automatiquement l'étiquette ».

    Résultat attendu : Étiquette enregistrée.

    _Capture P03-04 à insérer_

5. Relancer ./scripts/Get-AutoLabelInventory.ps1 ; attendre la propagation vers Office (fermer et rouvrir les applications).

    Résultat attendu : Lignes « Conditions Office » à Présent pour les deux étiquettes.

    _Capture P03-05 à insérer_

## Vidéo d'usage

V03 — à enregistrer sur le tenant, durée visée 2 min 30. Plan :

1. Modification de LBL-C2-Marquage
2. Choix des quatre types
3. Mode recommandé et message
4. Même opération pour C3 en automatique
5. Inventaire : conditions présentes

## Points d'attention

- Security & Compliance PowerShell ne documente pas le format de ces conditions : elles se configurent dans le portail, le dépôt les décrit et vérifie leur présence.
- Ne jamais mettre de condition sur une étiquette parente (C2 - Confidentiel, C3 - Très confidentiel) : elle ne serait jamais appliquée.
- Le type personnalisé doit être importé (P02) avant d'être sélectionnable.

---
[Sommaire des pas-à-pas](README.md) · [Dossier du lab](../lab/README.md)
