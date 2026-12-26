# Contribuer

Les contributions (correctifs de bugs, améliorations de robustesse, mise à jour d'endpoints) sont les bienvenues.

## Normes de code à respecter

Tout script ou fichier de configuration soumis doit respecter les règles suivantes :
* **100 % ASCII** dans le code, les commentaires et les messages CLI (aucun accent).
* **Style Allman en Bash :** `then`, `do` et `{` seuls sur la ligne suivante, indentation `2` espaces, largeur maximale `80` caractères.
* **Nommage :** variables en `MAJUSCULES_SNAKE_CASE`, fonctions préfixées en `FN_MAJUSCULES` documentées au format `shdoc` (`@description`, `@arg`, `@stdout`, `@exitcode`, `@example`).
* **Codes de retour :** conformes à `sysexits.h` (`EX_OK=0`, `EX_USAGE=64`, etc.).
* **Zéro donnée personnelle :** aucune adresse IP, aucun domaine privé, aucune clé API dans les commits.

## Vérifications obligatoires avant Pull Request

```bash
bash -n src/*
shellcheck --severity=error src/*.sh src/*.bash 2>/dev/null || true
