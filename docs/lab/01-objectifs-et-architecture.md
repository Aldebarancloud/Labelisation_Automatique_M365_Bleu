# 01 — Objectifs et architecture

## Ce que le lab démontre

La **labellisation automatique** : l'étiquette de confidentialité est choisie d'après le **contenu**, sans attendre que l'utilisateur y pense. Le lab la déploie sur un **segment** d'utilisateurs, `GRP-ALB-Pilote`, distinct du groupe du lab manuel (`GRP-LBL-Pilote`) : les deux labs tournent en parallèle, et un même document traité par un compte de chaque segment montre la différence.

Microsoft Purview étiquette automatiquement de deux façons complémentaires, mises en œuvre toutes les deux :

| | Dans Office (côté client) | Stratégies d'étiquetage automatique (côté service) |
| --- | --- | --- |
| Où | Word, Excel, PowerPoint, Outlook, pendant la saisie | Exchange (courriels envoyés ou reçus), OneDrive et SharePoint (fichiers enregistrés) |
| Comment | conditions portées par l'étiquette | stratégie `POL-ALB-*` + règles `RGL-ALB-*` |
| Effet | appliquer (ou recommander) l'étiquette | appliquer l'étiquette, sans interaction |
| Mise au point | aucune simulation | **simulation** obligatoire avant l'application |
| Configuration dans le lab | portail Purview (format non documenté en PowerShell), décrite dans `config/client` et contrôlée | Security & Compliance PowerShell, depuis `config/autolabel` |
| Tests | batterie `Set-FileLabel -AutoLabel` (B01 à B13), exercices | simulation, puis application, explorateur d'activités |

Il ne couvre **pas** : les classifieurs entraînables, la correspondance exacte de données (EDM), les empreintes de documents, l'étiquette par défaut des bibliothèques SharePoint, la DLP, ni les mentions de protection réglementaires.

## Règles d'étiquetage

Quatre projets portent un **nom de code**, chacun associé à un niveau, et quatre types d'informations sensibles personnalisés (`LAB - Projet …`) les reconnaissent quand un mot de contexte (« projet », « programme », « nom de code », « comité ») est proche :

| Contenu | Niveau | Office | Service |
| --- | --- | --- | --- |
| projet **Pégase** | le plus haut | C3 > **Restreint** : chiffré pour une liste fermée (un groupe), illisible hors liste même dans l'organisation ; ni impression, ni copie, ni transfert | C3 > Restreint |
| projet **Saturne**, ou 10 numéros de sécurité sociale et plus | C3 | C3 > Détection automatique | C3 > Détection automatique |
| projet **Delta**, ou une carte bancaire, un IBAN, un numéro de sécurité sociale, un passeport | C2 | C2 > Détection automatique | C2 > **Tous les collaborateurs** (chiffré) |
| projet **Doliprane** | C1 | — (C1 est déjà l'étiquette par défaut) | C1 - Interne : classe l'existant non étiqueté |
| rien de sensible (« delta » sans contexte compris) | — | C1 par défaut (documents), choix obligatoire (courriels) | rien |

Sans chiffrement (profil `marquage-seul`, Azure RMS inactif), Pégase et Delta reçoivent l'étiquette de repli « Détection automatique » de leur niveau.

Quand plusieurs règles correspondent, l'étiquette **la plus sensible** l'emporte (Export-RH.xlsx : C2 et C3 → C3). Aucun des deux mécanismes ne remplace une étiquette **choisie à la main** ; tous deux peuvent remplacer l'étiquette **par défaut** (C1).

## Deux segments

| | Lab manuel | Lab automatique |
| --- | --- | --- |
| Groupe | `GRP-LBL-Pilote` | `GRP-ALB-Pilote` |
| Publication | `POL-LBL-Pilote` : 9 étiquettes communes | `POL-LBL-PiloteAuto` : 9 communes + C2 > Détection automatique, C3 > Détection automatique, C3 > Restreint |
| Office | l'utilisateur choisit (C1 par défaut, obligatoire, justification) | idem, et les conditions des trois sous-étiquettes du segment |
| Service | rien | quatre stratégies, portées par le seul `GRP-ALB-Pilote` et le site du lab |

Les conditions Office sont portées par des étiquettes : les mettre sur des étiquettes communes les étendrait au lab manuel. Elles sont donc **uniquement** sur les trois sous-étiquettes publiées au segment automatique. Un compte ne doit jamais appartenir aux deux groupes (`Test-AutoLabelTenant.ps1` le contrôle).

## Flux

```mermaid
flowchart LR
    subgraph Admin["Poste d'administration"]
        S["scripts/*.ps1<br/>LabelDeploy + AutoLabelDeploy"]
        P["Portail Purview<br/>conditions Office"]
    end
    subgraph Tenant["Tenant Microsoft 365 / Bleu"]
        SCC["Purview<br/>étiquettes LBL-*<br/>POL-LBL-Pilote (lab manuel)<br/>POL-LBL-PiloteAuto<br/>types LAB - Projet …<br/>POL-ALB-* / RGL-ALB-*"]
        EXO["Exchange Online"]
        SPO["OneDrive / SharePoint"]
        AUD["Audit, explorateur d'activités"]
    end
    subgraph Seg["Segments"]
        A["GRP-ALB-Pilote<br/>Office : étiquetage automatique"]
        M["GRP-LBL-Pilote<br/>Office : étiquetage manuel"]
    end
    S --> SCC
    P -- "conditions sur -Auto, -Restreint" --> SCC
    SCC -- "POL-LBL-PiloteAuto" --> A
    SCC -- "POL-LBL-Pilote" --> M
    SCC -- "stratégies (simulation → application),<br/>portée GRP-ALB-Pilote" --> EXO
    SCC -- "idem + site du lab" --> SPO
    A --> AUD
    M --> AUD
    EXO --> AUD
    SPO --> AUD
```

1. Les scripts créent (ou retrouvent) les étiquettes communes, créent `GRP-ALB-Pilote`, les trois sous-étiquettes du segment et `POL-LBL-PiloteAuto`, puis importent les types des projets et créent les stratégies d'étiquetage automatique **en simulation**.
2. L'administrateur ajoute dans le portail les conditions Office des trois sous-étiquettes.
3. Les comptes du segment automatique voient leurs documents étiquetés dans Office ; leurs courriels et fichiers apparaissent dans la simulation. Les comptes du lab manuel ne voient rien de tout cela.
4. Après lecture de la simulation, `Set-AutoLabelMode.ps1 -Mode Enable` passe les stratégies en application.

## Choix de conception

| Choix | Raison |
| --- | --- |
| Segment et stratégie de publication propres au lab | faire tourner les deux labs en parallèle et comparer |
| Conditions Office sur des sous-étiquettes du segment | les conditions vivent sur l'étiquette : sur une étiquette commune, elles toucheraient le lab manuel |
| Un type sensible par projet, confiance élevée exigée | « Delta » est un mot courant : le nom de code seul ne suffit pas |
| Une stratégie par niveau | une stratégie n'applique qu'une étiquette ; la plus sensible l'emporte |
| C3 > Restreint chiffré par modèle pour une liste fermée (un groupe) | réserver Pégase à une liste de personnes, y compris sur OneDrive et SharePoint, où le service ne peut pas appliquer C3 > Destinataires spécifiques (liste choisie par l'utilisateur) |
| Simulation par défaut, stratégies créées en simulation, application refusée sans simulation | rien n'est étiqueté sans deux gestes explicites |
| Étiquette de repli par stratégie | le profil `marquage-seul` et un tenant sans Azure RMS gardent les mêmes stratégies |
| Étiquette par défaut C1 conservée | contourne le conflit documenté entre étiquetage obligatoire et étiquetage automatique dans Office |
| Contrôle de l'ordre des étiquettes | des sous-étiquettes ajoutées après le lab manuel doivent rester sous leur parent |
| Retrait qui conserve les étiquettes publiées par le lab manuel | retirer un lab ne casse pas l'autre |

---
[Sommaire](README.md) · [Prérequis →](02-prerequis.md)
