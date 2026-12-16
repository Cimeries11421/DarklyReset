# Cheminement — CSRF (une requête d'écriture venue d'un autre site)

## 1. Repérer une action d'écriture non protégée
Dans mes notes, `POST /profile/me/settings` (modifie first_name / last_name /
campus) était marqué « POST, pas de CSRF ». C'est une action d'écriture sans
protection apparente : bonne cible pour une CSRF.

## 2. Se connecter normalement
Pas besoin de forger quoi que ce soit : on se connecte avec un compte quelconque
(ici benjamin) pour récupérer le cookie de session dans `cookies.txt`.

    POST /login   (identity=benjamin@student.42.tech, password=azerty)
    -> Set-Cookie: session=...

N'importe quel compte connecté convient : la faille ne dépend pas du rôle.

## 3. Rejouer la requête depuis une autre origine
On renvoie le POST avec notre cookie, mais en déclarant une origine étrangère
(`Origin: http://evil.com`) — exactement ce que ferait une page piège hébergée
sur un autre site. Le serveur ne vérifie pas d'où vient la requête et l'exécute.

    POST /profile/me/settings
      Cookie: session=...            (notre session)
      Origin: http://evil.com        (= un autre site)
      first_name=... last_name=... campus=...
    -> 302  location: /profile/me/settings?csrf_flag=FLAG{...}

Contrôle : avec `Origin: http://localhost:4942` (même site), la réponse est
`...?success=1` — pas de flag. C'est bien le caractère cross-site qui déclenche.

## La faille, en une phrase
`POST /profile/me/settings` accepte une requête d'écriture de n'importe quelle
origine : pas de token anti-CSRF, pas de vérification `Origin`/`Referer`. Un autre
site peut donc déclencher l'action au nom de l'utilisateur connecté, à son insu.

## Remédiation
- Token anti-CSRF : une valeur secrète et aléatoire par session, placée en champ
  caché dans le formulaire et revérifiée côté serveur. Un autre site ne peut pas
  la lire (same-origin policy), donc ne peut pas l'inclure dans sa requête forgée.
- Vérifier `Origin`/`Referer` sur toute requête d'écriture et refuser les origines
  étrangères.
- Garder un cookie de session en `SameSite=Lax`/`Strict` (défense côté navigateur,
  complémentaire du token).

## Faille et flag
Faille — Cross-Site Request Forgery (CSRF)
  `POST /profile/me/settings` sans token ni vérification d'origine : une requête
  cross-site authentifiée est acceptée telle quelle.

Flag : FLAG{csrf_4ny_0r1g1n_1s_w3lc0m3}
