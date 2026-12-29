#!/bin/bash
#
# Auteur       : Julien Bierme
# Fichier      : TRACKER_HIVER_CRYPTO.sh
# Description  : Suivi quotidien des indicateurs d'hiver crypto (BTC).
# Usage        : TRACKER_HIVER_CRYPTO.sh [-h] [-v]
# Dependances  : bash, curl, jq, awk, date, find, cp, mv, rm, readlink, dirname
#
################################################################################

# ------------------------------------ #
#    DEBUT   TRACKER_HIVER_CRYPTO      #
# ------------------------------------ #

# Dependances #

SCRIPT_CHEMIN=$(readlink -f "$0")
SCRIPT_DIR=$(dirname "$SCRIPT_CHEMIN")
FICHIER_CONF="$SCRIPT_DIR/TRACKER_HIVER_CRYPTO.conf"

if [ -f "$FICHIER_CONF" ]
then
  source "$FICHIER_CONF"
fi

FICHIER_SECRETS="$SCRIPT_DIR/secrets.env"
if [ -f "$FICHIER_SECRETS" ]
then
  source "$FICHIER_SECRETS"
fi

# ---------------------------------------------------------------------------- #
# Initialisation                                                               #
# ---------------------------------------------------------------------------- #

NOM_SCRIPT="TRACKER_HIVER_CRYPTO"
VERSION_SCRIPT="2.0.0"

# Codes retour conformes a sysexits.h
EX_OK=0
EX_USAGE=64
EX_DATAERR=65
EX_NOINPUT=66
EX_UNAVAILABLE=69
EX_IOERR=74

FICHIER_MAITRE="$DOSSIER_SCRIPT/$NAME_FICHIER_MAITRE"
FICHIER_MAITRE_WEB="$DOSSIER_WEB/$NAME_FICHIER_MAITRE"

TEMP_YAHOO="$DOSSIER_SCRIPT/TEMP_YAHOO.json"
TEMP_FNG="$DOSSIER_SCRIPT/TEMP_FNG.json"
TEMP_MVRV="$DOSSIER_SCRIPT/TEMP_MVRV.json"
TEMP_COINMETRICS="$DOSSIER_SCRIPT/TEMP_COINMETRICS.json"
TEMP_FINAL="$DOSSIER_SCRIPT/TEMP_FINAL.json"

DATE_JOUR=""
DATE_CIBLE=""
DATE_DEBUT_MVRV=""
DATE_MAJ=""
DATE_RECHERCHEE=""
DERNIERE_DATE=""
DEJA_PRESENT=0

URL_MVRV_CIBLE=""
URL_CM_COMPLET=""
FILTRE_YAHOO=""
FILTRE_MVRV=""
FILTRE_FNG=""
FILTRE_FNG_MOY=""
FILTRE_CM=""
FILTRE_MAJ=""

LIGNE_YAHOO=""
TS_CIBLE=""
PRIX_CIBLE=""
VALEUR_MVRV="null"
SOURCE_MVRV="BGeometrics"
VALEUR_FNG="null"
FNG_MOYEN=""
PRECEDENT_ATH=""
NOUVEAU_ATH=""
SEUIL_ATH=""

IS_CHUTE=0
IS_MVRV=0
IS_FNG=0
SCORE_ATH=0
SCORE_MVRV=0
SCORE_FNG=0
SCORE_RSS=0
SCORE_TOTAL="null"
ERR_MVRV="false"
ERR_FNG="false"
NOUVELLE_LIGNE=""

# ---------------------------------------------------------------------------- #
# Fonctions                                                                    #
# ---------------------------------------------------------------------------- #

# @description Affiche l'aide du script.
# @arg Aucun.
# @stdout Texte d'aide.
# @exitcode 0 Toujours.
# @example FN_AIDE
FN_AIDE()
{
  echo "Usage : $NOM_SCRIPT [-h] [-v]"
  echo "  -h, --help     Affiche cette aide."
  echo "  -v, --version  Affiche la version du script."
}

# @description Affiche une erreur sur stderr et quitte le script.
# @arg $1 int Code de sortie sysexits.
# @arg $2 string Message d'erreur.
# @stdout Aucun.
# @exitcode $1 Code transmis.
# @example FN_ANOMALIE $EX_DATAERR "Reponse JSON invalide"
FN_ANOMALIE()
{
  echo "[ERREUR] $2" >&2
  exit $1
}

# @description Supprime les fichiers temporaires de travail.
# @arg Aucun.
# @stdout Aucun.
# @exitcode 0 Toujours.
# @example FN_NETTOYER_TEMP
FN_NETTOYER_TEMP()
{
  rm -f "$TEMP_YAHOO" "$TEMP_FNG" "$TEMP_MVRV"
  rm -f "$TEMP_COINMETRICS" "$TEMP_FINAL"
}

# @description Sauvegarde le JSON maitre et purge les copies expirees.
# @arg Aucun.
# @stdout Etat de la sauvegarde.
# @exitcode 0 Si la sauvegarde reussit.
# @exitcode 66 Si le fichier maitre est absent.
# @example FN_SAUVEGARDER_HISTORIQUE
FN_SAUVEGARDER_HISTORIQUE()
{
  echo "Gestion des sauvegardes sur $RETENTION_JOURS jours..."

  if [ ! -f "$FICHIER_MAITRE" ]
  then
    FN_ANOMALIE $EX_NOINPUT "Fichier maitre introuvable : $FICHIER_MAITRE"
  fi

  if [ ! -d "$DOSSIER_SAUVEGARDE" ]
  then
    mkdir -p "$DOSSIER_SAUVEGARDE"
  fi

  DATE_JOUR=$(date -u +"%Y%m%d")
  cp "$FICHIER_MAITRE" "$DOSSIER_SAUVEGARDE/MASTER_DATA_$DATE_JOUR.json"
  find "$DOSSIER_SAUVEGARDE" -type f -mtime +$RETENTION_JOURS -delete

  echo "Sauvegarde terminee."
}

# @description Telecharge les donnees recentes depuis les API externes.
# @arg Aucun.
# @stdout Etat du telechargement.
# @exitcode 0 Toujours.
# @example FN_RECUPERER_API
FN_RECUPERER_API()
{
  echo "Telechargement des donnees pour D-1..."

  # 5 jours pour couvrir D-1 malgre les decalages horaires
  curl -s -f --max-time $TIMEOUT_CURL -A "$USER_AGENT" \
    "$URL_YAHOO?$PARAMS_YAHOO" > "$TEMP_YAHOO"

  # 15 jours pour calculer la moyenne glissante sur 7 jours
  curl -s -f --max-time $TIMEOUT_CURL "$URL_FNG" > "$TEMP_FNG"

  DATE_DEBUT_MVRV=$(date -u -d "15 days ago" +"%Y-%m-%d")

  if [ -n "$TOKEN_BGEOMETRICS" ]
  then
    URL_MVRV_CIBLE="$URL_BGEOMETRICS_API?token=$TOKEN_BGEOMETRICS"
  else
    URL_MVRV_CIBLE="$URL_BGEOMETRICS?startday=$DATE_DEBUT_MVRV"
  fi

  curl -s -f --max-time $TIMEOUT_CURL "$URL_MVRV_CIBLE" > "$TEMP_MVRV"
}

# @description Verifie l'integrite des fichiers JSON telecharges.
# @arg Aucun.
# @stdout Etat de la verification.
# @exitcode 0 Si Yahoo et FNG sont valides.
# @exitcode 65 Si Yahoo ou FNG est invalide.
# @example FN_VERIFIER_JSON
FN_VERIFIER_JSON()
{
  echo "Verification de l integrite des JSON..."

  if ! jq -e '.chart.result | type == "array" and length > 0' \
    "$TEMP_YAHOO" > /dev/null 2>&1
  then
    FN_NETTOYER_TEMP
    FN_ANOMALIE $EX_DATAERR "Yahoo invalide."
  fi

  if ! jq -e '.data | type == "array" and length > 0' \
    "$TEMP_FNG" > /dev/null 2>&1
  then
    FN_NETTOYER_TEMP
    FN_ANOMALIE $EX_DATAERR "Fear and Greed invalide."
  fi

  # Non bloquant pour permettre la bascule sur CoinMetrics
  if ! jq -e 'type == "array" and length > 0' "$TEMP_MVRV" > /dev/null 2>&1
  then
    echo "ATTENTION : MVRV BGeometrics indisponible (fallback prevu)."
  fi
}

# @description Calcule le MVRV Z-Score via CoinMetrics en fallback.
# @arg $1 string Date cible au format YYYY-MM-DD.
# @stdout Valeur numerique du MVRV Z-Score ou vide si indisponible.
# @exitcode 0 Si la requete CoinMetrics a reussi.
# @exitcode 69 Si CoinMetrics est inaccessible ou invalide.
# @example VALEUR_MVRV=$(FN_RECUPERER_MVRV_COINMETRICS "2026-11-21")
FN_RECUPERER_MVRV_COINMETRICS()
{
  DATE_RECHERCHEE=$1
  URL_CM_COMPLET="$URL_COINMETRICS/$PARAMS_CM_1&$PARAMS_CM_2"

  curl -s -f --max-time $TIMEOUT_COINMETRICS \
    "$URL_CM_COMPLET" > "$TEMP_COINMETRICS"

  if ! jq -e '.data | type == "array" and length > 0' \
    "$TEMP_COINMETRICS" > /dev/null 2>&1
  then
    echo "ATTENTION : Fallback CoinMetrics invalide ou inaccessible." >&2
    return $EX_UNAVAILABLE
  fi

  FILTRE_CM='.data[] | select(.CapMrktCurUSD != null and .CapMVRVCur != null)'
  FILTRE_CM="$FILTRE_CM | [(.time[0:10]), .CapMrktCurUSD, .CapMVRVCur] | @tsv"

  # Algorithme de Welford pour l'ecart-type historique de la market cap
  jq -r "$FILTRE_CM" "$TEMP_COINMETRICS" \
  | awk -v TARGET="$DATE_RECHERCHEE" '
    {
      MC = $2 + 0
      MVRV = $3 + 0
      if (MVRV <= 0) next
      N++
      DELTA = MC - MEAN
      MEAN += DELTA / N
      M2 += DELTA * (MC - MEAN)
      if ($1 == TARGET && N > 1) {
        STD = sqrt(M2 / N)
        if (STD > 0) {
          RC = MC / MVRV
          printf "%.4f", (MC - RC) / STD
        }
      }
    }'
}

# @description Extrait D-1, calcule les scores et met a jour le JSON maitre.
# @arg Aucun.
# @stdout Logs de traitement et alerte eventuelle.
# @exitcode 0 Si le traitement reussit.
# @exitcode 65 Si le prix Yahoo pour D-1 est absent.
# @exitcode 74 Si l'ecriture du JSON echoue.
# @example FN_TRAITEMENT_QUOTIDIEN
FN_TRAITEMENT_QUOTIDIEN()
{
  DATE_CIBLE=$(date -u -d "yesterday" +"%Y-%m-%d")
  echo "Analyse et traitement pour la date du : $DATE_CIBLE"

  DERNIERE_DATE=$(jq -r '.historique[-1].date' "$FICHIER_MAITRE")
  if [ "$DERNIERE_DATE" = "$DATE_CIBLE" ]
  then
    echo "Les donnees pour $DATE_CIBLE sont deja presentes. Fin du script."
    DEJA_PRESENT=1
    FN_NETTOYER_TEMP
    return $EX_OK
  fi

  FILTRE_YAHOO='.chart.result[0] | [.timestamp, .indicators.quote[0].close]'
  FILTRE_YAHOO="$FILTRE_YAHOO | transpose | map(select(.[1] != null)) | .[]"
  FILTRE_YAHOO="$FILTRE_YAHOO | [(.[0] | todateiso8601)[0:10], .[0], .[1]]"
  FILTRE_YAHOO="$FILTRE_YAHOO | select(.[0] == \$d) | @tsv"
  LIGNE_YAHOO=$(jq -r --arg d "$DATE_CIBLE" "$FILTRE_YAHOO" "$TEMP_YAHOO")

  TS_CIBLE=$(echo "$LIGNE_YAHOO" | cut -f2)
  PRIX_CIBLE=$(echo "$LIGNE_YAHOO" | cut -f3)

  if [ -z "$TS_CIBLE" ] || [ -z "$PRIX_CIBLE" ]
  then
    FN_NETTOYER_TEMP
    FN_ANOMALIE $EX_DATAERR "Prix Yahoo absent pour $DATE_CIBLE."
  fi

  SOURCE_MVRV="BGeometrics"
  FILTRE_MVRV='if type == "array" then (.[] | select((.d // '
  FILTRE_MVRV="$FILTRE_MVRV((.unixTs // 0) | todateiso8601)[0:10]) == \$d)"
  FILTRE_MVRV="$FILTRE_MVRV | .mvrvZscore) else empty end"
  VALEUR_MVRV=$(jq -r --arg d "$DATE_CIBLE" "$FILTRE_MVRV" "$TEMP_MVRV" \
    2>/dev/null | head -n 1)

  if [ -z "$VALEUR_MVRV" ] || [ "$VALEUR_MVRV" = "null" ]
  then
    echo "MVRV absent sur BGeometrics pour $DATE_CIBLE. Fallback CoinMetrics..."
    VALEUR_MVRV=$(FN_RECUPERER_MVRV_COINMETRICS "$DATE_CIBLE")
    SOURCE_MVRV="CoinMetrics"
  fi

  if [ -z "$VALEUR_MVRV" ] || [ "$VALEUR_MVRV" = "null" ]
  then
    VALEUR_MVRV="null"
    SOURCE_MVRV="ECHEC"
  fi

  FILTRE_FNG='.data[] | select(((.timestamp | tonumber) | todateiso8601)[0:10]'
  FILTRE_FNG="$FILTRE_FNG == \$d) | .value"
  VALEUR_FNG=$(jq -r --arg d "$DATE_CIBLE" "$FILTRE_FNG" "$TEMP_FNG")
  if [ -z "$VALEUR_FNG" ]
  then
    VALEUR_FNG="null"
  fi

  FILTRE_FNG_MOY='[.data[] | select(((.timestamp | tonumber) | todateiso8601)'
  FILTRE_FNG_MOY="${FILTRE_FNG_MOY}[0:10] <= \$d) | .value | tonumber][0:7]"
  FILTRE_FNG_MOY="$FILTRE_FNG_MOY | (add / length)"
  FNG_MOYEN=$(jq -r --arg d "$DATE_CIBLE" "$FILTRE_FNG_MOY" "$TEMP_FNG")

  PRECEDENT_ATH=$(jq -r '.historique[-1].ath_eur' "$FICHIER_MAITRE")
  NOUVEAU_ATH=$(awk -v P="$PRIX_CIBLE" -v A="$PRECEDENT_ATH" \
    'BEGIN { if (P > A) print P; else print A }')

  SCORE_ATH=0
  SEUIL_ATH=$(awk -v A="$NOUVEAU_ATH" 'BEGIN { print A * 0.65 }')
  IS_CHUTE=$(awk -v P="$PRIX_CIBLE" -v S="$SEUIL_ATH" \
    'BEGIN { if (P < S) print 1; else print 0 }')

  if [ $IS_CHUTE -eq 1 ]
  then
    SCORE_ATH=2
  fi

  SCORE_MVRV=0
  if [ "$VALEUR_MVRV" != "null" ]
  then
    IS_MVRV=$(awk -v M="$VALEUR_MVRV" \
      'BEGIN { if (M < 1.0) print 1; else print 0 }')
    if [ $IS_MVRV -eq 1 ]
    then
      SCORE_MVRV=3
    fi
  fi

  SCORE_FNG=0
  if [ "$FNG_MOYEN" != "null" ] && [ -n "$FNG_MOYEN" ]
  then
    IS_FNG=$(awk -v F="$FNG_MOYEN" \
      'BEGIN { if (F < 30) print 1; else print 0 }')
    if [ $IS_FNG -eq 1 ]
    then
      SCORE_FNG=3
    fi
  fi

  SCORE_RSS=0

  # Score null si une source critique manque pour eviter un faux zero
  if [ "$VALEUR_FNG" != "null" ] && [ "$VALEUR_MVRV" != "null" ]
  then
    SCORE_TOTAL=$((SCORE_ATH + SCORE_MVRV + SCORE_FNG + SCORE_RSS))
  else
    SCORE_TOTAL="null"
  fi

  echo "Resultats : PRIX=$PRIX_CIBLE / ATH=$NOUVEAU_ATH / MVRV=$VALEUR_MVRV"
  echo "            FNG_MOYEN=$FNG_MOYEN / SCORE=$SCORE_TOTAL"

  NOUVELLE_LIGNE=$(jq -n \
    --arg date "$DATE_CIBLE" \
    --argjson ts $TS_CIBLE \
    --argjson prix $PRIX_CIBLE \
    --argjson ath $NOUVEAU_ATH \
    --argjson mvrv $VALEUR_MVRV \
    --argjson fng $VALEUR_FNG \
    --argjson s_ath $SCORE_ATH \
    --argjson s_mvrv $SCORE_MVRV \
    --argjson s_fng $SCORE_FNG \
    --argjson s_rss $SCORE_RSS \
    --argjson total $SCORE_TOTAL \
    '{
      date: $date,
      timestamp: $ts,
      prix_eur: $prix,
      ath_eur: $ath,
      mvrv_z: $mvrv,
      fng: $fng,
      details_score: {
        chute_ath: $s_ath,
        mvrv: $s_mvrv,
        fng: $s_fng,
        rss: $s_rss
      },
      score_total: $total
    }')

  ERR_MVRV="false"
  if [ "$VALEUR_MVRV" = "null" ]
  then
    ERR_MVRV="true"
  fi

  ERR_FNG="false"
  if [ "$VALEUR_FNG" = "null" ]
  then
    ERR_FNG="true"
  fi

  echo "Injection dans $FICHIER_MAITRE..."
  DATE_MAJ=$(date -u +"%Y-%m-%dT%H:%M:%SZ")

  FILTRE_MAJ='.meta.derniere_maj = $maj'
  FILTRE_MAJ="$FILTRE_MAJ | .meta.erreurs_api.bgeometrics = \$err_mvrv"
  FILTRE_MAJ="$FILTRE_MAJ | .meta.erreurs_api.alternative_me = \$err_fng"
  FILTRE_MAJ="$FILTRE_MAJ | .meta.erreurs_api.coingecko = false"
  FILTRE_MAJ="$FILTRE_MAJ | .historique += [\$ligne]"
  FILTRE_MAJ="$FILTRE_MAJ | .meta.score_actuel_total = \$ligne.score_total"

  jq --arg maj "$DATE_MAJ" \
    --argjson ligne "$NOUVELLE_LIGNE" \
    --argjson err_mvrv $ERR_MVRV \
    --argjson err_fng $ERR_FNG \
    "$FILTRE_MAJ" "$FICHIER_MAITRE" > "$TEMP_FINAL"

  if [ $? -ne 0 ] || [ ! -s "$TEMP_FINAL" ]
  then
    FN_NETTOYER_TEMP
    FN_ANOMALIE $EX_IOERR "Echec de la mise a jour du JSON maitre."
  fi

  mv "$TEMP_FINAL" "$FICHIER_MAITRE"
  FN_NETTOYER_TEMP

  echo "Mise a jour terminee avec succes."

  if [ "$SCORE_TOTAL" != "null" ] && [ $SCORE_TOTAL -ge $SEUIL_ALERTE_SCORE ]
  then
    echo "===================================================="
    echo "ALERTE : SCORE A $SCORE_TOTAL - DECLENCHEMENT CONSEILLE"
    echo "===================================================="
  fi
}

# @description Affiche le detail du score calcule sur stdout.
# @arg Aucun.
# @stdout Recapitulatif des indicateurs et du score total.
# @exitcode 0 Toujours.
# @example FN_AFFICHER_RESUME
FN_AFFICHER_RESUME()
{
  echo ""
  echo "-----------------------------------------"
  echo "Details du score :"
  echo "  Date de l'extract (D-1) : $DATE_CIBLE"
  echo "  Prix                    : $PRIX_CIBLE"
  echo "  ATH                     : $NOUVEAU_ATH ($SCORE_ATH/2)"
  echo "  MVRV Z-Score            : $VALEUR_MVRV ($SCORE_MVRV/3) [$SOURCE_MVRV]"
  echo "  Fear and Greed          : $VALEUR_FNG ($SCORE_FNG/3)"
  echo "  Analyse de flux RSS     : N/A ($SCORE_RSS/1)"
  echo "  TOTAL                   : $SCORE_TOTAL"
  echo "-----------------------------------------"
  echo ""
}

# @description Copie le JSON maitre vers le repertoire web.
# @arg Aucun.
# @stdout Statut de la copie.
# @exitcode 0 Si la copie reussit.
# @exitcode 74 Si la copie echoue.
# @example FN_PUBLIER_WEB
FN_PUBLIER_WEB()
{
  echo "COPIE du Master JSON dans $FICHIER_MAITRE_WEB..."

  if cp -f "$FICHIER_MAITRE" "$FICHIER_MAITRE_WEB"
  then
    echo "OK"
  else
    FN_ANOMALIE $EX_IOERR "JSON non copie vers $FICHIER_MAITRE_WEB."
  fi
}

# ---------------------------------------------------------------------------- #
# Traitement principal                                                         #
# ---------------------------------------------------------------------------- #

for ARG in "$@"
do
  if [ "$ARG" = "-h" ] || [ "$ARG" = "--help" ]
  then
    FN_AIDE
    exit $EX_OK
  fi
  if [ "$ARG" = "-v" ] || [ "$ARG" = "--version" ]
  then
    echo "$NOM_SCRIPT version $VERSION_SCRIPT"
    exit $EX_OK
  fi
  FN_ANOMALIE $EX_USAGE "Argument invalide : $ARG"
done

if [ ! -f "$FICHIER_CONF" ]
then
  FN_ANOMALIE $EX_NOINPUT "Configuration introuvable : $FICHIER_CONF"
fi

FN_SAUVEGARDER_HISTORIQUE
FN_RECUPERER_API
FN_VERIFIER_JSON
FN_TRAITEMENT_QUOTIDIEN

if [ $DEJA_PRESENT -eq 1 ]
then
  exit $EX_OK
fi

FN_AFFICHER_RESUME
FN_PUBLIER_WEB

# Notification SMTP HTML (1 mail max/jour si seuil atteint ou score null)
if [ "${ALERT_BTC_ENABLED:-false}" = "true" ] && [ -x "${ALERT_BTC_BIN:-/usr/local/bin/send-alert.py}" ]
then
  TODAY_STAMP=$(date +%Y-%m-%d)
  LAST_STAMP=""
  if [ -f "${ALERT_BTC_STAMP_FILE:-/tmp/btc_last_alert_date}" ]
  then
    LAST_STAMP=$(cat "${ALERT_BTC_STAMP_FILE:-/tmp/btc_last_alert_date}")
  fi

  if [ "$LAST_STAMP" != "$TODAY_STAMP" ]
  then
    if [ -z "${SCORE_TOTAL:-}" ] || [ "${SCORE_TOTAL:-}" = "null" ]
    then
      "$ALERT_BTC_BIN" \
        --tag CRITICAL \
        --env-file "${ALERT_BTC_ENV_FILE:-}" \
        --subject "btc-script : score null (API ou parsing en echec)" \
        --body "La collecte TRACKER_HIVER_CRYPTO.sh du $TODAY_STAMP n'a pas pu calculer score_total." \
        && echo "$TODAY_STAMP" > "${ALERT_BTC_STAMP_FILE:-/tmp/btc_last_alert_date}" || true
    elif [ "${SCORE_TOTAL:-0}" -ge "${SEUIL_ALERTE_SCORE:-6}" ] 2>/dev/null
    then
      "$ALERT_BTC_BIN" \
        --tag BTC \
        --env-file "${ALERT_BTC_ENV_FILE:-}" \
        --subject "Hiver Crypto : score $SCORE_TOTAL / 9 (seuil ${SEUIL_ALERTE_SCORE:-6})" \
        --body "Le score d'accumulation Bitcoin a atteint **$SCORE_TOTAL / 9** le $TODAY_STAMP." \
        && echo "$TODAY_STAMP" > "${ALERT_BTC_STAMP_FILE:-/tmp/btc_last_alert_date}" || true
    fi
  fi
fi

exit $EX_OK

# ---------------------------------------------------------------------------- #
#                                    FIN                                       #
# ---------------------------------------------------------------------------- #
