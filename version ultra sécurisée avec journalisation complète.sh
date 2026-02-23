#!/bin/bash

# SCRIPT NMAP ULTRA SÉCURISÉ AVEC JOURNALISATION
#  UTILISER UNIQUEMENT AVEC AUTORISATION ÉCRITE
# Auteur : Audit Sécurité Interne
############################################################


# VARIABLES
# ==========================
TARGET="192.168.1.0/24"
WEB_TARGET="192.168.1.10"
BASE_DIR="/var/log/nmap_audit"
DATE=$(date +"%Y-%m-%d_%H-%M-%S")
SESSION_DIR="$BASE_DIR/session_$DATE"
LOGFILE="$SESSION_DIR/audit.log"


# VERIFICATION ROOT
# ==========================
if [ "$EUID" -ne 0 ]; then
  echo " Ce script doit être exécuté en root."
  exit 1
fi


# CREATION DOSSIER SECURISE
# ==========================
mkdir -p "$SESSION_DIR"
chmod 700 "$SESSION_DIR"


# REDIRECTION LOG COMPLET
# ==========================
exec > >(tee -a "$LOGFILE") 2>&1

echo "=================================================="
echo "  AUDIT NMAP ULTRA SÉCURISÉ"
echo "Date : $DATE"
echo "Cible : $TARGET"
echo "Exécuté par : $(whoami)"
echo "Machine : $(hostname)"
echo "=================================================="


# FONCTION HASH INTEGRITE
# ==========================
generate_hash() {
    FILE=$1
    sha256sum "$FILE" >> "$SESSION_DIR/hashes.sha256"
}


# 1 DÉCOUVERTE RÉSEAU
# ==========================
echo " Scan découverte..."
nmap -sn "$TARGET" -oA "$SESSION_DIR/discovery"
generate_hash "$SESSION_DIR/discovery.xml"


# 2 SCAN COMPLET SÉCURISÉ
# ==========================
echo " Scan complet..."
nmap -sS -sV -O -p- \
--script=vuln \
--max-retries 2 \
--host-timeout 15m \
"$TARGET" \
-oA "$SESSION_DIR/full_scan"
generate_hash "$SESSION_DIR/full_scan.xml"


# 3 SCAN SERVEUR WEB
# ==========================
echo " Scan serveur web..."
nmap -sS -sV -p 80,443,8080 \
--script=http-enum,http-vuln* \
"$WEB_TARGET" \
-oA "$SESSION_DIR/web_scan"
generate_hash "$SESSION_DIR/web_scan.xml"


# 4 SCAN IMPRIMANTES
# ==========================
echo " Scan imprimantes..."
nmap -p 9100,515,631 \
--script=printer-info \
"$TARGET" \
-oA "$SESSION_DIR/printer_scan"
generate_hash "$SESSION_DIR/printer_scan.xml"


# GENERATION RAPPORT HTML
# ==========================
echo " Génération rapports HTML..."
for file in "$SESSION_DIR"/*.xml; do
    xsltproc "$file" -o "${file%.xml}.html"
    generate_hash "${file%.xml}.html"
done


# JOURNAL SYSTEME
# ==========================
echo " Enregistrement journal système..."
logger "Audit Nmap effectué le $DATE sur $TARGET"

echo "=================================================="
echo " AUDIT TERMINÉ AVEC SUCCÈS"
echo " Dossier session : $SESSION_DIR"
echo " Log complet : $LOGFILE"
echo " Hash intégrité : $SESSION_DIR/hashes.sha256"
echo "=================================================="
