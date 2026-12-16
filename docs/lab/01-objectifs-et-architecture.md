# 01 — Objectifs et architecture

## Ce que le lab démontre

La **labellisation automatique** : l'étiquette de confidentialité est choisie d'après le **contenu** (types d'informations sensibles), sans attendre que l'utilisateur y pense. Microsoft Purview le fait de deux façons complémentaires, que le lab met en œuvre toutes les deux :

| | Dans Office (côté client) | Stratégies d'étiquetage automatique (côté service) |
| --- | --- | --- |
| Où | Word, Excel, PowerPoint, Outlook, pendant la saisie | Exchange (courriels envoyés ou reçus), OneDrive et SharePoint (fichiers enregistrés) |
| Comment | conditions portées par l'étiquette | stratégie `POL-ALB-*` + règles `RGL-ALB-*` |
| Effet | **recommander** ou **appliquer** l'étiquette ; l'utilisateur peut refuser | appliquer l'étiquette, sans interaction |
| Mise au point | aucune simulation | **simulation** obligatoire avant l'application |
| Configuration dans le lab | portail Purview (format non documenté en PowerShell), décrite dans `config/client` et contrôlée | Security & Compliance PowerShell, depuis `config/autolabel` |
| Tests | batterie `Set-FileLabel -AutoLabel` (B01 à B11), exercices | simulation, puis application, explorateur d'activités |

Le lab couvre aussi un **type d'information sensible personnalisé** (`LAB - Code projet sensible`, codes de la forme `PRJ-ABCD-1234`), à côté des types intégrés (cartes bancaires, IBAN, numéro de sécurité sociale, passeport français).

Il ne couvre **pas** : les classifieurs entraînables, la correspondance exacte de données (EDM), les empreintes de documents, l'analyse optique d'images, l'étiquette par défaut des bibliothèques SharePoint, la DLP, ni les mentions de protection réglementaires (Diffusion Restreinte et au-delà).

## Règles d'étiquetage

| Contenu | Office | Service |
| --- | --- | --- |
| au moins une carte bancaire, un IBAN, un numéro de sécurité sociale ou un numéro de passeport | **recommande** C2 - Confidentiel > Marquage uniquement | applique C2 - Confidentiel > **Tous les collaborateurs** (chiffré) — repli : Marquage uniquement |
| un code projet sensible, ou 10 numéros de sécurité sociale ou plus | **applique** C3 - Très confidentiel > Marquage uniquement | fichiers : C3 > Marquage uniquement ; courriels : C3 > **Destinataires spécifiques** (Ne pas transférer) — repli : Marquage uniquement |
| code projet dans l'objet d'un courriel | — | C3 > Destinataires spécifiques |
| rien de sensible | rien : C1 - Interne par défaut (documents), choix obligatoire (courriels) | rien |

Les deux côtés sont volontairement différents : dans Office, l'utilisateur garde la main (une recommandation pédagogique pour C2, une application automatique pour C3, sans chiffrement surprise) ; côté service, la protection s'applique sans lui, ce qui justifie le chiffrement.

Quand plusieurs règles correspondent, l'étiquette **la plus sensible** l'emporte (Export-RH.xlsx : C2 et C3 → C3). Aucun des deux mécanismes ne remplace une étiquette **choisie à la main** ; tous deux peuvent remplacer l'étiquette **par défaut** (C1).

## Flux

```mermaid
flowchart LR
    subgraph Admin["Poste d'administration"]
        S["scripts/*.ps1<br/>LabelDeploy + AutoLabelDeploy"]
        P["Portail Purview<br/>conditions Office"]
    end
    subgraph Tenant["Tenant Microsoft 365 / Bleu"]
        SCC["Purview (Security & Compliance)<br/>étiquettes LBL-*, POL-LBL-Pilote<br/>type LAB - Code projet sensible<br/>POL-ALB-* / RGL-ALB-*"]
        EXO["Exchange Online<br/>courriels en transit"]
        SPO["OneDrive / SharePoint<br/>fichiers au repos"]
        AUD["Audit, explorateur d'activités"]
    end
    subgraph Users["Groupe pilote"]
        O["Word, Excel, PowerPoint, Outlook"]
    end
    S -- "New-Label, New-LabelPolicy,<br/>New-DlpSensitiveInformationTypeRulePackage,<br/>New-AutoSensitivityLabelPolicy/Rule" --> SCC
    P -- "conditions des étiquettes" --> SCC
    SCC -- "étiquettes et conditions" --> O
    O -- "recommandée / appliquée" --> O
    SCC -- "stratégies (simulation → application)" --> EXO
    SCC -- "stratégies (simulation → application)" --> SPO
    O --> AUD
    EXO --> AUD
    SPO --> AUD
```

1. Les scripts créent (ou retrouvent) le groupe pilote, les étiquettes et leur stratégie de publication, puis importent le type personnalisé et créent les stratégies d'étiquetage automatique **en simulation**.
2. L'administrateur ajoute dans le portail les conditions Office des deux sous-étiquettes « Marquage uniquement ».
3. Les comptes pilotes voient les recommandations et les étiquetages automatiques dans Office ; leurs courriels et fichiers apparaissent dans les résultats de simulation.
4. Après lecture de la simulation, `Set-AutoLabelMode.ps1 -Mode Enable` passe les stratégies en application : le service étiquette réellement.

## Choix de conception

| Choix | Raison |
| --- | --- |
| Taxonomie, groupe pilote et stratégie de publication repris du lab manuel | les deux labs se déploient l'un sur l'autre sans conflit ; les objets existants ne sont pas modifiés |
| Simulation par défaut, et stratégies toujours créées en mode simulation | rien n'est écrit sans `-Apply`, et rien n'est étiqueté par le service sans un second geste explicite |
| Application refusée sans simulation préalable | la simulation est la seule façon de mesurer les faux positifs avant d'étiqueter |
| Exchange et OneDrive restreints au groupe pilote, SharePoint à un site nommé | un lab ne doit pas étiqueter les contenus des autres utilisateurs |
| Étiquette de repli par stratégie | le profil `marquage-seul` et un tenant sans Azure RMS gardent les mêmes stratégies |
| Étiquette par défaut C1 conservée | contourne le conflit documenté entre étiquetage obligatoire et étiquetage automatique dans Office |
| Préfixes `POL-ALB-`, `RGL-ALB-`, `LAB - ` | distinguer les objets du lab ; le retrait ne touche qu'eux |
| Documents d'essai à numéros fictifs mais valides (Luhn, modulo 97) | déclencher réellement les types intégrés sans aucune donnée réelle |
| Conditions Office décrites dans `config/client`, contrôlées par l'inventaire | leur format PowerShell n'est pas documenté : le dépôt ne l'écrit pas à l'aveugle |

---
[Sommaire](README.md) · [Prérequis →](02-prerequis.md)
