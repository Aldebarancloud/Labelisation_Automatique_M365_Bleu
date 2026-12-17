# 03 — Configuration déployée

> Page générée par `python3 docs/build_docs.py` depuis `config/`. Ne pas modifier à la main.

## Profils

| Profil | Étiquettes | Stratégies automatiques | Description |
| --- | --- | --- | --- |
| `complet` | 12 | 4 | Labellisation automatique complète sur le segment GRP-ALB-Pilote, distinct du groupe du lab manuel (GRP-LBL-Pilote) pour faire tourner les deux labs en parallèle : taxonomie C0 à C3 du lab manuel plus trois sous-étiquettes du segment automatique (dont C3 > Restreint, chiffrée pour une liste fermée, le plus haut niveau), types sensibles des projets Pégase (C3 Restreint), Saturne (C3), Delta (C2) et Doliprane (C1), quatre stratégies d'étiquetage automatique en simulation (Exchange, OneDrive, SharePoint) et conditions d'étiquetage dans Office. |
| `marquage-seul` | 8 | 4 | Repli sans chiffrement, si Azure Rights Management n'est pas disponible : même segment et mêmes stratégies, qui appliquent alors leur étiquette de repli « Détection automatique » (Pégase en C3 sans chiffrement, Delta en C2 sans chiffrement). |

## Deux segments en parallèle

| | Lab manuel | Lab automatique (ce dépôt) |
| --- | --- | --- |
| Groupe | `GRP-LBL-Pilote` | `GRP-ALB-Pilote` |
| Stratégie de publication | `POL-LBL-Pilote` | `POL-LBL-PiloteAuto` |
| Étiquettes publiées | les 9 étiquettes communes | les 9 communes + 3 sous-étiquettes du segment automatique |
| Étiquetage automatique | aucun | Office et service, d'après le contenu |

Les deux labs peuvent tourner en même temps : un même document traité par un compte de chaque groupe montre la différence. Aucun compte ne doit appartenir aux deux groupes (contrôlé par `Test-AutoLabelTenant.ps1`). Les conditions d'étiquetage Office sont portées par les sous-étiquettes du segment automatique, que le groupe du lab manuel ne voit pas.

## Étiquettes

Les étiquettes communes sont celles du lab [Labelisation_Manuelle_M365_Bleu](https://github.com/Aldebarancloud/Labelisation_Manuelle_M365_Bleu) : s'il est déjà déployé, le déploiement les trouve (« Existant ») et ne les modifie pas. Les trois sous-étiquettes du segment automatique sont propres à ce lab.

| Nom technique | Affiché | Chiffrement | Profils |
| --- | --- | --- | --- |
| `LBL-C0` | C0 - Public | — | complet, marquage-seul |
| `LBL-C1` | C1 - Interne | — | complet, marquage-seul |
| `LBL-C2` | C2 - Confidentiel | — | complet, marquage-seul |
| `LBL-C2-Marquage` | C2 - Confidentiel > Marquage uniquement | — | complet, marquage-seul |
| `LBL-C2-Collaborateurs` | C2 - Confidentiel > Tous les collaborateurs | modèle, organisation, sans expiration | complet |
| `LBL-C2-Specifique` | C2 - Confidentiel > Destinataires spécifiques | défini par l'utilisateur | complet |
| `LBL-C2-Auto` | C2 - Confidentiel > Détection automatique | — | complet, marquage-seul |
| `LBL-C3` | C3 - Très confidentiel | — | complet, marquage-seul |
| `LBL-C3-Marquage` | C3 - Très confidentiel > Marquage uniquement | — | complet, marquage-seul |
| `LBL-C3-Specifique` | C3 - Très confidentiel > Destinataires spécifiques | défini par l'utilisateur | complet |
| `LBL-C3-Auto` | C3 - Très confidentiel > Détection automatique | — | complet, marquage-seul |
| `LBL-C3-Restreint` | C3 - Très confidentiel > Restreint (liste fermée) | modèle, liste fermée : membres de `GRP-ALB-Pilote`, sans expiration ; ni impression, ni copie, ni transfert | complet |

`POL-LBL-PiloteAuto` publie ces étiquettes au seul groupe `GRP-ALB-Pilote`, avec **C1 - Interne par défaut** sur les documents, l'étiquetage obligatoire (`mandatory` = true) et la justification des baisses de niveau. L'étiquette par défaut compte ici : quand l'étiquetage obligatoire et l'étiquetage automatique dans Office s'appliquent au même utilisateur, Office peut demander une étiquette avant que la condition automatique ne se déclenche ; une étiquette **par défaut** évite ce conflit, car l'étiquetage automatique peut la remplacer, alors qu'il ne remplace jamais une étiquette choisie à la main.

## Projets sensibles et niveaux

| Projet (nom de code) | Niveau | Étiquette appliquée (repli sans chiffrement) |
| --- | --- | --- |
| Pégase | le plus haut | C3 - Très confidentiel > Restreint : chiffré pour une **liste fermée** (membres de `GRP-ALB-Pilote`), un collègue hors liste ne peut pas ouvrir (repli : C3 > Détection automatique) |
| Saturne | C3 | C3 - Très confidentiel > Détection automatique : marquage seul, sans chiffrement, comme C3 > Marquage uniquement |
| Delta | C2 | service : C2 > Tous les collaborateurs, chiffré (C2 > Détection automatique) ; Office : C2 > Détection automatique |
| Doliprane | C1 | C1 - Interne (service seulement : C1 est déjà l'étiquette par défaut dans Office) |

Pourquoi pas C3 > Destinataires spécifiques pour Pégase : avec cette étiquette, c'est l'utilisateur qui choisit les destinataires au moment de l'étiqueter ; l'étiquetage automatique du service ne peut pas l'appliquer aux fichiers de OneDrive et SharePoint. C3 > Restreint fixe la liste à l'avance (un groupe) : même effet — seuls les membres de la liste ouvrent le document —, appliqué partout, dans Office comme par le service. Pour une vraie démonstration de « cercle des initiés », remplacez `GRP-ALB-Pilote` par un groupe dédié dans `config/labels/LBL-C3-Restreint.json`.

Pourquoi « Détection automatique » et pas C3 > Marquage uniquement pour Saturne : même protection (marquage sans chiffrement), mais une sous-étiquette publiée au seul segment automatique, pour que les conditions d'Office ne touchent pas le lab manuel.

## Types d'informations sensibles personnalisés

Paquet de règles `LAB-ALB Rule Pack` (version 2.0.0.0, fichier [`config/sit/SIT-LAB-Projets.xml`](../../config/sit/SIT-LAB-Projets.xml)).

**LAB - Projet Pégase** — Mention du projet Pégase (niveau visé : C3 - Très confidentiel > Restreint). Confiance élevée si « projet », « programme », « nom de code » ou « comité » figure à moins de 300 caractères.

| Confiance | Preuve exigée (à moins de 300 caractères) |
| --- | --- |
| 75 | un mot-clé parmi : « Pégase », « Pegase » |
| 85 (recommandée) | un mot-clé parmi : « Pégase », « Pegase » + un mot-clé parmi : « projet », « programme », « nom de code », « comité de pilotage », « comité stratégique » |

**LAB - Projet Saturne** — Mention du projet Saturne (niveau visé : C3 - Très confidentiel). Confiance élevée si « projet », « programme », « nom de code » ou « comité » figure à moins de 300 caractères.

| Confiance | Preuve exigée (à moins de 300 caractères) |
| --- | --- |
| 75 | un mot-clé parmi : « Saturne » |
| 85 (recommandée) | un mot-clé parmi : « Saturne » + un mot-clé parmi : « projet », « programme », « nom de code », « comité de pilotage », « comité stratégique » |

**LAB - Projet Delta** — Mention du projet Delta (niveau visé : C2 - Confidentiel). Confiance élevée si « projet », « programme », « nom de code » ou « comité » figure à moins de 300 caractères.

| Confiance | Preuve exigée (à moins de 300 caractères) |
| --- | --- |
| 75 | un mot-clé parmi : « Delta » |
| 85 (recommandée) | un mot-clé parmi : « Delta » + un mot-clé parmi : « projet », « programme », « nom de code », « comité de pilotage », « comité stratégique » |

**LAB - Projet Doliprane** — Mention du projet Doliprane (niveau visé : C1 - Interne). Confiance élevée si « projet », « programme », « nom de code » ou « comité » figure à moins de 300 caractères.

| Confiance | Preuve exigée (à moins de 300 caractères) |
| --- | --- |
| 75 | un mot-clé parmi : « Doliprane » |
| 85 (recommandée) | un mot-clé parmi : « Doliprane » + un mot-clé parmi : « projet », « programme », « nom de code », « comité de pilotage », « comité stratégique » |

Les autres types utilisés sont intégrés à Microsoft Purview : Credit Card Number, International Banking Account Number (IBAN), France Social Security Number (INSEE), France Passport Number. `Test-AutoLabelTenant.ps1` vérifie qu'ils existent sur le tenant.

## Stratégies d'étiquetage automatique (côté service)

Créées **en simulation** (`TestWithoutNotifications`) : rien n'est étiqueté avant `Set-AutoLabelMode.ps1 -Mode Enable`. Une stratégie par niveau ; une stratégie applique une seule étiquette ; ses règles (une par charge de travail, plus l'objet des courriels) sont reliées par **ou**, et dans une règle les types listés sont aussi reliés par **ou**. Les types des projets exigent la confiance élevée (85 : nom de code **et** mot de contexte), pour que « delta » seul ne suffise pas.

| Stratégie | Étiquette (repli) | Emplacements | Règles et conditions |
| --- | --- | --- | --- |
| `POL-ALB-C1-Doliprane` | C1 - Interne | Exchange — courriels envoyés par les membres de `GRP-ALB-Pilote`<br>OneDrive — comptes membres de `GRP-ALB-Pilote`<br>SharePoint — site du lab (`-SharePointSiteUrl`) | `RGL-ALB-C1-Doliprane-EXO` (Exchange) : LAB - Projet Doliprane ≥ 1 (confiance élevée)<br>`RGL-ALB-C1-Doliprane-EXO-Objet` (Exchange) : objet correspondant à `(?i)projet\s+(doliprane)\b`<br>`RGL-ALB-C1-Doliprane-ODB` (OneDriveForBusiness) : LAB - Projet Doliprane ≥ 1 (confiance élevée)<br>`RGL-ALB-C1-Doliprane-SPO` (SharePoint) : LAB - Projet Doliprane ≥ 1 (confiance élevée) |
| `POL-ALB-C2-Delta` | C2 - Confidentiel > Tous les collaborateurs (repli : C2 - Confidentiel > Détection automatique) | Exchange — courriels envoyés par les membres de `GRP-ALB-Pilote`<br>OneDrive — comptes membres de `GRP-ALB-Pilote`<br>SharePoint — site du lab (`-SharePointSiteUrl`) | `RGL-ALB-C2-Delta-EXO` (Exchange) : LAB - Projet Delta ≥ 1 (confiance élevée) **ou** Credit Card Number ≥ 1 **ou** International Banking Account Number (IBAN) ≥ 1 **ou** France Social Security Number (INSEE) ≥ 1 **ou** France Passport Number ≥ 1<br>`RGL-ALB-C2-Delta-EXO-Objet` (Exchange) : objet correspondant à `(?i)projet\s+(delta)\b`<br>`RGL-ALB-C2-Delta-ODB` (OneDriveForBusiness) : LAB - Projet Delta ≥ 1 (confiance élevée) **ou** Credit Card Number ≥ 1 **ou** International Banking Account Number (IBAN) ≥ 1 **ou** France Social Security Number (INSEE) ≥ 1 **ou** France Passport Number ≥ 1<br>`RGL-ALB-C2-Delta-SPO` (SharePoint) : LAB - Projet Delta ≥ 1 (confiance élevée) **ou** Credit Card Number ≥ 1 **ou** International Banking Account Number (IBAN) ≥ 1 **ou** France Social Security Number (INSEE) ≥ 1 **ou** France Passport Number ≥ 1 |
| `POL-ALB-C3-Saturne` | C3 - Très confidentiel > Détection automatique | Exchange — courriels envoyés par les membres de `GRP-ALB-Pilote`<br>OneDrive — comptes membres de `GRP-ALB-Pilote`<br>SharePoint — site du lab (`-SharePointSiteUrl`) | `RGL-ALB-C3-Saturne-EXO` (Exchange) : LAB - Projet Saturne ≥ 1 (confiance élevée) **ou** France Social Security Number (INSEE) ≥ 10<br>`RGL-ALB-C3-Saturne-EXO-Objet` (Exchange) : objet correspondant à `(?i)projet\s+(saturne)\b`<br>`RGL-ALB-C3-Saturne-ODB` (OneDriveForBusiness) : LAB - Projet Saturne ≥ 1 (confiance élevée) **ou** France Social Security Number (INSEE) ≥ 10<br>`RGL-ALB-C3-Saturne-SPO` (SharePoint) : LAB - Projet Saturne ≥ 1 (confiance élevée) **ou** France Social Security Number (INSEE) ≥ 10 |
| `POL-ALB-C3-Pegase` | C3 - Très confidentiel > Restreint (liste fermée) (repli : C3 - Très confidentiel > Détection automatique) | Exchange — courriels envoyés par les membres de `GRP-ALB-Pilote`<br>OneDrive — comptes membres de `GRP-ALB-Pilote`<br>SharePoint — site du lab (`-SharePointSiteUrl`) | `RGL-ALB-C3-Pegase-EXO` (Exchange) : LAB - Projet Pégase ≥ 1 (confiance élevée)<br>`RGL-ALB-C3-Pegase-EXO-Objet` (Exchange) : objet correspondant à `(?i)projet\s+(p[ée]gase)\b`<br>`RGL-ALB-C3-Pegase-ODB` (OneDriveForBusiness) : LAB - Projet Pégase ≥ 1 (confiance élevée)<br>`RGL-ALB-C3-Pegase-SPO` (SharePoint) : LAB - Projet Pégase ≥ 1 (confiance élevée) |

L'**étiquette de repli** sert quand l'étiquette cible n'existe pas : profil `marquage-seul`, ou Azure Rights Management inactif (étiquettes chiffrées ignorées). Le service n'ajoute pas les marquages visuels (en-tête, pied de page, filigrane) aux documents qu'il étiquette, seulement aux courriels ; le chiffrement, lui, s'applique.

Contraintes vérifiées avant toute écriture : étiquette non parente ; pour OneDrive et SharePoint, chiffrement par modèle sans expiration uniquement (« Destinataires spécifiques » est réservée à Exchange) ; portée Exchange et OneDrive restreinte au groupe pilote ; SharePoint limité à des sites nommés ; conditions propres à Exchange (objet, destinataires…) refusées ailleurs. Les règles « Objet » cherchent « projet » suivi du nom de code.

## Étiquetage automatique dans Office (côté client) — à configurer dans le portail

Étiquetage automatique dans Word, Excel, PowerPoint et Outlook (côté client). Ces conditions se configurent dans le portail Purview, sur la page « Étiquetage automatique pour les fichiers et les e-mails » de chaque étiquette : Security & Compliance PowerShell ne documente pas leur format. Elles sont portées par des sous-étiquettes propres au lab (LBL-C2-Auto, LBL-C3-Auto, LBL-C3-Restreint), publiées au seul GRP-ALB-Pilote : le groupe du lab manuel ne voit ni ces étiquettes ni leurs effets. Get-AutoLabelInventory.ps1 vérifie qu'elles sont présentes ; la batterie (Invoke-AutoLabelTestBattery.ps1) vérifie leur effet. Doliprane (C1) n'a pas de condition Office : C1 est déjà l'étiquette par défaut ; le service classe en C1 l'existant non étiqueté.

| Étiquette | Mode | Conditions (au moins une) | Message à l'utilisateur |
| --- | --- | --- | --- |
| C2 - Confidentiel > Détection automatique (`LBL-C2-Auto`) | automatique | LAB - Projet Delta ≥ 1 (confiance élevée) **ou** Credit Card Number ≥ 1 **ou** International Banking Account Number (IBAN) ≥ 1 **ou** France Social Security Number (INSEE) ≥ 1 **ou** France Passport Number ≥ 1 | Projet Delta ou données personnelles détectés : l'étiquette C2 - Confidentiel a été appliquée automatiquement. |
| C3 - Très confidentiel > Détection automatique (`LBL-C3-Auto`) | automatique | LAB - Projet Saturne ≥ 1 (confiance élevée) **ou** LAB - Projet Pégase ≥ 1 (confiance élevée) **ou** France Social Security Number (INSEE) ≥ 10 | Projet sensible ou volume important de données personnelles détectés : l'étiquette C3 - Très confidentiel a été appliquée automatiquement. |
| C3 - Très confidentiel > Restreint (liste fermée) (`LBL-C3-Restreint`) | automatique | LAB - Projet Pégase ≥ 1 (confiance élevée) | Projet Pégase détecté : l'étiquette C3 - Restreint (liste fermée, chiffrée) a été appliquée automatiquement. |

Mode opératoire : [pas-à-pas P03](../pas-a-pas/P03-Configurer-l-etiquetage-automatique-dans-Office.md).

## Groupe pilote

`GRP-ALB-Pilote` : Comptes de test du lab de labellisation automatique (segment étiqueté automatiquement), distincts de ceux du lab manuel. Créé vide s'il n'existe pas. Le groupe du lab manuel (`GRP-LBL-Pilote`) n'est jamais modifié.

---
[← Prérequis](02-prerequis.md) · [Sommaire](README.md) · [Déploiement →](04-deploiement.md)
