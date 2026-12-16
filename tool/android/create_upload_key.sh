#!/usr/bin/env bash
# Erzeugt den Upload-Schlüssel für Google Play und zeigt, was in GitHub einzutragen ist.
# Auf dem eigenen Rechner ausführen (braucht Java/keytool, optional die GitHub-CLI „gh“):
#
#   bash tool/android/create_upload_key.sh [Zielordner]
#
# Standard-Zielordner: ~/projects/fangfuchs/android. Der Schlüssel verlässt den Rechner nur
# als GitHub-Secret. Ordner sichern (z. B. Passwort-Manager): Geht der Upload-Schlüssel verloren,
# kann man ihn in der Play Console zurücksetzen lassen, das dauert aber einige Tage.
set -euo pipefail

DIR="${1:-$HOME/projects/fangfuchs/android}"
KEYSTORE="$DIR/upload-keystore.jks"
ALIAS="upload"
REPO="JavaChr1s/fishingapp"

command -v keytool >/dev/null || { echo "keytool fehlt (kommt mit jedem JDK, z. B. 'sudo apt install openjdk-17-jdk-headless')."; exit 1; }
mkdir -p "$DIR"
chmod 700 "$DIR"

if [ -e "$KEYSTORE" ]; then
  echo "Es gibt schon $KEYSTORE – wird nicht überschrieben."
  read -rsp "Passwort des vorhandenen Schlüssels: " PASS; echo
else
  PASS="$(head -c 32 /dev/urandom | base64 | tr -dc 'A-Za-z0-9' | head -c 28)"
  keytool -genkeypair -v \
    -keystore "$KEYSTORE" -storetype PKCS12 \
    -alias "$ALIAS" -keyalg RSA -keysize 4096 -validity 10000 \
    -storepass "$PASS" -keypass "$PASS" \
    -dname "CN=Fangfuchs Upload, C=DE" >/dev/null
  chmod 600 "$KEYSTORE"
  printf 'storeFile=%s\nstorePassword=%s\nkeyAlias=%s\nkeyPassword=%s\n' "$KEYSTORE" "$PASS" "$ALIAS" "$PASS" > "$DIR/key.properties"
  chmod 600 "$DIR/key.properties"
  echo "Neuer Upload-Schlüssel: $KEYSTORE"
  echo "Passwort und Pfad stehen in $DIR/key.properties (für lokale Builds nach android/key.properties kopieren)."
fi

echo
echo "SHA-1 und SHA-256 des Upload-Schlüssels (für OAuth-Client und Maps-Key, siehe docs/ANDROID.md):"
keytool -list -v -keystore "$KEYSTORE" -alias "$ALIAS" -storepass "$PASS" | grep -E "SHA1:|SHA256:"

echo
if command -v gh >/dev/null && gh auth status >/dev/null 2>&1; then
  read -rp "Secrets jetzt mit der GitHub-CLI in $REPO eintragen? [j/N] " OK
  if [[ "$OK" =~ ^[jJyY]$ ]]; then
    base64 -w0 "$KEYSTORE" | gh secret set ANDROID_KEYSTORE_BASE64 -R "$REPO"
    printf '%s' "$PASS" | gh secret set ANDROID_KEYSTORE_PASSWORD -R "$REPO"
    printf '%s' "$PASS" | gh secret set ANDROID_KEY_PASSWORD -R "$REPO"
    printf '%s' "$ALIAS" | gh secret set ANDROID_KEY_ALIAS -R "$REPO"
    echo "Fertig: vier Secrets in $REPO eingetragen."
    exit 0
  fi
fi

B64="$DIR/upload-keystore.base64.txt"
base64 -w0 "$KEYSTORE" > "$B64"
chmod 600 "$B64"
cat <<MSG
In GitHub unter $REPO → Settings → Secrets and variables → Actions → New repository secret eintragen:
  ANDROID_KEYSTORE_BASE64    Inhalt von $B64 (danach Datei löschen)
  ANDROID_KEYSTORE_PASSWORD  Passwort aus $DIR/key.properties
  ANDROID_KEY_PASSWORD       dasselbe Passwort
  ANDROID_KEY_ALIAS          $ALIAS
MSG
