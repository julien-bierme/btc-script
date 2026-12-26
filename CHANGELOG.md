# Changelog

Toutes les modifications notables de `btc-script` sont documentées dans ce fichier.

## [2.0.0] - 2026-12-22

### Ajouté
* Séparation complète code générique (`TRACKER_HIVER_CRYPTO.sh`), configuration (`TRACKER_HIVER_CRYPTO.conf.example`) et secrets API (`secrets.env` en `0600`).
* Modèles d'unités `systemd` confinées (`webjob-btc.service.example` et `webjob-btc.timer` à `12:00` et `18:00` CET).
* Tableau de bord statique autonome `WEB/btc.html` (ECharts) avec politique CSP dédiée.
* Fallback automatique CoinMetrics (algorithme de Welford) si BGeometrics échoue.
* Sauvegarde rotative 30 jours dans `SAUVEGARDES_1MOIS/`.

### Modifié
* Décalage des exécutions quotidiennes de `08:00` à `12:00` et `18:00` (idempotent) pour absorber le délai de consolidation de la bougie UTC `D-1` sur Yahoo Finance et MVRV.
