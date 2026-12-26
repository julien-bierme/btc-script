# Politique de sécurité

## Versions supportées

Seule la branche principale (`main`) et le dernier tag de version publié bénéficient de correctifs de sécurité.

## Bonnes pratiques de déploiement

* Exécutez toujours le script sous un compte système dédié sans privilèges (`webjobs`) via le modèle d'unité `systemd` confiné (`ProtectSystem=strict`, `NoNewPrivileges=true`, `PrivateTmp=true`).
* Ne versionnez jamais vos fichiers `.conf` de production ni aucun fichier `secrets.env` dans un dépôt Git public.
* Appliquez les permissions minimales : `0750` sur le script (`root:webjobs`), `0640` sur la configuration et `0600` sur tout fichier de secret éventuel.
* En production derrière un pare-feu sortant, limitez le trafic sortant du compte d'exécution aux seuls endpoints HTTPS nécessaires (et à la résolution DNS).

## Signaler une vulnérabilité

Si vous découvrez une faille de sécurité (injection de commande, mauvaise gestion de chemin, fuite de privilèges), merci de ne pas ouvrir d'issue publique contenant un exploit actif. Utilisez l'onglet **Security Advisories** du dépôt ou contactez directement le mainteneur pour une divulgation coordonnée.
