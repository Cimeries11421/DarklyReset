# Fiche de cours — Notions web pour Darkly

Fiche de révision des notions vues en construisant l'exploit d'upload.
Objectif : comprendre ce qu'on fait avec `curl`, pour pouvoir l'expliquer en soutenance.

---

## 1. HTTP n'a pas de mémoire (stateless)

Chaque requête HTTP est **indépendante** : le serveur ne se souvient de rien
d'une requête à l'autre. Si tu te connectes puis fais une 2e requête, le serveur
ne sait pas que c'est toi — sauf si tu lui **re-présentes une preuve** à chaque fois
(le cookie de session).

- Le **navigateur** masque ça : il garde et renvoie les cookies tout seul, gère le
  cache, les redirections… Il te cache donc une partie de ce qui se passe.
- **curl** est « brut » : aucune mémoire, aucun cache. Chaque appel repart de zéro.
  C'est pour ça qu'il montre la vérité du protocole — et qu'il faut gérer les
  cookies à la main avec `-c` / `-b`.

---

## 2. Les 3 emplacements de données dans une requête

```
POST /login?debug=1  HTTP/1.1          (1) URL (+ query string après le ?)
Host: localhost:4942
Content-Type: application/x-www-form-urlencoded   (3) EN-TÊTES
Cookie: session=eyJ...                             (3) EN-TÊTES
                                        (ligne vide = séparateur)
identity=benjamin&password=abc123       (2) CORPS = PAYLOAD
```

| Emplacement | Contenu | Exemple |
|---|---|---|
| **(1) URL** | l'adresse + paramètres après `?` | `/media?src=...` |
| **(2) Corps / payload** | les données envoyées « dans le ventre » | identifiants, fichier |
| **(3) En-têtes** | métadonnées | `Content-Type`, `Cookie`, `User-Agent` |

**Payload = corps.** Deux mots pour la même chose.
(Attention : en sécurité, « payload » veut aussi dire « la charge injectée »
d'un exploit — payload XSS, payload SQL. Le sens dépend du contexte.)

---

## 3. GET vs POST

| | GET | POST |
|---|---|---|
| Données | dans l'**URL** | dans le **corps** |
| Usage | récupérer une page | envoyer des données (login, upload) |
| Corps | traditionnellement aucun | oui |

On met un mot de passe en **POST** (corps) et jamais en GET (URL), car l'URL
traîne partout (historique, logs serveur, en-tête `Referer`, favoris).

`curl -X POST` force la méthode POST.
→ Note : `-d`, `--data-urlencode` et `-F` **passent déjà en POST automatiquement**,
donc `-X POST` devient redondant avec eux (mais le garder rend le script lisible).

---

## 4. Les formats du corps (comment écrire le payload)

Le corps peut être écrit sous plusieurs formats. C'est l'en-tête **`Content-Type`**
(de la requête) qui dit au serveur comment le lire.

| Format | `Content-Type` | À quoi ça ressemble | Option curl |
|---|---|---|---|
| **Formulaire** | `application/x-www-form-urlencoded` | `identity=benjamin&password=abc123` | `--data-urlencode "k=v"` |
| **JSON** | `application/json` | `{"identity":"benjamin","password":"abc123"}` | `-d '{...}'` + `-H "Content-Type: application/json"` |
| **Multipart (fichier)** | `multipart/form-data` | (fichier encodé par blocs) | `-F "file=@evil.sh"` |

**Comment savoir lequel ?** DevTools → requête → onglet **Payload**
(« Form Data » = formulaire, « Request Payload » + `{}` = JSON),
ou l'en-tête **`Content-Type`** dans les *Request headers*.

Pour le login de Darkly v2 : `application/x-www-form-urlencoded` → `--data-urlencode`.

---

## 5. Piège : « encodé » a DEUX sens sans rapport

| | url-encoding (`%40`) | HTTPS / TLS |
|---|---|---|
| Rôle | rendre les caractères spéciaux transportables (`@`→`%40`, espace→`%20`, `{`→`%7B`) | rendre les données illisibles sur le réseau |
| Sécurité ? | **NON** (trivialement réversible) | **OUI** (chiffrement réel) |

- `--data-urlencode` fait du **url-encoding** : c'est de la **propreté de format**,
  pas de la sécurité.
- La vraie confidentialité en transit, c'est **HTTPS**, qui chiffre **tout**
  (URL + corps + en-têtes).
- **Corps vs URL** : mettre une donnée dans le corps (POST) plutôt que dans l'URL
  réduit son **exposition** (pas de logs/historique/Referer), mais ne la **chiffre pas**.

> Observation reco : Darkly tourne en `http://localhost:4942` (pas HTTPS)
> → tout circule en clair, corps compris.

---

## 6. Cookie vs Token

Ce ne sont **pas** des synonymes :

- **Token** = la **valeur** qui prouve ton identité (ici un **JWT**).
- **Cookie** = le **moyen de transport** qui range et renvoie cette valeur.

Le token peut voyager de 2 façons (c'est **le serveur** qui choisit) :

| Transport | Réponse du serveur | Le client renvoie | curl |
|---|---|---|---|
| **Cookie** | `Set-Cookie: session=eyJ...` | automatique | `-b cookies.txt` |
| **En-tête** | token dans le corps JSON | manuellement | `-H "Authorization: Bearer eyJ..."` |

Darkly utilise un **cookie** nommé `session` → on gère juste le cookie, le token
part dedans tout seul.

---

## 7. Gérer la session avec curl : `-c` et `-b`

| Option | Rôle | Moyen mnémo |
|---|---|---|
| `-c cookies.txt` | **écrit** les cookies reçus dans le fichier | **c**apturer / **c**réer |
| `-b cookies.txt` | **relit et renvoie** les cookies | **b**alancer |

- Sans `-c`, curl reçoit le cookie mais le **jette** → rien de sauvegardé.
- `-c` **crée le fichier tout seul** (pas besoin de le créer avant).
- Le chemin est **relatif au dossier courant** → reste dans le même dossier
  pour tout l'exploit.
- `cookies.txt` contient ta **session active** → ne pas le commiter (`.gitignore`).

Enchaînement type :
```bash
# 1. login : je CAPTURE le cookie
curl -c cookies.txt -X POST "http://localhost:4942/login" \
     --data-urlencode "identity=..." --data-urlencode "password=..."

# 2. requête connectée : je RENVOIE le cookie
curl -b cookies.txt "http://localhost:4942/profile/me/settings"
```

---

## 8. Anatomie d'un JWT

Un JWT (JSON Web Token) = 3 parties en Base64, séparées par des points :

```
eyJhbGci...  .  eyJzdWIi...  .  z08DoNAx...
  en-tête         payload         signature
```

Exemple décodé (cookie `session` de Darkly) :

**En-tête :**
```json
{"alg":"HS256","typ":"JWT"}
```
**Payload :**
```json
{"sub":"...","login":"benjamin","role":"student","exp":1797253653}
```

- **En-tête** : l'algo de signature (`HS256` = HMAC avec une clé secrète).
- **Payload** : les infos d'identité (`login`, `role`…) + `exp` (expiration).
- **Signature** : calculée par le serveur avec sa **clé secrète**. Elle garantit
  que le payload n'a pas été modifié.

> Base64 ≠ chiffrement : le payload est **lisible par tous** (il suffit de le
> décoder). Ce qui protège, c'est la **signature**, pas le secret du contenu.

---

## 9. Lien avec les failles Darkly

| Notion | Faille concernée |
|---|---|
| JWT modifiable (`role: student → admin`) | `01_broken_auth_jwt` (escalade de privilèges) |
| En-têtes qui divulguent l'infra (`X-Pocketbase`, `X-Powered-By`, `X-42-Internal`) | information disclosure (headers de debug) |
| Upload accepte tout type de fichier | `04_unrestricted_upload` |
| Attributs de cookie manquants (`HttpOnly`, `Secure`, `SameSite`) | mauvaise config de session |
| HTTP en clair (pas HTTPS) | à noter dans la reconnaissance |

---

## 10. Mémo des options curl

| Option | Rôle |
|---|---|
| `-X POST` | méthode HTTP (verbe) |
| `--data-urlencode "k=v"` | 1 champ de formulaire (encodé) |
| `-d '{...}'` | corps brut (JSON) |
| `-F "file=@chemin"` | envoi d'un fichier (multipart) |
| `-H "Nom: valeur"` | ajouter un en-tête (`Content-Type`, `Authorization`…) |
| `-c fichier` | sauvegarder les cookies reçus |
| `-b fichier` | renvoyer les cookies |
| `-i` | afficher les en-têtes de réponse |
| `-v` | tout afficher (requête + réponse) — débogage |
| `-s` | mode silencieux (pas de barre de progression) |
| `-o fichier` | écrire la réponse dans un fichier |
| `-w '%{...}'` | afficher une info (ex. `%{redirect_url}`, `%{http_code}`) |
| `-L` | suivre les redirections |

### Débogage : si curl « ne fait rien »
Pas de sortie **ne veut pas dire** erreur : curl n'affiche que le **corps** par défaut.
Un corps vide (ex. redirection `302`) = écran vide mais requête réussie.
→ ajoute `-i` (en-têtes) ou `-v` (tout) pour voir ce qui se passe.
→ une vraie erreur de connexion s'affiche clairement (`curl: (7) Failed to connect`).
