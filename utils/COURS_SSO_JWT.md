# Cours - SSO, OAuth2, OIDC et JWT (notions)

Fiche théorique prise pendant le projet Darkly. Les exemples renvoient au challenge
(comptes staff wil/emilie/sophie protégés par "42 SSO").

---

## 1. SSO (Single Sign-On) = un OBJECTIF, pas un protocole

SSO = "authentification unique" : tu te connectes UNE fois auprès d'un fournisseur
d'identité central, puis tu accèdes à plusieurs apps sans retaper ton mot de passe.

Exemple quotidien : le bouton "Se connecter avec Google / Microsoft". Tu ne crées pas
de mot de passe sur chaque site ; Google vérifie qui tu es et dit au site "c'est bien
elle, laisse-la entrer".

Flux général :
1. Tu arrives sur l'app.
2. L'app te redirige vers le fournisseur SSO (le "Identity Provider", IdP).
3. Tu t'authentifies CHEZ l'IdP (pas sur l'app).
4. L'IdP renvoie à l'app un jeton signé prouvant ton identité (souvent un JWT).
5. L'app fait confiance au jeton et ouvre la session.

Le mot de passe n'est géré que par l'IdP, jamais par l'app.

---

## 2. SSO vs OAuth2 vs OIDC vs SAML (ne pas confondre)

| Terme  | Nature                                   | Répond à |
|--------|------------------------------------------|----------|
| SSO    | Objectif                                 | "Une connexion pour plusieurs apps" |
| OAuth2 | Protocole d'AUTORISATION                 | "L'app peut-elle accéder à mes ressources ?" |
| OIDC   | Couche d'AUTHENTIFICATION sur OAuth2     | "Qui est l'utilisateur ?" (ID token = JWT) |
| SAML   | Protocole plus ancien (XML)              | Fait du SSO directement (surtout entreprise) |

### OAuth2 = autorisation, PAS authentification
A l'origine OAuth2 ne prouve pas qui tu es : il délègue un ACCÈS.
Ex : une app photo demande "autorise-moi à lire tes photos Google". Tu ne donnes pas
ton mot de passe à l'app ; Google émet un access token limité (lecture photos seulement).
= délégation d'accès, pas preuve d'identité.

Vocabulaire OAuth2 :
- Resource Owner = l'utilisateur (toi).
- Client = l'app qui veut l'accès.
- Authorization Server = celui qui émet les jetons (Google).
- Resource Server = l'API qui détient les données.
- access token = jeton pour appeler l'API ; refresh token = pour en obtenir un nouveau.
- scopes = périmètre d'accès (ex: "read:photos").

### OIDC = la couche identité qui manquait
Comme OAuth2 n'était pas fait pour le login, on a ajouté OpenID Connect par-dessus.
OIDC ajoute un ID token (un JWT) qui dit "voici qui est l'utilisateur".
=> "Sign in with Google" = OIDC (sur OAuth2) qui réalise le SSO.

### SAML
Plus ancien, basé sur XML, très présent en entreprise (Active Directory, etc.).
Même but (SSO) mais assertions XML signées au lieu de JWT.

Résumé : le SSO moderne grand public = OAuth2 + OIDC. OAuth2 = accès, OIDC = identité.

---

## 3. JWT (JSON Web Token) : le jeton signé

Un JWT = 3 parties séparées par des points : header.payload.signature
Chaque partie est du base64url.

- HEADER : algo et type. Ex `{"alg":"HS256","typ":"JWT"}`
- PAYLOAD : les "claims" (données). Ex `{"sub":"id","login":"benjamin","role":"student","exp":...}`
  claims standards : sub (sujet/id), exp (expiration), iat (émis à), iss (émetteur), aud (audience).
- SIGNATURE : garantit que le payload n'a pas été modifié.

Point crucial : le header et le payload NE SONT PAS chiffrés, juste encodés en base64.
=> tout le monde peut les LIRE (n'y mets jamais de secret). La signature empêche de
les MODIFIER sans se faire repérer... si elle est bien vérifiée.

### Signature : HS256 vs RS256
- HS256 (symétrique) : une SEULE clé secrète partagée sert à signer ET à vérifier.
  Si tu as la clé, tu peux forger n'importe quel jeton.
- RS256 (asymétrique) : clé privée pour signer, clé publique pour vérifier.
  Connaître la clé publique ne permet pas de forger.

### Session "stateless"
Avec un JWT, le serveur n'a pas besoin de stocker la session : il re-vérifie la
signature à chaque requête. Pratique, mais ça veut dire que TOUTE la confiance repose
sur la signature. Si la vérif est cassée -> usurpation d'identité.

---

## 4. Pourquoi on attaque les JWT (failles classiques)

1. alg:none : certaines libs acceptent `"alg":"none"` = pas de signature du tout.
   On modifie le payload, on met alg:none, on enlève la signature -> accepté.
2. Clé secrète faible (HS256) : on casse la clé hors ligne avec une wordlist
   (ex: "secret", "changeme", "42"). Une fois trouvée, on signe ce qu'on veut.
3. Clé qui fuite : secret dans le code, un fichier de config, l'historique git, un
   endpoint de debug... (cf Darkly : /internal/config).
4. Confusion d'algo RS256 -> HS256 : on fait signer avec la clé PUBLIQUE (connue) en
   la faisant passer pour une clé HMAC. Classique si la lib ne vérifie pas l'algo attendu.
5. Pas de vérif d'expiration / de claims (exp, aud, iss ignorés).

Dans tous les cas, l'idée = fabriquer un jeton valide SANS passer par l'authentification
réelle. Pour du SSO, ça revient à court-circuiter le fournisseur d'identité.

---

## 5. Application à Darkly

- Le cookie `session` EST un JWT (HS256). Même jeton/même clé pour student, staff, god :
  seul le payload (sub/login/role) change. Donc "wil vs jdoe" = même JWT, payload différent.
- Les staff/god n'ont pas de login mot de passe ("Staff and god accounts use 42 SSO")
  -> pour devenir wil, il faut FORGER le JWT, pas reset le mot de passe.
- Pour signer : soit alg:none, soit casser la clé HS256, soit LIRE la clé via
  /internal/config (indice wil : "JWT config endpoint", localhost only -> via XXE).
- Cookie httponly=false = lisible/modifiable côté client (facilite la manip).

Voir les détails pratiques dans notes_flags.md.

---

## 6. Forger un JWT EN PRATIQUE (points de blocage résolus)

### a) « On change juste les valeurs du token ? » → NON, pas seulement
Si on modifie le payload (ex. `role:student` → `role:god`) SANS toucher la signature,
le serveur **recalcule** la signature de son côté à partir du payload reçu et la compare
à celle fournie : ça ne correspond plus → **token rejeté**. La signature protège le
contenu. Il faut donc AUSSI **refaire la signature**.

### b) « On met n'importe quoi comme signature ? » → NON
La signature n'est pas une valeur libre, c'est un **calcul** :

    signature = HMAC-SHA256( header.payload , secret )

On ne la CHOISIT pas, on la **RECALCULE**. Sans le bon secret → impossible (c'est LA
protection). Avec le secret fuité (`42network`) → trivial (c'est LA faille).
Image : réécrire la lettre (payload) OK, mais il faut **re-tamponner avec le vrai sceau**
(le secret). Sceau volé = faux parfait.

### c) base64url ≠ base64 ≠ chiffrement
- Le token a l'air illisible mais il est seulement **encodé** (base64url), pas chiffré :
  n'importe qui décode le payload (jwt.io le montre sans secret).
- base64**url** = base64 classique, mais adapté aux URL/cookies :
  `+` → `-`, `/` → `_`, et on retire le padding `=`.
  (Sinon `+ / =` cassent l'URL/le cookie.)

### d) La recette bash (ce que fait script.sh)
```bash
# base64 "compatible URL" :
b64url() { openssl base64 -A | tr '+/' '-_' | tr -d '='; }

KEY="42network"
H=$(printf '%s' '{"alg":"HS256","typ":"JWT"}' | b64url)                      # header
P=$(printf '%s' "{\"sub\":\"...\",\"login\":\"sophie\",\"role\":\"god\",\"exp\":...}" | b64url)  # payload
S=$(printf '%s' "$H.$P" | openssl dgst -sha256 -hmac "$KEY" -binary | b64url) # signature = re-signe
JWT="$H.$P.$S"
```
- `openssl dgst -sha256 -hmac "$KEY"` = c'est LE calcul HMAC (la ligne clé).
- Version "clic" = jwt.io : coller un token, changer le payload, mettre `42network`
  dans la case secret → il re-signe tout seul.

### e) Prouver la faille (contraste)
```bash
curl -s -o /dev/null -w "%{http_code}\n" "$URL/staff/dashboard"              # sans cookie -> 302 (bloqué)
curl -s -o /dev/null -w "%{http_code}\n" -b "session=$JWT" "$URL/staff/dashboard"  # avec -> 200
```
`302 → 200` = preuve qu'on a fabriqué une session valide à partir de rien.
