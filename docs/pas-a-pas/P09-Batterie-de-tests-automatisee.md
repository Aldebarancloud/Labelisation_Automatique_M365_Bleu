# P09 — Batterie de tests automatisée

**Objectif** : Laisser le client Purview Information Protection analyser tous les documents d'essai avec les conditions des étiquettes et comparer à la matrice, en une commande.

**Tests de recette** : T12, T21  
**Comptes** : Administrateur (inventaire), Compte A (batterie)  
**Documents d'essai** : tous les documents de tests/documents

## Étapes

1. Administrateur : ./scripts/Get-AutoLabelInventory.ps1 -Auth Existing -OutputPath ./preuves

    Résultat attendu : CSV inventaire-etiquettes-* (GUID des étiquettes) dans preuves/.

    _Capture P09-01 à insérer_

2. Poste Windows, compte A : installer le client Microsoft Purview Information Protection.

    Résultat attendu : Module PurviewInformationProtection disponible dans Windows PowerShell.

3. powershell.exe -File .\scripts\Invoke-AutoLabelTestBattery.ps1 -InventoryPath <CSV>

    Résultat attendu : B01 à B13 : Pégase en C3 Restreint, Saturne et Export-RH en C3, Delta et données personnelles en C2, Doliprane et note de service sans étiquette, étiquette manuelle conservée.

    _Capture P09-02 à insérer_

4. 30 à 90 minutes plus tard, après Connect-ExchangeOnline : relancer avec -AuditSince '<heure de début>'.

    Résultat attendu : B20 : événements d'étiquetage du compte A.

    _Capture P09-03 à insérer_

## Vidéo d'usage

V09 — à enregistrer sur le tenant, durée visée 1 min 30. Plan :

1. Inventaire
2. Lancement de la batterie
3. Résultats B01 à B13
4. Rapport Markdown

## Points d'attention

- Lancée avec le compte C (lab manuel), la batterie passe des tests en KO : les documents restent sans étiquette, car les conditions sont portées par des étiquettes qui ne lui sont pas publiées. C'est le résultat attendu pour la comparaison.
- Sur Bleu, la prise en charge du client Purview Information Protection est à confirmer (B01 le signale).

---
[Sommaire des pas-à-pas](README.md) · [Dossier du lab](../lab/README.md)
