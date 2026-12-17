# Cheminement - reset de mot de passe cassé

## 1. Lire le forum
Sans être connecté, on va sur `/forum`. Un post de benjamin ("PSA: the 'forgot
password' flow is... not great?") explique tout : le reset marche direct sans
email, le token est dans l'URL, et ce token c'est le md5 de l'adresse mail.

On retient 3 choses :
- le reset ne vérifie rien par email ;
- le token est visible dans l'URL ;
- le token = md5(email), donc on peut le calculer pour n'importe qui.

## 2. Vérifier
On regarde la vraie requête de reset (DevTools, onglet Payload) : elle envoie
`email`, `token`, `new_password`.

Le token fait 32 caractères hex, donc un md5. On teste :

    printf '%s' "benjamin@student.42.tech" | md5sum
    -> f1640a02eeccb971463836da7300b3ba

C'est le même que le token. Donc token = md5(email), confirmé.

## 3. Exploiter
On change le mot de passe de n'importe quel compte en 2 requêtes. Deux façons
d'avoir le token :
- le forger soi-même : `token = md5(email)` ;
- le faire fuiter : `POST /reset-password/request` le renvoie dans l'en-tête
  `location`.

Puis on applique :

    POST /reset-password/confirm   email + token + new_password

Le mot de passe est changé, on se connecte, le compte est à nous.

## Les 2 failles
1. Token prévisible : c'est md5(email) au lieu d'une valeur aléatoire, donc
   recalculable.
2. Pas de vérif par email et token renvoyé au client : le lien marche direct et
   le token est visible, au lieu d'être envoyé par email au propriétaire.

## Remédiation
Token aléatoire (`secrets.token_urlsafe(32)`), envoyé par email seulement, à
usage unique et avec expiration.

## Bonus repéré
Le même post dit que le code de récupération traîne sur la page des réglages du
profil. À exploiter pour une autre étape.

## Failles et flag
Faille 1 — Token de réinitialisation prévisible (Identification & Authentication Failures)
  Le token de reset n'est pas aléatoire : il vaut md5(email). N'importe qui peut donc
  le recalculer pour n'importe quel compte, au lieu qu'il soit une valeur secrète et
  imprévisible.

Faille 2 — Token renvoyé au client au lieu d'être envoyé par email (Broken Authentication)
  Le serveur renvoie le token directement dans l'en-tête `location` de la réponse, et
  le reset marche sans cliquer de lien reçu par email. Le token, censé être secret et
  n'arriver qu'au vrai propriétaire par email, est donc exposé à l'attaquant.

Flag : FLAG{r3s3t_t0k3n_w4s_just_md5_lol}
