# Labelisation_Automatique_M365_Bleu — lab de labellisation automatique

Lab de **labellisation automatique** avec les étiquettes de confidentialité Microsoft Purview, sur Microsoft 365 public ou sur **Bleu** (cloud de confiance). Il prolonge [Labelisation_Manuelle_M365_Bleu](https://github.com/Aldebarancloud/Labelisation_Manuelle_M365_Bleu) : même taxonomie C0 à C3, même groupe pilote, même stratégie de publication (C1 par défaut, étiquetage obligatoire, justification des baisses), mêmes garde-fous. Il y ajoute l'étiquetage d'après le contenu :

- **dans Office** (Word, Excel, PowerPoint, Outlook) : C2 **recommandée** sur des données personnelles ou bancaires, C3 **appliquée** sur un code projet sensible ou un fichier de masse ;
- **par le service** (Exchange, OneDrive, SharePoint) : trois stratégies d'étiquetage automatique, créées **en simulation**, passées en application après examen ;
- un **type d'information sensible personnalisé** (`LAB - Code projet sensible`), à côté des types intégrés (carte bancaire, IBAN, numéro de sécurité sociale, passeport).

## Documentation

| Page | Pour |
| --- | --- |
| [Objectifs et architecture](docs/lab/01-objectifs-et-architecture.md) | comprendre l'étiquetage automatique côté Office et côté service, les règles et les flux |
| [Prérequis](docs/lab/02-prerequis.md) | licences (E5 ou E5 Compliance), rôles, audit, SharePoint et OneDrive, comptes, délais |
| [Configuration déployée](docs/lab/03-configuration.md) | type sensible, stratégies, règles, conditions Office — générée depuis `config/` |
| [Déploiement](docs/lab/04-deploiement.md) | contrôler, simuler, appliquer, passer en application, retirer |
| [Exercices](docs/lab/05-exercices.md) | faire constater l'étiquetage automatique par les comptes pilotes |
| [Recette](docs/lab/06-recette.md) | matrice des résultats attendus, T01 à T22 — fiche Excel : [`docs/recette/Recette_Labellisation_Automatique.xlsx`](docs/recette/Recette_Labellisation_Automatique.xlsx) |
| [Exploitation et Bleu](docs/lab/07-exploitation-et-bleu.md) | dépanner, suivre, valider Bleu |
| [Pas-à-pas par sujet](docs/pas-a-pas/README.md) | P01 à P10, avec captures et vidéos d'usage — versions Word dans [`docs/pas-a-pas/word`](docs/pas-a-pas/word) |
| [Documents d'essai](tests/documents) | Word, Excel, PowerPoint, PDF à données fictives, modèles de courriels, matrice `attendus.json` |

## Ce qui est déployé

| Élément | Contenu |
| --- | --- |
| Groupe, étiquettes, publication | `GRP-LBL-Pilote`, étiquettes `LBL-C0` à `LBL-C3-Specifique`, `POL-LBL-Pilote` — repris du lab manuel, réutilisés s'ils existent |
| Type sensible | paquet `LAB-ALB Rule Pack` : `LAB - Code projet sensible` (`PRJ-ABCD-1234`, confiance 85 avec mot-clé de contexte) |
| `POL-ALB-C2-DonneesPerso` | carte, IBAN, numéro de sécurité sociale ou passeport → C2 > Tous les collaborateurs (chiffré) ; Exchange, OneDrive, SharePoint |
| `POL-ALB-C3-Fichiers` | code projet ou 10 numéros de sécurité sociale et plus → C3 > Marquage uniquement ; OneDrive, SharePoint |
| `POL-ALB-C3-Messagerie` | code projet (objet ou contenu) ou fichier de masse → C3 > Destinataires spécifiques (Ne pas transférer) ; Exchange |
| Conditions Office | C2 > Marquage uniquement recommandée, C3 > Marquage uniquement automatique — à configurer dans le portail ([P03](docs/pas-a-pas/P03-Configurer-l-etiquetage-automatique-dans-Office.md)), décrites dans `config/client` et contrôlées par l'inventaire |

| Profil | Usage |
| --- | --- |
| `complet` (par défaut) | 9 étiquettes, stratégies qui chiffrent (C2 Tous les collaborateurs, C3 Destinataires spécifiques) |
| `marquage-seul` | 6 étiquettes sans chiffrement : les stratégies appliquent leur **étiquette de repli** « Marquage uniquement » |

## Garde-fous

- **Simulation par défaut** : rien n'est écrit sans `-Apply`.
- **Stratégies toujours créées en simulation** ; l'application passe par `Set-AutoLabelMode.ps1 -Mode Enable`, refusée tant que la stratégie n'a pas été simulée.
- **Portée restreinte** : Exchange et OneDrive limités au groupe pilote, SharePoint aux sites passés en `-SharePointSiteUrl` ; « All » seul est refusé.
- **Étiquettes applicables seulement** : jamais une étiquette parente ; pour OneDrive et SharePoint, chiffrement par modèle sans expiration uniquement ; repli automatique si l'étiquette cible n'existe pas (profil sans chiffrement, Azure RMS inactif).
- **Idempotent** : un objet existant n'est pas modifié, sauf avec `-UpdateExisting` (le mode d'une stratégie n'est jamais changé par le déploiement).
- **Préfixes** `POL-ALB-`, `RGL-ALB-`, `LAB - ` : le retrait ne supprime que les objets du lab ; les étiquettes ne sont retirées qu'avec `-IncludeLabels`.
- **Aucune donnée de tenant** dans `config/` : domaine, site et groupe sont résolus à l'exécution. **Aucune donnée réelle** dans les documents d'essai : numéros fictifs calculés pour passer les contrôles (Luhn, modulo 97).

## Utilisation

Prérequis : PowerShell 7.2 ou plus récent, module `ExchangeOnlineManagement` 3.4 ou plus récent, licence d'étiquetage automatique.

```powershell
$site = 'https://contoso.sharepoint.com/sites/LabEtiquetage'

# 1. Contrôler le tenant (lecture seule)
./scripts/Test-AutoLabelTenant.ps1 -Cloud Bleu -UserPrincipalName admin@contoso.fr -OrganizationDomain contoso.fr -SharePointSiteUrl $site

# 2. Simuler, puis appliquer (stratégies créées en mode simulation)
./scripts/Deploy-AutoLabeling.ps1 -Auth Existing -OrganizationDomain contoso.fr -SharePointSiteUrl $site
./scripts/Deploy-AutoLabeling.ps1 -Auth Existing -OrganizationDomain contoso.fr -SharePointSiteUrl $site -Apply

# 3. Portail : conditions d'étiquetage Office (pas-à-pas P03) ; déposer les documents, envoyer les courriels de test

# 4. Preuve de configuration
./scripts/Get-AutoLabelInventory.ps1 -Auth Existing -OutputPath ./preuves

# 5. Batterie côté client (poste Windows, compte pilote, client Purview Information Protection)
powershell.exe -File .\scripts\Invoke-AutoLabelTestBattery.ps1 -InventoryPath .\preuves\inventaire-etiquettes-<date>.csv

# 6. Après lecture de la simulation : application (ou relance de la simulation)
./scripts/Set-AutoLabelMode.ps1 -Mode Enable -Auth Existing -Apply

# 7. Fin de lab (-IncludeLabels seulement si le lab manuel est terminé)
./scripts/Remove-AutoLabeling.ps1 -Auth Existing -Apply
```

`-Auth` : `Interactive` (par défaut), `Existing`, `Certificate`. `-Cloud` : `Bleu` (par défaut) ou `Global`.

## Points d'attention

- **Licence** : l'étiquetage automatique exige Microsoft 365 E5, E5 Compliance ou équivalent ; E3 et Business Premium ne suffisent pas.
- **Délais** : type personnalisé utilisable après environ une heure ; simulation jusqu'à 12 heures ; étiquetage des fichiers en plusieurs heures après l'application.
- **Étiquetage obligatoire** : il peut devancer l'étiquetage automatique dans Office ; l'étiquette par défaut C1 du lab évite ce conflit (documenté par Microsoft).
- **Bleu** : URI de Security & Compliance PowerShell à confirmer (voir le lab manuel) ; disponibilité de l'étiquetage automatique, des types français et du client Purview à valider — [points à confirmer](docs/lab/07-exploitation-et-bleu.md#bleu--points-à-confirmer).

## Tests

```powershell
pwsh ./tests/Invoke-OfflineSmokeTest.ps1      # sans dépendance : faux tenant et faux client en mémoire
Invoke-Pester ./tests                         # mêmes vérifications sous Pester (exécutées par le CI)
```

62 vérifications, pour chaque profil : simulation sans écriture ; type personnalisé importé en Unicode ; stratégies en simulation et règles rattachées ; portée pilote et site ; étiquette cible ou de repli ; SharePoint absent sans site ; second passage sans écriture ; mise à jour sans changement de mode ; passage en application refusé sans simulation ; retrait partiel et complet. Plus les garde-fous (mode Enable à la création, « All » sans restriction, étiquette parente, chiffrement utilisateur sur OneDrive, type inconnu, licence absente, audit désactivé, version du type non incrémentée) et la batterie sur un faux client qui lit **réellement** les documents d'essai (Luhn, modulo 97, clé INSEE) : chaque document déclenche exactement les types attendus, une étiquette manuelle remplacée ou un type personnalisé absent sont détectés.

La documentation générée (`docs/lab/03-configuration.md`, `docs/lab/06-recette.md`, pas-à-pas, fiche Excel) se met à jour par `python3 docs/build_docs.py` (et `node docs/pas-a-pas/build_word.js` pour les versions Word) ; le CI vérifie qu'elle correspond à `config/`. Les documents d'essai se régénèrent par `python3 tools/build_test_documents.py`.

## Arborescence

```
config/
  clouds.json, labels/, policies/   repris du lab manuel
  sit/                              type d'information sensible personnalisé (paquet de règles XML)
  autolabel/                        stratégies d'étiquetage automatique et leurs règles (paramètres des cmdlets)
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
