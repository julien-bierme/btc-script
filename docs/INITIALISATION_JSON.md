# Initialisation de `MASTER_DATA.json` et intégration Web

## 1. Squelette minimal de `MASTER_DATA.json`

Avant la toute première exécution de `TRACKER_HIVER_CRYPTO.sh`, créez le fichier initial dans votre `DOSSIER_SCRIPT` (`/var/lib/webjobs/btc-script/MASTER_DATA.json`) ainsi que le fichier publié cible (`/var/www/html/MASTER_DATA.json`) :

```json
{
  "meta": {
    "derniere_maj": "",
    "ath_eur": 106538.16
  },
  "historique": []
}
```

_(Adaptez `ath_eur` au dernier sommet historique BTC/EUR connu ; le script mettra automatiquement à jour ce champ à chaque nouveau record détecté.)_

Initialisation des droits recommandés :

```shell
sudo chown webjobs:webjobs /var/lib/webjobs/btc-script/MASTER_DATA.json
sudo chmod 0640 /var/lib/webjobs/btc-script/MASTER_DATA.json
sudo cp /var/lib/webjobs/btc-script/MASTER_DATA.json /var/www/html/MASTER_DATA.json
sudo chown webjobs:www-data /var/www/html/MASTER_DATA.json
sudo chmod 0640 /var/www/html/MASTER_DATA.json
```

## 2. Déploiement de la page statique `WEB/btc.html`

Copiez `WEB/btc.html` dans votre racine web statique (`/var/www/html/btc.html`), au même niveau que `MASTER_DATA.json`.

> **Note Content-Security-Policy (CSP) :** `WEB/btc.html` charge la bibliothèque graphique **ECharts 5.5.0** depuis `https://cdn.jsdelivr.net`. Si votre serveur web impose une CSP stricte au niveau HTTP, autorisez `https://cdn.jsdelivr.net` dans `script-src` ou hébergez `echarts.min.js` en local à côté de `btc.html`.