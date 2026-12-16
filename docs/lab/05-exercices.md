# 05 — Exercices utilisateurs

À dérouler une fois les étiquettes et les conditions Office visibles (voir [04 — Déploiement](04-deploiement.md)). Chaque exercice renvoie aux tests de la [recette](06-recette.md) et à un [pas-à-pas](../pas-a-pas/README.md). Travaillez toujours sur des **copies** des documents d'essai.

## Exercice 1 — Une recommandation (T05, T10 — P04)

1. Compte A : ouvrez une copie de `Fiche-client.docx` dans Word et modifiez une ligne.
2. Un bandeau recommande **C2 - Confidentiel > Marquage uniquement**. Cliquez **Afficher le contenu sensible** : Word montre l'IBAN et le numéro de carte détectés.
3. Acceptez : en-tête et pied de page C2 apparaissent. Sur une copie de `Dossier-salarie.docx`, ignorez la recommandation.
4. Dans Outlook, collez le numéro de sécurité sociale du modèle M6 dans un nouveau message : même recommandation.

## Exercice 2 — Une application automatique (T06, T07, T09 — P05)

1. Ouvrez une copie de `Compte-rendu-projet-ORION.docx`, modifiez, enregistrez : **C3 - Très confidentiel > Marquage uniquement** s'applique seule, avec une notification.
2. Nouveau document (C1 par défaut) : tapez « Point sur le projet PRJ-TEST-0001 ». C1 est remplacée par C3.
3. Faites de même avec `Export-RH.xlsx` (12 numéros de sécurité sociale) et `Comite-strategique-ORION.pptx`.

## Exercice 3 — Le choix de l'utilisateur prime (T08 — P05)

1. Nouveau document : choisissez vous-même **C0 - Public** (une justification est demandée).
2. Tapez un code projet : l'étiquette ne change pas. L'étiquetage automatique ne remplace jamais une étiquette posée à la main.

## Exercice 4 — Ce que le service aurait fait (T12 à T15 — P06, P07)

1. Pendant la simulation, déposez les documents d'essai dans votre OneDrive et dans le site du lab ; envoyez les courriels M1 à M4 à B.
2. L'administrateur ouvre les **éléments à examiner** de chaque stratégie : vos fichiers et messages y figurent, rien n'est encore étiqueté.
3. Le compte H dépose `Fiche-client.docx` dans son OneDrive et envoie M5 : rien n'apparaît pour lui.

## Exercice 5 — Ce que le service fait (T17 à T20 — P07, P08)

Après le passage en application :

1. Renvoyez M1 et M2 ; B constate l'étiquette C2 (chiffrée), puis C3 « Ne pas transférer ».
2. Dans la bibliothèque OneDrive, affichez la colonne **Sensibilité** : les fichiers portent les étiquettes de la matrice ; `Export-RH.xlsx` porte C3, pas C2 ; la copie étiquetée à la main en C1 reste en C1.

## Exercice 6 — Retrouver les traces (T21) — administrateur

Portail Purview, **explorateur d'activités**, activité *Étiquette de sensibilité appliquée*, filtrée sur les comptes pilotes : on y voit comment l'étiquette a été posée (manuellement, par défaut, automatiquement). En PowerShell :

```powershell
Search-UnifiedAuditLog -StartDate (Get-Date).AddDays(-1) -EndDate (Get-Date) -RecordType MipLabel -ResultSize 500 |
    Select-Object CreationDate, UserIds, Operations | Export-Csv ./preuves/audit-courriels.csv -NoTypeInformation -Encoding utf8 -Delimiter ';'
```

---
[← Déploiement](04-deploiement.md) · [Sommaire](README.md) · [Recette →](06-recette.md)
