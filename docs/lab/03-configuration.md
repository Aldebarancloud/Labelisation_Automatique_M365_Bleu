# 03 — Configuration déployée

> Page générée par `python3 docs/build_docs.py` depuis `config/`. Ne pas modifier à la main.

## Profils

| Profil | Étiquettes | Stratégies automatiques | Description |
| --- | --- | --- | --- |
| `complet` | 9 | 3 | Labellisation automatique complète : taxonomie C0 à C3 du lab manuel (sous-étiquettes chiffrées comprises), type d'information sensible personnalisé « LAB - Code projet sensible », trois stratégies d'étiquetage automatique en simulation (Exchange, OneDrive, SharePoint) et conditions d'étiquetage dans Office. Portée : groupe pilote et site SharePoint du lab. |
| `marquage-seul` | 6 | 3 | Repli sans chiffrement, si Azure Rights Management n'est pas disponible : mêmes stratégies d'étiquetage automatique, qui appliquent alors les sous-étiquettes « Marquage uniquement » (étiquette de repli de chaque stratégie). |

## Étiquettes et stratégie de publication

Identiques au lab [Labelisation_Manuelle_M365_Bleu](https://github.com/Aldebarancloud/Labelisation_Manuelle_M365_Bleu) : même taxonomie, mêmes noms techniques, même stratégie `POL-LBL-Pilote`. Si le lab manuel est déjà déployé, le déploiement les trouve (« Existant ») et ne les modifie pas.

| Nom technique | Affiché | Chiffrement | Profils |
| --- | --- | --- | --- |
| `LBL-C0` | C0 - Public | — | complet, marquage-seul |
| `LBL-C1` | C1 - Interne | — | complet, marquage-seul |
| `LBL-C2` | C2 - Confidentiel | — | complet, marquage-seul |
| `LBL-C2-Marquage` | C2 - Confidentiel > Marquage uniquement | — | complet, marquage-seul |
| `LBL-C2-Collaborateurs` | C2 - Confidentiel > Tous les collaborateurs | modèle, organisation, sans expiration | complet |
| `LBL-C2-Specifique` | C2 - Confidentiel > Destinataires spécifiques | défini par l'utilisateur | complet |
| `LBL-C3` | C3 - Très confidentiel | — | complet, marquage-seul |
| `LBL-C3-Marquage` | C3 - Très confidentiel > Marquage uniquement | — | complet, marquage-seul |
| `LBL-C3-Specifique` | C3 - Très confidentiel > Destinataires spécifiques | défini par l'utilisateur | complet |

`POL-LBL-Pilote` publie ces étiquettes au seul groupe pilote, avec **C1 - Interne par défaut** sur les documents, l'étiquetage obligatoire (`mandatory` = true) et la justification des baisses de niveau. L'étiquette par défaut compte ici : quand l'étiquetage obligatoire et l'étiquetage automatique dans Office s'appliquent au même utilisateur, Office peut demander une étiquette avant que la condition automatique ne se déclenche ; une étiquette **par défaut** évite ce conflit, car l'étiquetage automatique peut la remplacer, alors qu'il ne remplace jamais une étiquette choisie à la main.

## Type d'information sensible personnalisé

Paquet de règles `LAB-ALB Rule Pack` (version 1.0.0.0, fichier [`config/sit/SIT-LAB-CodeProjet.xml`](../../config/sit/SIT-LAB-CodeProjet.xml)).

**LAB - Code projet sensible** — Code de projet sensible de la forme PRJ-ABCD-1234 (lab de labellisation automatique).

| Confiance | Preuve exigée (à moins de 300 caractères) |
| --- | --- |
| 75 | expression `(PRJ-[A-Z]{4}-[0-9]{4})` |
| 85 (recommandée) | expression `(PRJ-[A-Z]{4}-[0-9]{4})` + un mot-clé parmi : « projet », « code projet », « nom de code », « projet sensible », « comité stratégique » |

Les autres types utilisés sont intégrés à Microsoft Purview : Credit Card Number, International Banking Account Number (IBAN), France Social Security Number (INSEE), France Passport Number. `Test-AutoLabelTenant.ps1` vérifie qu'ils existent sur le tenant.

## Stratégies d'étiquetage automatique (côté service)

Créées **en simulation** (`TestWithoutNotifications`) : rien n'est étiqueté avant `Set-AutoLabelMode.ps1 -Mode Enable`. Une stratégie applique une seule étiquette ; ses règles (une par charge de travail) sont reliées par **ou**, et dans une règle les types listés sont aussi reliés par **ou**.

| Stratégie | Étiquette (repli) | Emplacements | Règles et conditions |
| --- | --- | --- | --- |
| `POL-ALB-C2-DonneesPerso` | C2 - Confidentiel > Tous les collaborateurs (repli : C2 - Confidentiel > Marquage uniquement) | Exchange — courriels envoyés par les membres de `GRP-LBL-Pilote`<br>OneDrive — comptes membres de `GRP-LBL-Pilote`<br>SharePoint — site du lab (`-SharePointSiteUrl`) | `RGL-ALB-C2-DonneesPerso-EXO` (Exchange) : Credit Card Number ≥ 1 **ou** International Banking Account Number (IBAN) ≥ 1 **ou** France Social Security Number (INSEE) ≥ 1 **ou** France Passport Number ≥ 1<br>`RGL-ALB-C2-DonneesPerso-ODB` (OneDriveForBusiness) : Credit Card Number ≥ 1 **ou** International Banking Account Number (IBAN) ≥ 1 **ou** France Social Security Number (INSEE) ≥ 1 **ou** France Passport Number ≥ 1<br>`RGL-ALB-C2-DonneesPerso-SPO` (SharePoint) : Credit Card Number ≥ 1 **ou** International Banking Account Number (IBAN) ≥ 1 **ou** France Social Security Number (INSEE) ≥ 1 **ou** France Passport Number ≥ 1 |
| `POL-ALB-C3-Fichiers` | C3 - Très confidentiel > Marquage uniquement | OneDrive — comptes membres de `GRP-LBL-Pilote`<br>SharePoint — site du lab (`-SharePointSiteUrl`) | `RGL-ALB-C3-Fichiers-ODB` (OneDriveForBusiness) : LAB - Code projet sensible ≥ 1 **ou** France Social Security Number (INSEE) ≥ 10<br>`RGL-ALB-C3-Fichiers-SPO` (SharePoint) : LAB - Code projet sensible ≥ 1 **ou** France Social Security Number (INSEE) ≥ 10 |
| `POL-ALB-C3-Messagerie` | C3 - Très confidentiel > Destinataires spécifiques (repli : C3 - Très confidentiel > Marquage uniquement) | Exchange — courriels envoyés par les membres de `GRP-LBL-Pilote` | `RGL-ALB-C3-Messagerie-Contenu` (Exchange) : LAB - Code projet sensible ≥ 1 **ou** France Social Security Number (INSEE) ≥ 10<br>`RGL-ALB-C3-Messagerie-Objet` (Exchange) : objet correspondant à `PRJ-[A-Z]{4}-[0-9]{4}` |

L'**étiquette de repli** sert quand l'étiquette cible n'existe pas : profil `marquage-seul`, ou Azure Rights Management inactif (étiquettes chiffrées ignorées). Le service n'ajoute pas les marquages visuels (en-tête, pied de page, filigrane) aux documents qu'il étiquette, seulement aux courriels ; le chiffrement, lui, s'applique.

Contraintes vérifiées avant toute écriture : étiquette non parente ; pour OneDrive et SharePoint, chiffrement par modèle sans expiration uniquement (« Destinataires spécifiques » est réservée à Exchange) ; portée Exchange et OneDrive restreinte au groupe pilote ; SharePoint limité à des sites nommés ; conditions propres à Exchange (objet, destinataires…) refusées ailleurs.

## Étiquetage automatique dans Office (côté client) — à configurer dans le portail

Étiquetage automatique et recommandé dans Word, Excel, PowerPoint et Outlook (côté client). Ces conditions se configurent dans le portail Purview, sur la page « Étiquetage automatique pour les fichiers et les e-mails » de chaque étiquette : Security & Compliance PowerShell ne documente pas leur format. Get-AutoLabelInventory.ps1 vérifie qu'elles sont présentes ; la batterie (Invoke-AutoLabelTestBattery.ps1) vérifie leur effet.

| Étiquette | Mode | Conditions (au moins une) | Message à l'utilisateur |
| --- | --- | --- | --- |
| C2 - Confidentiel > Marquage uniquement (`LBL-C2-Marquage`) | recommandée | Credit Card Number ≥ 1 ; International Banking Account Number (IBAN) ≥ 1 ; France Social Security Number (INSEE) ≥ 1 ; France Passport Number ≥ 1 | Ce contenu comporte des données personnelles ou bancaires. L'étiquette C2 - Confidentiel est recommandée. |
| C3 - Très confidentiel > Marquage uniquement (`LBL-C3-Marquage`) | automatique | LAB - Code projet sensible ≥ 1 ; France Social Security Number (INSEE) ≥ 10 | Ce contenu mentionne un projet sensible ou un volume important de données personnelles : l'étiquette C3 - Très confidentiel a été appliquée automatiquement. |

Mode opératoire : [pas-à-pas P03](../pas-a-pas/P03-Configurer-l-etiquetage-automatique-dans-Office.md).

## Groupe pilote

`GRP-LBL-Pilote` : Comptes de test des labs de labellisation (groupe de sécurité à extension messagerie). Partagé avec le lab manuel ; créé vide s'il n'existe pas.

---
[← Prérequis](02-prerequis.md) · [Sommaire](README.md) · [Déploiement →](04-deploiement.md)
