#Se connecter avec le mdp de Benjamin

curl -c cookies.txt -i -X POST http://localhost:4942/login --data-urlencode "identity=benjamin@student.42.tech" --data-urlencode "password=azerty"




