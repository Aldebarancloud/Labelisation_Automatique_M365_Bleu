# Références

Documentation Microsoft Learn utilisée pour le lab :

- Étiquetage automatique — [Automatically apply a sensitivity label to Microsoft 365 data](https://learn.microsoft.com/purview/apply-sensitivity-label-automatically) (comparaison client / service, prérequis, simulation, priorité, remplacement des étiquettes, PowerShell)
- Cmdlets — [New-AutoSensitivityLabelPolicy](https://learn.microsoft.com/powershell/module/exchangepowershell/new-autosensitivitylabelpolicy), [Set-AutoSensitivityLabelPolicy](https://learn.microsoft.com/powershell/module/exchangepowershell/set-autosensitivitylabelpolicy) (`-Mode`, `-StartSimulation`), [New-AutoSensitivityLabelRule](https://learn.microsoft.com/powershell/module/exchangepowershell/new-autosensitivitylabelrule)
- Types d'informations sensibles — [Create a custom sensitive information type using PowerShell](https://learn.microsoft.com/purview/sit-create-a-custom-sensitive-information-type-in-scc-powershell), [Remove a custom sensitive information type](https://learn.microsoft.com/purview/sit-remove-a-custom-sensitive-information-type-in-powershell), [Sensitive information type entity definitions](https://learn.microsoft.com/purview/sit-sensitive-information-type-entity-definitions) (France social security number (INSEE), France passport number, IBAN, credit card number)
- Office — [Manage sensitivity labels in Office apps](https://learn.microsoft.com/purview/sensitivity-labels-office-apps) (étiquetage obligatoire et étiquetage automatique, étiquette par défaut)
- SharePoint et OneDrive — [Enable sensitivity labels for files in SharePoint and OneDrive](https://learn.microsoft.com/purview/sensitivity-labels-sharepoint-onedrive-files)
- Client — [Set-FileLabel](https://learn.microsoft.com/powershell/module/purviewinformationprotection/set-filelabel) (`-AutoLabel`)
- Dépannage — [Resolve issues with auto-labeling policies](https://learn.microsoft.com/troubleshoot/microsoft-365/purview/sensitivity-labels/troubleshoot-auto-labeling-policies)

Lab de référence : [Labelisation_Manuelle_M365_Bleu](https://github.com/Aldebarancloud/Labelisation_Manuelle_M365_Bleu) (taxonomie, connexion à Bleu, module LabelDeploy).

---
[← Exploitation et Bleu](07-exploitation-et-bleu.md) · [Sommaire](README.md)
