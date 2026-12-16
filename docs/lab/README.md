# Lab — labellisation automatique sur Microsoft 365 / Bleu

Ce dossier accompagne le code du dépôt : il explique ce que le lab déploie, comment le dérouler et comment le recetter. Le lab prolonge [Labelisation_Manuelle_M365_Bleu](https://github.com/Aldebarancloud/Labelisation_Manuelle_M365_Bleu) : même taxonomie C0 à C3, même groupe pilote, mêmes garde-fous.

| Page | Pour |
| --- | --- |
| [01 — Objectifs et architecture](01-objectifs-et-architecture.md) | comprendre les deux étiquetages automatiques (Office et service) et leurs flux |
| [02 — Prérequis](02-prerequis.md) | préparer licences, rôles, audit, SharePoint et OneDrive, comptes et postes |
| [03 — Configuration déployée](03-configuration.md) | lire le type sensible, les stratégies, les règles et les conditions Office, générée depuis `config/` |
| [04 — Déploiement](04-deploiement.md) | contrôler, simuler, appliquer, passer en application, retirer |
| [05 — Exercices](05-exercices.md) | faire constater l'étiquetage automatique par les comptes pilotes |
| [06 — Recette](06-recette.md) | matrice des résultats attendus, tests T01 à T22, batterie B01 à B20 |
| [07 — Exploitation et Bleu](07-exploitation-et-bleu.md) | suivre, dépanner, lister ce qui reste à confirmer sur Bleu |
| [Pas-à-pas par sujet](../pas-a-pas/README.md) | P01 à P10, avec captures, vidéos d'usage et versions Word |
| [Références](references.md) | documentation Microsoft utilisée |

Le code fait foi : si une page et `config/` divergent, `config/` gagne, et les pages 03 et 06 se régénèrent par `python3 docs/build_docs.py`.
