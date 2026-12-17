# Labelisation_Automatique_M365_Bleu — lab de labellisation automatique

Lab de **labellisation automatique** avec les étiquettes de confidentialité Microsoft Purview, sur Microsoft 365 public ou sur **Bleu** (cloud de confiance). Il prolonge [Labelisation_Manuelle_M365_Bleu](https://github.com/Aldebarancloud/Labelisation_Manuelle_M365_Bleu) (même taxonomie C0 à C3, mêmes garde-fous) sur un **segment distinct** : `GRP-ALB-Pilote`, avec sa propre stratégie de publication `POL-LBL-PiloteAuto`. Les deux labs tournent **en parallèle** : un même document traité par un compte de chaque segment montre ce qu'apporte l'étiquetage automatique.

| Projet (nom de code) | Niveau | Étiquette posée automatiquement |
| --- | --- | --- |
| **Pégase** | le plus haut | C3 - Très confidentiel > **Restreint** : chiffré pour une **liste fermée** (un groupe) ; un collègue hors liste ne peut pas l'ouvrir ; ni impression, ni copie, ni transfert |
| **Saturne** (et fichiers de masse : 10 numéros de sécurité sociale et plus) | C3 | C3 - Très confidentiel > Détection automatique (marquage sans chiffrement, comme C3 > Marquage uniquement) |
| **Delta** (et données personnelles ou bancaires) | C2 | C2 - Confidentiel > Détection automatique dans Office ; > Tous les collaborateurs (chiffré) par le service |
| **Doliprane** | C1 | C1 - Interne (par le service, pour classer l'existant) |

L'étiquetage se fait **dans Office** (Word, Excel, PowerPoint, Outlook, pendant la saisie) et **par le service** (Exchange, OneDrive, SharePoint) au moyen de quatre stratégies d'étiquetage automatique créées **en simulation**, passées en application après examen.

## Documentation

| Page | Pour |
| --- | --- |
| [Objectifs et architecture](docs/lab/01-objectifs-et-architecture.md) | comprendre l'étiquetage automatique côté Office et côté service, les niveaux par projet et les deux segments |
| [Prérequis](docs/lab/02-prerequis.md) | licences (E5 ou E5 Compliance), rôles, audit, SharePoint et OneDrive, comptes, délais |
| [Configuration déployée](docs/lab/03-configuration.md) | segments, étiquettes, types sensibles, stratégies, conditions Office — générée depuis `config/` |
| [Déploiement](docs/lab/04-deploiement.md) | contrôler, simuler, appliquer, passer en application, retirer |
| [Exercices](docs/lab/05-exercices.md) | faire constater l'étiquetage automatique et le comparer au lab manuel |
| [Recette](docs/lab/06-recette.md) | matrice des résultats attendus, T01 à T22 — fiche Excel : [`docs/recette/Recette_Labellisation_Automatique.xlsx`](docs/recette/Recette_Labellisation_Automatique.xlsx) |
| [Exploitation et Bleu](docs/lab/07-exploitation-et-bleu.md) | dépanner, suivre, valider Bleu |
| [Pas-à-pas par sujet](docs/pas-a-pas/README.md) | P01 à P10, avec captures et vidéos d'usage — versions Word dans [`docs/pas-a-pas/word`](docs/pas-a-pas/word) |
| [Documents d'essai](tests/documents) | Word, Excel, PowerPoint, PDF à données fictives, modèles de courriels, matrice `attendus.json` |

## Ce qui est déployé

| Élément | Contenu |
| --- | --- |
| Segment | `GRP-ALB-Pilote`, distinct de `GRP-LBL-Pilote` (lab manuel) ; aucun compte dans les deux (contrôlé) |
| Étiquettes | les 9 étiquettes communes du lab manuel (réutilisées si présentes) + 3 sous-étiquettes du segment : `LBL-C2-Auto`, `LBL-C3-Auto`, `LBL-C3-Restreint` |
| Publication | `POL-LBL-PiloteAuto` : au seul `GRP-ALB-Pilote`, C1 par défaut, étiquetage obligatoire, justification ; `POL-LBL-Pilote` du lab manuel n'est pas modifiée |
| Types sensibles | paquet `LAB-ALB Rule Pack` : `LAB - Projet Pégase`, `Saturne`, `Delta`, `Doliprane` (nom de code + mot de contexte pour la confiance élevée) |
| Stratégies | `POL-ALB-C3-Pegase`, `POL-ALB-C3-Saturne`, `POL-ALB-C2-Delta`, `POL-ALB-C1-Doliprane` : Exchange (expéditeurs du segment, contenu et objet), OneDrive du segment, site SharePoint du lab |
| Conditions Office | sur les seules sous-étiquettes du segment, à configurer dans le portail ([P03](docs/pas-a-pas/P03-Configurer-l-etiquetage-automatique-dans-Office.md)), décrites dans `config/client` et contrôlées par l'inventaire |

| Profil | Usage |
| --- | --- |
| `complet` (par défaut) | 12 étiquettes ; Pégase et Delta chiffrés |
| `marquage-seul` | 8 étiquettes sans chiffrement : les stratégies appliquent leur **étiquette de repli** « Détection automatique » |

## Garde-fous

- **Simulation par défaut** : rien n'est écrit sans `-Apply`.
- **Stratégies toujours créées en simulation** ; l'application passe par `Set-AutoLabelMode.ps1 -Mode Enable`, refusée tant que la stratégie n'a pas été simulée.
- **Portée restreinte** : Exchange et OneDrive limités au segment `GRP-ALB-Pilote`, SharePoint aux sites passés en `-SharePointSiteUrl` ; « All » seul est refusé.
- **Lab manuel préservé** : groupe et stratégie de publication distincts ; conditions Office sur les seules étiquettes du segment ; au retrait, les étiquettes encore publiées par le lab manuel sont conservées.
- **Étiquettes applicables seulement** : jamais une étiquette parente ; pour OneDrive et SharePoint, chiffrement par modèle sans expiration uniquement ; repli automatique si l'étiquette cible n'existe pas (profil sans chiffrement, Azure RMS inactif).
- **Idempotent** : un objet existant n'est pas modifié, sauf avec `-UpdateExisting` (le mode d'une stratégie n'est jamais changé par le déploiement).
- **Préfixes** `POL-ALB-`, `RGL-ALB-`, `LAB - ` : le retrait ne supprime que les objets du lab ; les étiquettes ne sont retirées qu'avec `-IncludeLabels`.
- **Ordre des étiquettes contrôlé** : une sous-étiquette ajoutée après le lab manuel doit rester sous son parent.
- **Aucune donnée de tenant** dans `config/` : domaine, site et groupe sont résolus à l'exécution. **Aucune donnée réelle** dans les documents d'essai : numéros fictifs calculés pour passer les contrôles (Luhn, modulo 97).

## Utilisation

Prérequis : PowerShell 7.2 ou plus récent, module `ExchangeOnlineManagement` 3.4 ou plus récent, licence d'étiquetage automatique.

```powershell
$site = 'https://contoso.sharepoint.com/sites/LabEtiquetageAuto'

# 1. Contrôler le tenant (lecture seule)
./scripts/Test-AutoLabelTenant.ps1 -Cloud Bleu -UserPrincipalName admin@contoso.fr -OrganizationDomain contoso.fr -SharePointSiteUrl $site

# 2. Simuler, puis appliquer (stratégies créées en mode simulation)
./scripts/Deploy-AutoLabeling.ps1 -Auth Existing -OrganizationDomain contoso.fr -SharePointSiteUrl $site
./scripts/Deploy-AutoLabeling.ps1 -Auth Existing -OrganizationDomain contoso.fr -SharePointSiteUrl $site -Apply

# 3. Ajouter A et B à GRP-ALB-Pilote (jamais un compte du lab manuel) ; portail : conditions Office (P03) ;
#    déposer les documents, envoyer les courriels de test (dont M9 depuis un compte du lab manuel, pour comparer)

# 4. Preuve de configuration
./scripts/Get-AutoLabelInventory.ps1 -Auth Existing -OutputPath ./preuves

# 5. Batterie côté client (poste Windows, compte pilote, client Purview Information Protection)
powershell.exe -File .\scripts\Invoke-AutoLabelTestBattery.ps1 -InventoryPath .\preuves\inventaire-etiquettes-<date>.csv

# 6. Après lecture de la simulation : application (ou relance de la simulation)
./scripts/Set-AutoLabelMode.ps1 -Mode Enable -Auth Existing -Apply

# 7. Fin de lab : les étiquettes encore publiées par le lab manuel sont conservées
./scripts/Remove-AutoLabeling.ps1 -Auth Existing -Apply -IncludeLabels
```

`-Auth` : `Interactive` (par défaut), `Existing`, `Certificate`. `-Cloud` : `Bleu` (par défaut) ou `Global`.

## Points d'attention

- **Licence** : l'étiquetage automatique exige Microsoft 365 E5, E5 Compliance ou équivalent ; E3 et Business Premium ne suffisent pas.
- **Délais** : type personnalisé utilisable après environ une heure ; simulation jusqu'à 12 heures ; étiquetage des fichiers en plusieurs heures après l'application.
- **Étiquetage obligatoire** : il peut devancer l'étiquetage automatique dans Office ; l'étiquette par défaut C1 du lab évite ce conflit (documenté par Microsoft).
- **« Delta »** est un mot courant : les règles exigent la confiance élevée (nom de code **et** mot de contexte), la note de service d'essai le vérifie.
- **Bleu** : URI de Security & Compliance PowerShell à confirmer (voir le lab manuel) ; disponibilité de l'étiquetage automatique, des types français et du client Purview à valider — [points à confirmer](docs/lab/07-exploitation-et-bleu.md#bleu--points-à-confirmer).

## Tests

```powershell
pwsh ./tests/Invoke-OfflineSmokeTest.ps1      # sans dépendance : faux tenant et faux client en mémoire
Invoke-Pester ./tests                         # mêmes vérifications sous Pester (exécutées par le CI)
```

69 vérifications, pour chaque profil : simulation sans écriture ; types personnalisés importés en Unicode ; stratégies en simulation et règles rattachées ; portée limitée au segment et au site ; étiquette cible ou de repli ; SharePoint absent sans site ; second passage sans écriture ; mise à jour sans changement de mode ; passage en application refusé sans simulation ; retrait partiel et complet. Les deux labs **en parallèle** : lab manuel puis lab automatique sur le même faux tenant, groupes et stratégies distincts, sous-étiquettes publiées au seul segment, ordre des étiquettes signalé, compte commun aux deux groupes détecté, retrait sans toucher au lab manuel. Les niveaux des projets (Pégase au plus haut, Saturne C3, Delta C2, Doliprane C1). Les garde-fous (mode Enable à la création, « All » sans restriction, étiquette parente, chiffrement utilisateur sur OneDrive, type inconnu, licence absente, audit désactivé, version non incrémentée). La batterie sur un faux client qui lit **réellement** les documents d'essai (noms de code et contexte, Luhn, modulo 97, clé INSEE) : chaque document déclenche exactement les types attendus, « delta » sans contexte reste en confiance moyenne, une étiquette manuelle remplacée ou des types absents sont détectés.

La documentation générée (`docs/lab/03-configuration.md`, `docs/lab/06-recette.md`, pas-à-pas, fiche Excel) se met à jour par `python3 docs/build_docs.py` (et `node docs/pas-a-pas/build_word.js` pour les versions Word) ; le CI vérifie qu'elle correspond à `config/`. Les documents d'essai se régénèrent par `python3 tools/build_test_documents.py`.

## Arborescence

```
config/
  clouds.json, labels/              repris du lab manuel (étiquettes communes)
  sit/                              types sensibles des projets Pégase, Saturne, Delta, Doliprane (paquet XML)
  autolabel/                        stratégies d'étiquetage automatique et leurs règles (paramètres des cmdlets)
  labels/LBL-*-Auto, LBL-C3-Restreint  sous-étiquettes du segment automatique
  policies/POL-LBL-PiloteAuto       publication au seul GRP-ALB-Pilote
  client/                           conditions d'étiquetage Office (à configurer dans le portail)
  profiles/                         complet, marquage-seul
scripts/                Test-AutoLabelTenant, Deploy-AutoLabeling, Set-AutoLabelMode, Get-AutoLabelInventory,
                        Invoke-AutoLabelTestBattery, Remove-AutoLabeling
src/LabelDeploy/        module du lab manuel (connexion, étiquettes, publication)
src/AutoLabelDeploy/    type sensible, stratégies et règles, modes, contrôles, inventaire, retrait
src/AutoLabelTests/     batterie côté client (Set-FileLabel -AutoLabel, Windows PowerShell 5.1)
tests/                  faux tenant, faux client, vérifications communes, Pester, test hors ligne
tests/documents/        documents d'essai, courriels, attendus.json (tools/build_test_documents.py)
docs/lab/               dossier du lab ; docs/recette/ fiche Excel ; docs/build_docs.py
docs/pas-a-pas/         pas-à-pas par sujet (pas-a-pas.json → Markdown + Word), captures/, videos/
.github/workflows/      ci.yml
```
