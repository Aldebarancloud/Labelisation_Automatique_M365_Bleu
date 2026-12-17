# 06 — Recette

> Page générée par `python3 docs/build_docs.py`. La même liste est disponible en fiche Excel à remplir : [`docs/recette/Recette_Labellisation_Automatique.xlsx`](../recette/Recette_Labellisation_Automatique.xlsx).

Comptes : A et B dans `GRP-ALB-Pilote` (segment automatique), C dans `GRP-LBL-Pilote` (lab manuel, pour comparer), H hors pilote. Les tests de simulation (T13 à T15) se font **pendant** la simulation, qui peut durer jusqu'à 12 heures ; les tests d'application (T17 à T20) peuvent demander plusieurs heures après T16. Chaque preuve est collée dans la fiche.

## Matrice des résultats attendus

Source : [`tests/documents/attendus.json`](../../tests/documents/attendus.json). Pour un compte du segment automatique, profil `complet` ; entre parenthèses, l'étiquette du profil `marquage-seul`. Pour un compte du lab manuel : aucune étiquette automatique.

| Document | Contenu | Office (client) | Service | Stratégie |
| --- | --- | --- | --- | --- |
| `Note-de-service.docx` | aucune donnée sensible (« delta » sans contexte) | aucune | aucune | — |
| `Fiche-client.docx` | 1 IBAN, 1 numéro de carte bancaire | C2 - Confidentiel > Détection automatique — automatique | C2 - Confidentiel > Tous les collaborateurs (C2 - Confidentiel > Détection automatique) | `POL-ALB-C2-Delta` |
| `Dossier-salarie.docx` | 1 numéro de sécurité sociale, 1 numéro de passeport | C2 - Confidentiel > Détection automatique — automatique | C2 - Confidentiel > Tous les collaborateurs (C2 - Confidentiel > Détection automatique) | `POL-ALB-C2-Delta` |
| `Note-projet-Doliprane.docx` | projet Doliprane | aucune | C1 - Interne | `POL-ALB-C1-Doliprane` |
| `Compte-rendu-projet-Delta.docx` | projet Delta | C2 - Confidentiel > Détection automatique — automatique | C2 - Confidentiel > Tous les collaborateurs (C2 - Confidentiel > Détection automatique) | `POL-ALB-C2-Delta` |
| `Comite-projet-Saturne.pptx` | projet Saturne | C3 - Très confidentiel > Détection automatique — automatique | C3 - Très confidentiel > Détection automatique | `POL-ALB-C3-Saturne` |
| `Export-RH.xlsx` | 12 numéros de sécurité sociale | C3 - Très confidentiel > Détection automatique — automatique | C3 - Très confidentiel > Détection automatique | `POL-ALB-C3-Saturne` |
| `Strategie-projet-Pegase.docx` | projet Pégase | C3 - Très confidentiel > Restreint (liste fermée) — automatique (C3 - Très confidentiel > Détection automatique) | C3 - Très confidentiel > Restreint (liste fermée) (C3 - Très confidentiel > Détection automatique) | `POL-ALB-C3-Pegase` |
| `Releve-bancaire.pdf` | 1 IBAN (PDF) | non applicable (PDF) | C2 - Confidentiel > Tous les collaborateurs (C2 - Confidentiel > Détection automatique) | `POL-ALB-C2-Delta` |

| Courriel | Contenu | Service | Stratégie |
| --- | --- | --- | --- |
| M1 | IBAN dans le corps | C2 - Confidentiel > Tous les collaborateurs (C2 - Confidentiel > Détection automatique) | `POL-ALB-C2-Delta` |
| M2 | projet Pégase dans l'objet | C3 - Très confidentiel > Restreint (liste fermée) (C3 - Très confidentiel > Détection automatique) | `POL-ALB-C3-Pegase` |
| M3 | Export-RH.xlsx en pièce jointe | C3 - Très confidentiel > Détection automatique | `POL-ALB-C3-Saturne` |
| M4 | projet Saturne dans l'objet | C3 - Très confidentiel > Détection automatique | `POL-ALB-C3-Saturne` |
| M5 | projet Delta dans le corps | C2 - Confidentiel > Tous les collaborateurs (C2 - Confidentiel > Détection automatique) | `POL-ALB-C2-Delta` |
| M6 | projet Doliprane dans le corps | C1 - Interne | `POL-ALB-C1-Doliprane` |
| M7 | rien de sensible | aucune | — |
| M8 | IBAN, expéditeur hors pilote | aucune | — |
| M9 | projet Pégase, expéditeur du lab manuel (GRP-LBL-Pilote) | aucune | — |

Modèles de courriels : [`tests/documents/Courriels.md`](../../tests/documents/Courriels.md).

## Tests

| ID | Bloc | Profils | Test | Étapes | Résultat attendu | Preuve |
| --- | --- | --- | --- | --- | --- | --- |
| T01 | Préparation | complet, marquage-seul | Contrôle du tenant | ./scripts/Test-AutoLabelTenant.ps1 -Auth Existing -OrganizationDomain <domaine> -SharePointSiteUrl <site du lab automatique> | Aucune ligne en Échec : cmdlets d'étiquetage automatique disponibles (licence), audit activé, types intégrés présents, étiquettes activées pour SharePoint et OneDrive, segment GRP-ALB-Pilote distinct de GRP-LBL-Pilote (aucun compte commun). | Sortie du script. |
| T02 | Préparation | complet, marquage-seul | Types sensibles des projets | Après le déploiement : Get-DlpSensitiveInformationType 'LAB - Projet*' ; portail Purview > Classification des données > Types d'informations sensibles > LAB - Projet Pégase > Tester, avec Strategie-projet-Pegase.docx ; LAB - Projet Delta avec Compte-rendu-projet-Delta.docx puis Note-de-service.docx. | Quatre types présents ; Pégase et Delta trouvés en confiance élevée dans leurs documents ; le « delta » de la note de service seulement en confiance moyenne, donc ignoré par les règles (confiance 85 exigée). | Capture des résultats de test dans le portail. |
| T03 | Préparation | complet, marquage-seul | Segment et stratégies créés | ./scripts/Get-AutoLabelInventory.ps1 -Auth Existing -OutputPath ./preuves | POL-LBL-PiloteAuto publie 12 étiquettes (8 en marquage-seul) à GRP-ALB-Pilote ; POL-LBL-Pilote du lab manuel inchangée ; quatre stratégies POL-ALB-* en TestWithoutNotifications, seize règles (douze sans site SharePoint) ; ordre des étiquettes OK. | Fichiers inventaire-* du dossier preuves/. |
| T04 | Office | complet, marquage-seul | Conditions d'étiquetage Office configurées | Portail : configurer C2 > Détection automatique, C3 > Détection automatique et C3 > Restreint selon 03-configuration.md ; relancer l'inventaire. | Lignes « Conditions Office » à Présent (C3 > Restreint Ignoré en marquage-seul). | Capture de la page Étiquetage automatique d'une étiquette ; inventaire. |
| T05 | Office | complet, marquage-seul | Projet Delta et données personnelles (C2) | Compte A : ouvrir des copies de Compte-rendu-projet-Delta.docx et de Fiche-client.docx dans Word, modifier, enregistrer. | C2 - Confidentiel > Détection automatique appliquée, notification affichée ; en-tête et pied de page C2. | Capture de la notification et des marquages. |
| T06 | Office | complet, marquage-seul | Projet Saturne dans PowerPoint, fichier de masse dans Excel (C3) | Ouvrir des copies de Comite-projet-Saturne.pptx et Export-RH.xlsx, modifier, enregistrer. | C3 - Très confidentiel > Détection automatique appliquée aux deux fichiers ; en-tête et filigrane C3. | Capture de chaque application. |
| T07 | Office | complet, marquage-seul | Projet Pégase : le plus haut niveau | Ouvrir une copie de Strategie-projet-Pegase.docx, modifier, enregistrer ; essayer d'imprimer et de copier un paragraphe ; envoyer le document à B puis à C. | C3 - Très confidentiel > Restreint (liste fermée) appliquée automatiquement ; impression et copie impossibles ; envoyé à C (hors liste), le document ne s'ouvre pas. En marquage-seul : C3 > Détection automatique. | Capture de l'étiquette et de l'impression refusée. |
| T08 | Office | complet, marquage-seul | Étiquette par défaut remplacée, choix manuel respecté | Nouveau document (C1 par défaut) : saisir « Point sur le projet Saturne ». Puis nouveau document : choisir soi-même C0 - Public, saisir la même phrase. | Premier document : C1 remplacée par C3 > Détection automatique. Second : C0 conservée (un choix manuel n'est jamais remplacé). | Captures de la barre de titre. |
| T09 | Office | complet, marquage-seul | Projet Doliprane et faux positif | Ouvrir des copies de Note-projet-Doliprane.docx et Note-de-service.docx, modifier, enregistrer. | Aucun changement : Doliprane relève de C1, déjà l'étiquette par défaut ; « delta » sans contexte ne déclenche rien. | Capture de la barre de titre. |
| T10 | Office | complet, marquage-seul | Outlook | Outlook, compte A : nouveau message avec « Point sur le projet Saturne » dans le corps (modèle M10). | C3 > Détection automatique appliquée avant l'envoi. | Capture du message. |
| T11 | Comparaison | complet, marquage-seul | Même scénario dans le lab manuel | Compte C (GRP-LBL-Pilote) : refaire T05, T07 et T10 avec les mêmes documents. | Aucune étiquette automatique : C choisit lui-même (étiquetage obligatoire du lab manuel) ; « Détection automatique » et « Restreint » ne lui sont pas proposées. | Captures côte à côte A / C. |
| T12 | Office | complet, marquage-seul | Batterie automatisée côté client | Poste Windows, compte A : powershell.exe -File .\scripts\Invoke-AutoLabelTestBattery.ps1 -InventoryPath <CSV> | B01 à B13 OK (B12, le PDF, Ignoré). | Rapport resultats-batterie.md. |
| T13 | Simulation | complet, marquage-seul | Exchange en simulation | Pendant la simulation : envoyer M1 à M9 (tests/documents/Courriels.md). Après la fin : portail > Stratégies d'étiquetage automatique > chaque stratégie > Éléments à examiner. | M1 et M5 dans POL-ALB-C2-Delta ; M2 dans POL-ALB-C3-Pegase ; M3 et M4 dans POL-ALB-C3-Saturne ; M6 dans POL-ALB-C1-Doliprane ; ni M7, ni M8, ni M9. | Capture des éléments à examiner de chaque stratégie. |
| T14 | Simulation | complet, marquage-seul | OneDrive et SharePoint en simulation | Avant ou pendant la simulation : déposer les documents d'essai dans le OneDrive de A et dans le site du lab ; relancer la simulation si nécessaire (Set-AutoLabelMode.ps1 -Mode Simulation). | Correspondances conformes à la matrice ; pas la note de service. | Capture des éléments à examiner. |
| T15 | Comparaison | complet, marquage-seul | Hors segment | Comptes C (lab manuel) et H : déposer Strategie-projet-Pegase.docx dans leur OneDrive ; envoyer M9 et M8. | Aucune correspondance pour ces comptes : seul le segment GRP-ALB-Pilote est concerné. | Capture des éléments à examiner (absence). |
| T16 | Application | complet, marquage-seul | Passage en application | ./scripts/Set-AutoLabelMode.ps1 -Mode Enable -Auth Existing -Apply (après examen de la simulation). | Les quatre stratégies passent en Enable ; une stratégie jamais simulée est refusée. | Sortie du script et inventaire. |
| T17 | Application | complet, marquage-seul | Courriels étiquetés | Renvoyer M1, M2 et M6 ; ouvrir les messages reçus avec B. | M1 : C2 > Tous les collaborateurs (repli : Détection automatique) ; M2 : C3 > Restreint, transfert, impression et copie impossibles, illisible pour C dans la variante hors liste (repli : Détection automatique) ; M6 : C1 - Interne. | Captures côté destinataire. |
| T18 | Application | complet, marquage-seul | Fichiers étiquetés au repos | Après application (prévoir plusieurs heures) : colonne Sensibilité de la bibliothèque OneDrive de A et du site du lab. | Étiquettes conformes à la matrice : Pégase en C3 Restreint, Saturne et Export-RH en C3, Delta et données personnelles en C2, Doliprane en C1 ; note de service sans étiquette ; aucun marquage visuel ajouté par le service. | Capture de la bibliothèque avec la colonne Sensibilité. |
| T19 | Application | complet, marquage-seul | Priorité entre stratégies | Export-RH.xlsx correspond aux stratégies C2 (données personnelles) et C3 (fichier de masse). | Le fichier porte C3 > Détection automatique (l'étiquette la plus sensible l'emporte). | Capture des propriétés du fichier. |
| T20 | Application | complet, marquage-seul | Étiquette manuelle non remplacée par le service | Avant application : étiqueter à la main une copie de Compte-rendu-projet-Delta.docx en C1 - Interne et la déposer dans OneDrive. | Après application, le fichier reste en C1. | Capture des propriétés du fichier. |
| T21 | Suivi | complet, marquage-seul | Explorateur d'activités et audit | Portail : Explorateur d'activités, activité Étiquette de sensibilité appliquée, comptes A, B et C ; ou Invoke-AutoLabelTestBattery.ps1 -AuditSince <heure>. | Étiquetages automatiques pour A et B seulement ; pour C, des étiquetages manuels. B20 OK. | Export ou capture de l'explorateur d'activités. |
| T22 | Fin de lab | complet, marquage-seul | Retrait sans toucher au lab manuel | ./scripts/Remove-AutoLabeling.ps1 -Auth Existing -Apply -IncludeLabels | Règles, stratégies POL-ALB-*, types sensibles, POL-LBL-PiloteAuto et sous-étiquettes du segment supprimés ; étiquettes communes « Conservé » tant que le lab manuel les publie ; POL-LBL-Pilote intacte. | Sortie du script. |

## Batterie automatisée (côté client)

Les tests B01 à B13 laissent le client Purview Information Protection analyser chaque document d'essai (`Set-FileLabel -AutoLabel`) avec les conditions configurées sur les étiquettes, et comparent l'étiquette obtenue à la matrice ; B20 contrôle l'audit : [`scripts/Invoke-AutoLabelTestBattery.ps1`](../../scripts/Invoke-AutoLabelTestBattery.ps1). Mode opératoire : [pas-à-pas P09](../pas-a-pas/P09-Batterie-de-tests-automatisee.md). Elle se lance avec un compte du segment automatique ; l'étiquette attendue est celle du profil complet si elle est publiée, sinon l'étiquette de repli. L'étiquetage côté service ne se teste pas par script : il s'observe dans la simulation et l'explorateur d'activités.

---
[← Exercices](05-exercices.md) · [Sommaire](README.md) · [Exploitation et Bleu →](07-exploitation-et-bleu.md)
