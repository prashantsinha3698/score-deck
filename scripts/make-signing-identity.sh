#!/bin/bash
# Creates a free signing certificate for ScoreDeck in the login keychain, once.
# It does not stop Keychain popups after a rebuild. An Apple Development certificate does, and build-app.sh prefers it: see docs/DESIGN.md.
# It is not added to the trusted certificates. To undo: delete "ScoreDeck Local Signing" in Keychain Access.
set -euo pipefail
NAME="ScoreDeck Local Signing"
KEYCHAIN=$(security login-keychain | tr -d '" ')
if security find-identity -p codesigning "$KEYCHAIN" | grep -q "\"$NAME\""; then echo "\"$NAME\" already exists."; exit 0; fi
umask 077
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
cat > "$TMP/cert.cnf" <<CNF
[req]
distinguished_name=dn
x509_extensions=v3
prompt=no
[dn]
CN=$NAME
[v3]
basicConstraints=critical,CA:false
keyUsage=critical,digitalSignature
extendedKeyUsage=critical,codeSigning
CNF
PASS=$(/usr/bin/openssl rand -hex 16)
/usr/bin/openssl req -x509 -newkey rsa:2048 -nodes -days 3650 -config "$TMP/cert.cnf" -keyout "$TMP/key.pem" -out "$TMP/cert.pem" 2>/dev/null
/usr/bin/openssl pkcs12 -export -name "$NAME" -inkey "$TMP/key.pem" -in "$TMP/cert.pem" -out "$TMP/id.p12" -passout "pass:$PASS"
# -x: the private key cannot be exported later. -T: only codesign may use it without asking.
security import "$TMP/id.p12" -k "$KEYCHAIN" -P "$PASS" -x -T /usr/bin/codesign
echo "Created \"$NAME\"."
