# Préparer la session de capture (captures et vidéos sur le tenant)

Les captures (`captures/Pxx-nn.png`) et les vidéos (`videos/Vxx.mp4`) sont réalisées sur le vrai tenant, depuis un PC Windows piloté par Claude (application Claude pour ordinateur, « utilisation de l'ordinateur »). Une fois déposées dans ces dossiers, `python3 docs/build_docs.py` et `node docs/pas-a-pas/build_word.js` les intègrent aux pas-à-pas Markdown et Word.

## Avant la session

| Élément | Attendu |
| --- | --- |
| Déploiement | `Deploy-AutoLabeling.ps1 -Apply` exécuté ; étiquettes visibles dans Office (jusqu'à 24 h) |
| Conditions Office | P03 fait et propagé (inventaire : `Conditions Office` à Présent) |
| Segments | A et B dans `GRP-ALB-Pilote`, C dans `GRP-LBL-Pilote` (lab manuel), H hors des deux ; ligne Segment à OK |
| Simulation | lancée au moins 12 heures avant P06 et P07, documents déposés et courriels envoyés pendant qu'elle tourne |
| Application | pour P07 et P08 (fin), stratégies passées en `Enable` plusieurs heures avant |
| Licences | E5 ou E5 Compliance pour A et B |
| PC Windows | Microsoft 365 Apps à jour connectées avec A ; second profil Windows ou second poste avec C pour P05 ; navigateur avec une fenêtre privée pour B ; client Purview Information Protection pour P09 |
| Documents d'essai | `tests/documents` copié sur le PC ; on travaille sur des copies |
| Enregistrement vidéo | Outil Capture d'écran de Windows 11 (mode vidéo) ou Clipchamp |
| Application Claude | ouverte, utilisation de l'ordinateur autorisée pour Word, Excel, PowerPoint, Outlook, le navigateur et l'outil Capture |

## Pendant la session

- Les connexions (mot de passe, MFA) sont faites par la personne devant le PC : Claude ne saisit aucun secret.
- Un sujet à la fois, P01 → P10 ; une vidéo par sujet, en suivant le plan du pas-à-pas.
- Aucune donnée réelle à l'écran : seulement les documents d'essai (numéros fictifs) et les comptes de test.
- Les envois de courriels se limitent aux comptes de test ; le passage en application (P10) est décidé par l'administrateur, pas fait d'office.
