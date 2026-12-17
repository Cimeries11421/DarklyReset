# Cheminement — jwt token secret est donne dans les commentaires du site (42network)

## 1. Le secret pour les jwt donne
Des la premiere page sans etre log, dans l'inspecteur, on voit le message suivant :
  "v1.2.0 — sophie  — initial platform. jwt secret was "42". wil changed it to "42network". progress."
Cela nous donne donc un gros indice sur la facon de construire une partie du token. 

## 2. Le reste du token : le cookie
Afin de trouver le restant de la structure du token, deux methodes sont possibles.
Apres etre log avec un etudiant, on peut recuperer son cookie dans l'Inspector --> Application --> Cookies
On voit ici un cookie de session. On peut copier ce cookie qui est lie au compte authentifie.
On va ensuite sur un site come jwt.io et on decode le token. On a ensuite le contenu et la structure du token.
On passe ensuite dans le Encoder JWT du site.
Le sub s'obtient dans l'URL de la page de profil de la personne concernee. Ensuite on a son nom et son role et le exp est la date d'expiration du token.
Il suffit donc de mettre une date valide ou juste de reprendre la valeur deja presente avec le cookie copier et traduis.
On remplace le secret par 42network et on obtient le token 100% valide avec la personne souhaitee.

## 3. Le reste du token : le log en staff
La deuxieme methode est plus rapide mais il faut etre staff avant cela. 
Une fois log en staff, on va sur la page /staff/dashboard/ et on clique sur le lien API Users dans la rubrique Quick Links. 
Cela affiche la structure complete des tokens de chaque personnes. On fait donc le meme principe, on traduit en base64 et le secret est hashe en HMAC SHA256.
C'est ce qui est donc automatise dans le script.

## Remédiation

Plusieurs mesures correctives doivent être mises en place afin de corriger les vulnérabilités identifiées :

**1. Protection du secret JWT**
- Supprimer le secret JWT des commentaires et du code source accessible publiquement.
- Stocker les secrets dans un environnement sécurisé (variables d'environnement ou gestionnaire de secrets).
- Remplacer le secret compromis par une clé cryptographiquement aléatoire et suffisamment robuste.
- Invalider les tokens signés avec l'ancien secret et imposer une nouvelle authentification aux utilisateurs.

**2. Sécurisation de la validation des JWT**
- Vérifier systématiquement la signature des tokens côté serveur.
- Imposer explicitement les algorithmes de signature autorisés.
- Contrôler les permissions et les rôles côté serveur, sans se fier uniquement aux valeurs présentes dans le token.
- Mettre en place une durée de validité adaptée et un mécanisme de révocation des tokens.

**3. Sécurisation de l'API Users**
- Restreindre l'accès aux endpoints sensibles aux utilisateurs disposant des autorisations nécessaires.
- Ne jamais exposer les secrets cryptographiques ou les tokens complets dans les réponses API.
- Limiter les informations retournées aux données strictement nécessaires.
- Mettre en place une journalisation et une surveillance des accès inhabituels.

## Failles

Faille 1 — Exposition du secret JWT dans les commentaires du site

Le secret utilisé pour signer les JWT est exposé directement dans les commentaires du code source HTML, accessibles sans authentification.
Un utilisateur non authentifié peut ainsi récupérer le secret de signature (42network).

Faille 2 — Mauvaise gestion de la signature et de la validation des JWT

La connaissance du secret JWT permet de générer de nouveaux tokens avec une signature HMAC-SHA256 valide.
L'application semble faire confiance aux informations présentes dans le JWT, notamment :
- sub : identifiant de l'utilisateur.
- role : rôle ou niveau de privilège.
- exp : date d'expiration.
Cela permet potentiellement de modifier les informations d'identité et les privilèges sans passer par le processus normal d'authentification.

Faille 3 — Exposition d'informations sensibles dans l'API Users

La page /staff/dashboard/ contient un lien vers une API Users qui expose la structure des tokens JWT des utilisateurs.
Cette API permet d'obtenir des informations qui devraient rester confidentielles, notamment les données d'identification et les éléments liés à l'authentification.
Si les secrets ou les données sensibles sont également exposés, cela aggrave considérablement la vulnérabilité.