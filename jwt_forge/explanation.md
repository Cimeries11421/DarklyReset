# Cheminement — forge de JWT (secret exposé → on devient qui on veut)

Faille : le **secret de signature des JWT a fuité** → on peut fabriquer une session
valide pour n'importe quel compte, jusqu'à `god`.
OWASP : Identification & Authentication Failures / Cryptographic Failures.
Cette faille ne donne pas de flag propre, mais c'est l'auth-bypass qui ouvre le reste.

## 1. Point de départ : un token de student
On se connecte en tant que student (benjamin). Le cookie **`session`** EST un JWT.
On récupère ce token (panneau Storage → Cookies, ou document.cookie).

## 2. On décode le token (il est lisible par tous)
On colle le token sur un site qui le **décode** (jwt.io). Important : un JWT n'est PAS
chiffré, juste encodé en base64url → **n'importe qui peut lire le payload** sans secret.
On voit alors sa structure :

    {"sub":"...","login":"benjamin","role":"student","exp":...}

## 3. On change les valeurs pour usurper qui on veut
Dans le payload, on remplace par les valeurs de la cible (ex. sophie / god) :
- **login** : le nom du compte visé.
- **sub** : l'identifiant du compte. On le trouve **dans l'URL de la page de profil**
  (`/profile/<sub>`).
- **role** : le rôle visé (`god`). On connaît les rôles grâce aux **étiquettes/badges
  du forum** et surtout via **`/api/docs-internal`**, dont l'existence est révélée dans
  un **commentaire HTML**. Ce doc liste `role_values: [visitor, student, cadet, staff, god]`.

## 4. On a aussi le secret
Le **secret de signature** (`42network`) est laissé dans un **commentaire HTML de la
page `/staff`** (le DEPLOY LOG, visible dans le code source — inspecteur) : un log de
déploiement raconte que le secret « 42 » a été remplacé par « 42network ». C'est ce qui
permet de **re-signer** un token modifié. (Les mêmes commentaires `/staff` donnent aussi
l'existence de `/api/docs-internal` et le champ `role` de `PATCH /api/profile`.)

## 5. On re-signe et on remplace le cookie
Sur jwt.io, on met le secret `42network` dans la case de vérification → le site
**re-calcule une signature valide** pour notre payload modifié. Sans ce secret, le
serveur rejetterait le token (la signature ne correspondrait plus au contenu).
On copie le nouveau token, on le colle dans le cookie `session` : (ongle Stockage, f5)

On recharge la page → on est connecté avec le compte usurpé (god).

> Le script `script.sh` fait la même chose en ligne de commande (forge + preuve),
> sans dépendre d'un site externe.

## Impact
Usurpation totale de n'importe quel compte, y compris l'administrateur (`god`), sans
connaître aucun mot de passe. Un attaquant contourne toute l'authentification.

## Remédiation
- Garder le **secret JWT hors du code et des pages** (variable d'environnement / coffre),
  jamais dans un commentaire HTML ni un endpoint lisible.
- Utiliser un **secret long et aléatoire** (pas « 42network »).
- Le changer (rotation) puisqu'il a fuité ; invalider les tokens existants.
- Idéalement, signature **asymétrique** (RS256) : le serveur signe avec une clé privée
  jamais exposée, les clients ne peuvent que vérifier.

## Faille (pas de flag)
Secret JWT exposé → forge de session arbitraire (auth-bypass). Préalable aux autres
exploitations (XXE, PocketBase, etc.).
