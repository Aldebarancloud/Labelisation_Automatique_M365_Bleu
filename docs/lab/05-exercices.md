# 05 — Exercices utilisateurs

À dérouler une fois les étiquettes et les conditions Office visibles (voir [04 — Déploiement](04-deploiement.md)). Comptes : **A**, **B** dans `GRP-ALB-Pilote` (segment automatique), **C** dans `GRP-LBL-Pilote` (lab manuel), **H** hors des deux. Chaque exercice renvoie aux tests de la [recette](06-recette.md) et à un [pas-à-pas](../pas-a-pas/README.md). Travaillez toujours sur des **copies** des documents d'essai.

## Exercice 1 — Un niveau par projet (T05 à T07, T09 — P04, P05)

Compte A : ouvrez, modifiez et enregistrez une copie de chaque document.

| Document | Étiquette attendue |
| --- | --- |
| `Strategie-projet-Pegase.docx` | C3 > Restreint (liste fermée) — essayez d'imprimer : refusé ; envoyez-le à C : il ne peut pas l'ouvrir |
| `Comite-projet-Saturne.pptx`, `Export-RH.xlsx` | C3 > Détection automatique |
| `Compte-rendu-projet-Delta.docx`, `Fiche-client.docx`, `Dossier-salarie.docx` | C2 > Détection automatique |
| `Note-projet-Doliprane.docx` | C1 (par défaut, inchangée) |
| `Note-de-service.docx` | C1 : le mot « delta » sans contexte ne déclenche rien |

## Exercice 2 — Le choix de l'utilisateur prime (T08 — P04)

1. Nouveau document (C1 par défaut) : tapez « Point sur le projet Saturne ». C1 est remplacée par C3.
2. Nouveau document : choisissez vous-même **C0 - Public**, puis tapez la même phrase : l'étiquette ne change pas.

## Exercice 3 — Les deux segments côte à côte (T11, T15 — P05)

1. Le compte C refait l'exercice 1 avec les mêmes documents : aucune étiquette automatique, C choisit lui-même ; ni « Détection automatique » ni « Restreint » dans sa liste.
2. Placez les fenêtres de A et de C côte à côte : même contenu, deux résultats.
3. Dans Outlook, A puis C écrivent « Point sur le projet Saturne » (M10) : C3 pour A, rien pour C.

## Exercice 4 — Ce que le service aurait fait (T13 à T15 — P06, P07)

1. Pendant la simulation, A dépose les documents dans son OneDrive et dans le site du lab, et envoie M1 à M7 à B ; C et H envoient M9 et M8.
2. L'administrateur ouvre les **éléments à examiner** de chaque stratégie : une stratégie par niveau, les fichiers et messages de A y figurent, rien pour C ni H.

## Exercice 5 — Ce que le service fait (T17 à T20 — P07, P08)

Après le passage en application :

1. Renvoyez M1, M2 et M6 : B constate C2 chiffrée, C3 Restreint (Transférer indisponible), C1.
2. Bibliothèque OneDrive de A, colonne **Sensibilité** : un niveau par projet ; `Export-RH.xlsx` en C3 ; la copie étiquetée à la main en C1 reste en C1.

## Exercice 6 — Retrouver les traces (T21) — administrateur

Portail Purview, **explorateur d'activités**, activité *Étiquette de sensibilité appliquée*, comptes A, B et C : étiquetages automatiques pour A et B, manuels pour C. En PowerShell :

```powershell
Search-UnifiedAuditLog -StartDate (Get-Date).AddDays(-1) -EndDate (Get-Date) -RecordType MipLabel -ResultSize 500 |
    Select-Object CreationDate, UserIds, Operations | Export-Csv ./preuves/audit-courriels.csv -NoTypeInformation -Encoding utf8 -Delimiter ';'
```

---
[← Déploiement](04-deploiement.md) · [Sommaire](README.md) · [Recette →](06-recette.md)
