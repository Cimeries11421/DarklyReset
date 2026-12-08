# Cheminement — comment on a trouvé la faille de reset de mot de passe

## 1. Reconnaissance : lire le forum
Sans même être connecté, on parcourt le site. Sur le **forum** (`/forum`), un
post de `benjamin` intitulé *« PSA: the 'forgot password' flow is… not great? »*
raconte tout (texte d'origine, en anglais) :

> Locked myself out last night and used the password reset. The link worked
> instantly — **no email**, the token was just sitting in the URL. And get this:
> that token is **literally the md5 of my email address**. [...] Anyone could
> reset anyone's account this way [...]

Une réponse enfonce le clou :

> wait, the reset token is just md5(email)? that's not a reset link, that's a
> **master key for every account** 💀

→ On apprend donc 3 choses, sans aucun effort :
- le reset **ne vérifie rien par email** (pas de lien à cliquer, ça marche direct) ;
- le **token est visible dans l'URL** (il n'est pas secret) ;
- le **token = md5(email)**, donc calculable pour n'importe quel compte.

## 2. Vérifier l'indice
On inspecte la vraie requête de reset (DevTools → onglet **Payload**) : elle
envoie 3 champs → `email`, `token`, `new_password`.

Le token (`f1640a02eeccb971463836da7300b3ba`) fait **32 caractères hexadécimaux**
= la signature typique d'un **MD5**. On calcule :

    printf '%s' "benjamin@student.42.tech" | md5sum
    -> f1640a02eeccb971463836da7300b3ba   (identique au token !)

L'indice du forum est confirmé : **token = md5(email)**.

## 3. Exploiter
Changer le mot de passe de n'importe quel compte, en 2 requêtes. Deux façons
d'obtenir le token (les deux marchent) :

- **Le forger** (faille « token prévisible ») : `token = md5(email)`, sans
  rien demander au serveur.
- **Le faire fuiter** (faille « token dans l'URL ») : `POST /reset-password/request`
  renvoie le token dans l'en-tête `location`.

Puis on applique le changement :

    POST /reset-password/confirm   email + token + new_password

→ le mot de passe est changé, on se connecte, le compte est pris.

## Les 2 failles, en une phrase chacune
1. **Token de reset prévisible** : c'est `md5(email)` au lieu d'une valeur
   aléatoire → n'importe qui peut le recalculer.
2. **Pas de vérification par email + token renvoyé au client** : le lien marche
   directement et le token est visible, au lieu d'être envoyé secrètement par
   email au propriétaire.

## Remédiation
Token **aléatoire** (`secrets.token_urlsafe(32)`), **envoyé par email uniquement**
(jamais renvoyé dans la réponse HTTP), **à usage unique** et **avec expiration**.

## Piste bonus repérée au passage
Le même post dit : *« once they're in, your account recovery code is just sitting
there on your profile settings page »* → il y a un **code de récupération** exposé
sur la page des réglages du profil, à exploiter pour une autre étape de l'audit.
