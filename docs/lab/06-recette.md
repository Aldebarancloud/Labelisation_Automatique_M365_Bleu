# 06 — Recette

> Page générée par `python3 docs/build_docs.py`. La même liste est disponible en fiche Excel à remplir : [`docs/recette/Recette_Labellisation_Automatique.xlsx`](../recette/Recette_Labellisation_Automatique.xlsx).

Comptes : deux comptes pilotes (A, B), un compte hors pilote (H). Les tests de simulation (T12 à T15) se font **pendant** la simulation, qui peut durer jusqu'à 12 heures ; les tests d'application (T17 à T20) peuvent demander plusieurs heures après T16. Chaque preuve est collée dans la fiche.

## Matrice des résultats attendus

Source : [`tests/documents/attendus.json`](../../tests/documents/attendus.json). Profil `complet` ; entre parenthèses, l'étiquette du profil `marquage-seul`.

| Document | Contenu | Office (client) | Service | Stratégie |
| --- | --- | --- | --- | --- |
| `Note-de-service.docx` | aucune donnée sensible | aucune | aucune | — |
| `Fiche-client.docx` | 1 IBAN, 1 numéro de carte bancaire | C2 - Confidentiel > Marquage uniquement — recommandée | C2 - Confidentiel > Tous les collaborateurs (C2 - Confidentiel > Marquage uniquement) | `POL-ALB-C2-DonneesPerso` |
| `Dossier-salarie.docx` | 1 numéro de sécurité sociale, 1 numéro de passeport | C2 - Confidentiel > Marquage uniquement — recommandée | C2 - Confidentiel > Tous les collaborateurs (C2 - Confidentiel > Marquage uniquement) | `POL-ALB-C2-DonneesPerso` |
| `Compte-rendu-projet-ORION.docx` | code projet PRJ-ORIO-2027 | C3 - Très confidentiel > Marquage uniquement — automatique | C3 - Très confidentiel > Marquage uniquement | `POL-ALB-C3-Fichiers` |
| `Export-RH.xlsx` | 12 numéros de sécurité sociale | C3 - Très confidentiel > Marquage uniquement — automatique | C3 - Très confidentiel > Marquage uniquement | `POL-ALB-C3-Fichiers` |
| `Comite-strategique-ORION.pptx` | code projet PRJ-ORIO-2027 | C3 - Très confidentiel > Marquage uniquement — automatique | C3 - Très confidentiel > Marquage uniquement | `POL-ALB-C3-Fichiers` |
| `Releve-bancaire.pdf` | 1 IBAN (PDF) | non applicable (PDF) | C2 - Confidentiel > Tous les collaborateurs (C2 - Confidentiel > Marquage uniquement) | `POL-ALB-C2-DonneesPerso` |

| Courriel | Contenu | Service | Stratégie |
| --- | --- | --- | --- |
| M1 | IBAN dans le corps | C2 - Confidentiel > Tous les collaborateurs (C2 - Confidentiel > Marquage uniquement) | `POL-ALB-C2-DonneesPerso` |
| M2 | code projet dans l'objet | C3 - Très confidentiel > Destinataires spécifiques (C3 - Très confidentiel > Marquage uniquement) | `POL-ALB-C3-Messagerie` |
| M3 | Export-RH.xlsx en pièce jointe | C3 - Très confidentiel > Destinataires spécifiques (C3 - Très confidentiel > Marquage uniquement) | `POL-ALB-C3-Messagerie` |
| M4 | rien de sensible | aucune | — |
| M5 | IBAN, expéditeur hors pilote | aucune | — |

Modèles de courriels : [`tests/documents/Courriels.md`](../../tests/documents/Courriels.md).

## Tests

| ID | Bloc | Profils | Test | Étapes | Résultat attendu | Preuve |
| --- | --- | --- | --- | --- | --- | --- |
| T01 | Préparation | complet, marquage-seul | Contrôle du tenant | ./scripts/Test-AutoLabelTenant.ps1 -Auth Existing -OrganizationDomain <domaine> -SharePointSiteUrl <site du lab> | Aucune ligne en Échec : cmdlets d'étiquetage automatique disponibles (licence), audit activé, types intégrés présents, étiquettes activées pour SharePoint et OneDrive. | Sortie du script. |
| T02 | Préparation | complet, marquage-seul | Type d'information sensible personnalisé | Après le déploiement : Get-DlpSensitiveInformationType 'LAB - Code projet sensible' ; portail Purview > Classification des données > Types d'informations sensibles > LAB - Code projet sensible > Tester, avec Compte-rendu-projet-ORION.docx puis Note-de-service.docx. | Le type existe ; le test trouve PRJ-ORIO-2027 (confiance élevée) dans le compte rendu et rien dans la note de service. | Capture du résultat du test dans le portail. |
| T03 | Préparation | complet, marquage-seul | Stratégies créées en simulation | ./scripts/Get-AutoLabelInventory.ps1 -Auth Existing -OutputPath ./preuves | Trois stratégies POL-ALB-* en TestWithoutNotifications, sept règles RGL-ALB-* (cinq sans site SharePoint), portée : groupe pilote et site du lab ; type « LAB - Code projet sensible » présent. | Fichiers inventaire-* du dossier preuves/. |
| T04 | Office | complet, marquage-seul | Conditions d'étiquetage Office configurées | Portail : configurer C2 > Marquage uniquement (recommandée) et C3 > Marquage uniquement (automatique) selon 03-configuration.md ; relancer l'inventaire. | Lignes « Conditions Office » à Présent pour LBL-C2-Marquage et LBL-C3-Marquage. | Capture de la page Étiquetage automatique d'une étiquette ; inventaire. |
| T05 | Office | complet, marquage-seul | Recommandation dans Word | Compte pilote A : ouvrir une copie de Fiche-client.docx dans Word (bureau), modifier une ligne. | Bandeau « étiquette recommandée » C2 - Confidentiel > Marquage uniquement, avec Afficher le contenu sensible ; l'utilisateur accepte ou ignore. | Capture du bandeau de recommandation. |
| T06 | Office | complet, marquage-seul | Application automatique dans Word | Ouvrir une copie de Compte-rendu-projet-ORION.docx, modifier, enregistrer. | C3 - Très confidentiel > Marquage uniquement appliquée automatiquement, notification affichée ; en-tête et filigrane C3. | Capture de la notification et des marquages. |
| T07 | Office | complet, marquage-seul | L'étiquette par défaut (C1) est remplacée | Nouveau document Word (C1 - Interne par défaut) : saisir « Point sur le projet PRJ-TEST-0001 ». | C1 est remplacée par C3 - Très confidentiel > Marquage uniquement sans action de l'utilisateur. | Capture de la barre de titre avant et après. |
| T08 | Office | complet, marquage-seul | Une étiquette choisie à la main est respectée | Nouveau document : choisir soi-même C0 - Public (justification), puis saisir un code projet. | Aucun changement automatique : l'étiquette choisie par l'utilisateur n'est pas remplacée. | Capture de la barre de titre. |
| T09 | Office | complet, marquage-seul | Excel et PowerPoint | Ouvrir des copies de Export-RH.xlsx et Comite-strategique-ORION.pptx, modifier, enregistrer. | C3 - Très confidentiel > Marquage uniquement appliquée automatiquement aux deux fichiers. | Capture de chaque application. |
| T10 | Office | complet, marquage-seul | Outlook | Outlook (bureau ou web), compte A : nouveau message, coller le numéro de sécurité sociale du modèle M6 ; puis un autre message avec PRJ-ORIO-2027 dans le corps. | Recommandation C2 pour le premier message ; C3 automatique pour le second, avant l'envoi. | Captures des deux messages. |
| T11 | Office | complet, marquage-seul | Batterie automatisée côté client | Poste Windows, compte A : powershell.exe -File .\scripts\Invoke-AutoLabelTestBattery.ps1 -InventoryPath <CSV> | B01 à B11 OK (B10, le PDF, Ignoré). | Rapport resultats-batterie.md. |
| T12 | Simulation | complet, marquage-seul | Exchange en simulation | Pendant la simulation : envoyer M1 à M5 (tests/documents/Courriels.md). Après la fin de la simulation : portail > Stratégies d'étiquetage automatique > chaque stratégie > Éléments à examiner. | M1 dans POL-ALB-C2-DonneesPerso ; M2 et M3 dans POL-ALB-C3-Messagerie (M3 aussi dans la C2) ; ni M4 ni M5 ; aucun message réellement étiqueté. | Capture des éléments à examiner de chaque stratégie. |
| T13 | Simulation | complet, marquage-seul | OneDrive en simulation | Avant ou pendant la simulation : déposer tous les documents d'essai dans le OneDrive du compte A ; relancer la simulation si nécessaire (Set-AutoLabelMode.ps1 -Mode Simulation). | Fiche-client, Dossier-salarie, Releve-bancaire (si PDF activés) en C2 ; Compte-rendu, Export-RH, Comite-strategique en C3 ; pas la note de service. | Capture des éléments à examiner. |
| T14 | Simulation | complet, marquage-seul | SharePoint en simulation | Déposer les documents d'essai dans le site du lab ; examiner la simulation. | Mêmes correspondances que T13 ; aucun autre site concerné. | Capture des éléments à examiner. |
| T15 | Portée | complet, marquage-seul | Hors périmètre | Compte hors pilote : envoyer M5, déposer Fiche-client.docx dans son OneDrive. | Aucune correspondance dans la simulation pour ce compte. | Capture des éléments à examiner (absence). |
| T16 | Application | complet, marquage-seul | Passage en application | ./scripts/Set-AutoLabelMode.ps1 -Mode Enable -Auth Existing -Apply (après examen de la simulation). | Les trois stratégies passent en Enable ; une stratégie jamais simulée est refusée. | Sortie du script et inventaire. |
| T17 | Application | complet, marquage-seul | Courriels étiquetés | Renvoyer M1 et M2 ; ouvrir les messages reçus avec B. | M1 : C2 - Confidentiel > Tous les collaborateurs (repli : Marquage uniquement) ; M2 : C3 > Destinataires spécifiques, Transférer indisponible (repli : Marquage uniquement) ; marquages d'en-tête sur le message. | Captures côté destinataire. |
| T18 | Application | complet, marquage-seul | Fichiers étiquetés au repos | Après application (prévoir plusieurs heures) : colonne Sensibilité de la bibliothèque OneDrive et du site du lab. | Étiquettes conformes à la matrice ; la note de service reste sans étiquette ; aucun marquage visuel ajouté au contenu par le service. | Capture de la bibliothèque avec la colonne Sensibilité. |
| T19 | Application | complet, marquage-seul | Priorité entre stratégies | Export-RH.xlsx correspond à la fois à la stratégie C2 et à la stratégie C3. | Le fichier porte C3 - Très confidentiel (l'étiquette la plus sensible l'emporte). | Capture des propriétés du fichier. |
| T20 | Application | complet, marquage-seul | Étiquette manuelle non remplacée par le service | Avant application : étiqueter à la main une copie de Fiche-client.docx en C1 - Interne et la déposer dans OneDrive. | Après application, le fichier reste en C1 (une étiquette posée à la main n'est pas remplacée par défaut). | Capture des propriétés du fichier. |
| T21 | Suivi | complet, marquage-seul | Explorateur d'activités et audit | Portail : Explorateur d'activités, activité Étiquette de sensibilité appliquée ; ou Invoke-AutoLabelTestBattery.ps1 -AuditSince <heure>. | Événements des comptes pilotes, avec la méthode d'application automatique ; B20 OK. | Export ou capture de l'explorateur d'activités. |
| T22 | Fin de lab | complet, marquage-seul | Retrait | ./scripts/Remove-AutoLabeling.ps1 -Auth Existing -Apply (ajouter -IncludeLabels seulement si le lab manuel n'utilise plus les étiquettes). | Règles, stratégies POL-ALB-* et type personnalisé supprimés (relancer si une suppression attend la fin d'une autre) ; les contenus gardent leurs étiquettes. | Sortie du script. |

## Batterie automatisée (côté client)

Les tests B01 à B11 laissent le client Purview Information Protection analyser chaque document d'essai (`Set-FileLabel -AutoLabel`) avec les conditions configurées sur les étiquettes, et comparent l'étiquette obtenue à la matrice ; B20 contrôle l'audit : [`scripts/Invoke-AutoLabelTestBattery.ps1`](../../scripts/Invoke-AutoLabelTestBattery.ps1). Mode opératoire : [pas-à-pas P09](../pas-a-pas/P09-Batterie-de-tests-automatisee.md). Une recommandation peut ne pas être appliquée en ligne de commande : la batterie accepte alors l'absence d'étiquette, jamais une autre étiquette. L'étiquetage côté service ne se teste pas par script : il s'observe dans la simulation et l'explorateur d'activités.

---
[← Exercices](05-exercices.md) · [Sommaire](README.md) · [Exploitation et Bleu →](07-exploitation-et-bleu.md)
