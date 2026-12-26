# Tracker Hiver Crypto (`btc-script`)

![Architecture](https://img.shields.io/badge/Architecture-Docs--as--Code%20%7C%20SSOT-0f62fe)
![Securite](https://img.shields.io/badge/Securite-Zero--Trust%20%7C%20Fail--Closed-198038)
![Stack](https://img.shields.io/badge/Stack-Bash%20%7C%20Ansible%20%7C%20Forgejo%20CI-393939)
![Licence](https://img.shields.io/badge/Licence-MIT-blue)

Un tracker 100 % statique et auto-hébergé permettant de détecter les zones d'accumulation long terme sur le Bitcoin (les « hivers cryptos ») à partir de métriques on-chain et macro-économiques, sans base de données ni backend exposé.

==🔴**Démo journalière**== : **[Lien d'une page journalière sur mon site vitrine](https://link.infini.fr/btc-6)**


## Logique de calcul

Le script récupère chaque jour les données clôturées de la veille (`D-1` en UTC) afin de disposer de valeurs consolidées (notamment pour le MVRV) et calcule un score de confluence sur **9 points**. Un score supérieur ou égal à **6/9** signale une zone historique d'accumulation :

* **Drawdown ATH (< 65 % de l'ATH, soit > -35 %)** : **2 pts**
* **MVRV Z-Score (< 1.0)** : **3 pts** (source principale BGeometrics avec bascule automatique sur CoinMetrics via l'algorithme de Welford si indisponible)
* **Fear & Greed Index (moyenne glissante 7 jours < 30)** : **3 pts**
* **Analyse de flux RSS (prévu)** : **1 pt** *(actuellement à 0)*

Si une source critique (MVRV ou Fear & Greed) échoue malgré le fallback, `score_total` est enregistré à `null` afin d'éviter un faux zéro.

## Architecture technique

* **Collecte et calcul** : 100 % Bash (`curl`, `jq`, `awk`), exécution idempotente (ignore `D-1` s'il est déjà présent).
* **Stockage** : fichier JSON unique (`MASTER_DATA.json`) avec sauvegardes quotidiennes rotatives sur 30 jours.
* **Isolation** : exécution confinée via `systemd` (`User=webjobs`, `ProtectSystem=strict`, `NoNewPrivileges=true`, `PrivateTmp=true`).
* **Affichage** : page HTML statique dans `WEB/` servie par un serveur web (Nginx) avec en-tête CSP strict.

## Prérequis

* Outils Linux standards : `bash`, `curl`, `jq`, `awk`, `date`, `find`, `readlink`, `dirname`.
* Un serveur web statique (ex. Nginx) et `systemd`.
* Un fichier initial `MASTER_DATA.json` contenant la structure `{ "meta": ..., "historique": [...] }`.

## Installation et configuration

1. **Créer l'utilisateur de service et les répertoires :**

``` Bash
sudo useradd --system --no-create-home --shell /usr/sbin/nologin webjobs
sudo mkdir -p /opt/web-scripts/btc-script /var/lib/webjobs/btc-script
sudo chown root:webjobs /opt/web-scripts/btc-script
sudo chmod 0750 /opt/web-scripts/btc-script
sudo chown webjobs:webjobs /var/lib/webjobs/btc-script
```

2. Déployer le script et sa configuration :

``` Bash
sudo cp src/TRACKER_HIVER_CRYPTO.sh /opt/web-scripts/btc-script/
sudo cp src/TRACKER_HIVER_CRYPTO.conf.example /opt/web-scripts/btc-script/TRACKER_HIVER_CRYPTO.conf
sudo chown root:webjobs /opt/web-scripts/btc-script/TRACKER_HIVER_CRYPTO.*
sudo chmod 0750 /opt/web-scripts/btc-script/TRACKER_HIVER_CRYPTO.sh
sudo chmod 0640 /opt/web-scripts/btc-script/TRACKER_HIVER_CRYPTO.conf
```

Adapter les chemins (DOSSIER_SCRIPT, DOSSIER_WEB, DOSSIER_SAUVEGARDE) dans TRACKER_HIVER_CRYPTO.conf.

3. Configurer la clé API BGeometrics (optionnelle, séparée dans secrets.env) :

```Bash
echo 'TOKEN_BGEOMETRICS="VOTRE_TOKEN"' | sudo tee /opt/web-scripts/btc-script/secrets.env >/dev/null
sudo chown webjobs:webjobs /opt/web-scripts/btc-script/secrets.env
sudo chmod 0600 /opt/web-scripts/btc-script/secrets.env
(Sans token, le script tente l'endpoint public BGeometrics puis bascule automatiquement sur CoinMetrics.)
```

4. Installer et activer les unités systemd :

Adapter ReadWritePaths dans systemd/webjob-btc.service.example, puis installer le service et le timer :

``` Bash
sudo cp systemd/webjob-btc.service.example /etc/systemd/system/webjob-btc.service
sudo cp systemd/webjob-btc.timer /etc/systemd/system/webjob-btc.timer
sudo systemctl daemon-reload
sudo systemctl enable --now webjob-btc.timer
```

## Exploitation et vérification

``` Bash
# Lancer une exécution manuelle de test
sudo systemctl start webjob-btc.service

# Consulter les journaux d'exécution
journalctl -u webjob-btc.service -n 50 --no-pager

# Vérifier les prochaines exécutions planifiées
systemctl list-timers webjob-btc.timer
```

## 3. Configuration de production dans `core/infra-ops/`

Crée le répertoire de configuration dédié à `oci-machine` :
```bash
mkdir -p /chemin/vers/Workspace/core/infra-ops/configs/oci-machine/btc-script
```

