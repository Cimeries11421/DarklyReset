# Cheminement — CSRF (une requête venant d'un autre site)

> Honnêteté : il n'y a pas vraiment eu de cheminement ici. Je ne trouvais pas le
> dernier flag ; une amie m'a soufflé l'indice « il faut faire une requête qui
> vient d'un autre site ». C'est le mot-clé **cross-site** → **CSRF**, et mes
> propres notes pointaient déjà `/profile/me/settings` (« POST, pas de CSRF »).

## C'est quoi une CSRF ?

**CSRF = Cross-Site Request Forgery** (falsification de requête inter-sites).

Principe : le navigateur **joint automatiquement tes cookies** à chaque requête
vers un site, **même quand c'est un autre site qui déclenche la requête**. Un
attaquant abuse de ça pour te faire envoyer, à ton insu, une requête que tu n'as
pas voulue — en profitant du fait que tu es déjà connecté·e.

Exemple (la banque) :
1. Tu es connecté·e sur `banque.com` (tu as un cookie de session valide).
2. Tu visites `site-piege.com` (lien, pub, mail).
3. Cette page contient un formulaire caché qui pointe vers `banque.com` et
   s'auto-soumet :

        <form action="https://banque.com/virement" method="POST">
          <input name="dest" value="compte-attaquant">
          <input name="montant" value="5000">
        </form>
        <script>document.forms[0].submit()</script>

4. Ton navigateur envoie le POST vers `banque.com` **avec ton cookie** (il l'ajoute
   tout seul). La banque voit une requête authentifiée → elle l'exécute.

Deux points essentiels :
- L'attaquant **ne vole pas** ton cookie : c'est ton propre navigateur qui le joint.
  Il ne fait que *déclencher* la requête.
- Il **ne voit pas** la réponse (same-origin policy) → la CSRF sert à **faire agir**
  (écrire, modifier, virer), pas à lire des données.

Le bug de fond, côté serveur : confondre « requête **authentifiée** » et « requête
**voulue** par l'utilisateur ».

**La faille CSRF, précisément :** un serveur est vulnérable quand il exécute une
action d'écriture **sur la seule foi du cookie de session**, sans vérifier que la
requête vient bien de son propre site — c'est-à-dire sans **token anti-CSRF**, sans
vérification d'**`Origin`/`Referer`**, et avec un cookie **pas en `SameSite`**.
N'importe quel site tiers peut alors déclencher l'action au nom de l'utilisateur
connecté. (C'est exactement l'état de `POST /profile/me/settings` sur Darkly.)

## 1. L'indice : « une requête venant d'un autre site »
Cross-site = CSRF. La faille vise une action d'**écriture** (POST) qui ne vérifie
pas d'où vient la requête. Cible candidate (déjà repérée dans mes notes) :
`POST /profile/me/settings` (modifie first_name / last_name / campus).

## 2. On obtient une vraie session
Pas besoin de forger quoi que ce soit : on se connecte normalement avec un vrai
compte (benjamin / azerty). Le serveur renvoie un `Set-Cookie: session=...` qu'on
garde dans `cookies.txt`.

    POST /login   (identity=benjamin@student.42.tech, password=azerty)
    -> Set-Cookie: session=...   (SameSite=Lax, mais vérifié par le navigateur seulement)

N'importe quel compte connecté convient : la faille **ne dépend pas du rôle**.

## 3. L'endpoint n'a aucune protection CSRF
Le formulaire de `/profile/me/settings` poste en `POST` **sans token anti-CSRF**
(aucun champ caché aléatoire), et le serveur **ne vérifie pas l'en-tête `Origin`**.
Donc une requête d'écriture émise depuis un autre site est acceptée telle quelle.

## 4. La requête forgée → le flag
On rejoue le POST avec notre cookie, mais en déclarant une **origine étrangère**
(`-H "Origin: http://evil.com"`) : c'est exactement ce que ferait une page piège
hébergée ailleurs.

    POST /profile/me/settings
      Cookie: session=...            (notre session)
      Origin: http://evil.com        (= un autre site)
      first_name=... last_name=... campus=...
    -> 302, location: /profile/me/settings?csrf_flag=FLAG{csrf_4ny_0r1g1n_1s_w3lc0m3}

Contrôle : avec `Origin: http://localhost:4942` (même site), la réponse est
`...?success=1` — pas de flag. C'est bien le caractère **cross-site** qui déclenche.

    Flag : FLAG{csrf_4ny_0r1g1n_1s_w3lc0m3}

## La faille
`POST /profile/me/settings` accepte une requête d'écriture de **n'importe quelle
origine** : pas de token anti-CSRF, pas de vérification `Origin`/`Referer`. Un
attaquant peut héberger une page qui auto-soumet ce formulaire ; la victime
connectée qui la visite voit son profil modifié à son insu.

## Pourquoi `SameSite=Lax` ne nous arrête pas (alors qu'il le devrait)

Le cookie de session est posé au login avec l'attribut `SameSite=Lax`. Cet
attribut est une **étiquette sur le cookie** : écrite une seule fois (au login),
mais appliquée à **toutes** les requêtes suivantes.

Ce que dit la règle `Lax` :

| Requête cross-site (venue d'un autre site) | Cookie envoyé ? |
|---|---|
| Navigation top-level en **GET** (clic sur un lien) | ✅ oui |
| **POST** cross-site (formulaire piège auto-soumis) | ❌ **non** |
| `fetch` / XHR / sous-ressource cross-site | ❌ non |

Donc la version **navigateur** de cette attaque (une page sur `evil.com` qui
auto-soumet `<form method="POST">` vers Darkly) serait **bloquée** : le navigateur
d'une vraie victime, voyant un POST cross-site, **refuserait de joindre le cookie
de session** → la requête partirait sans session → pas de flag.

**Alors pourquoi ça marche avec curl ?**

Parce que `SameSite` est une protection **appliquée par le navigateur**, et **curl
n'est pas un navigateur** :

- curl n'a aucune notion de « site d'où je pars » → il **n'applique pas** `SameSite`
  du tout. Il envoie le cookie qu'on lui donne (`-b cookies.txt`), point.
- surtout, avec curl **il n'y a pas de victime à protéger** : on détient déjà le
  cookie (on s'est connecté nous-même). `SameSite` sert à empêcher le navigateur
  *d'un tiers* d'envoyer le cookie à son insu — pas à empêcher le titulaire du
  cookie de forger ses propres requêtes.
- le `-H "Origin: http://evil.com"` n'est qu'une **chaîne envoyée au serveur** ; elle
  ne « parle » pas à un navigateur (il n'y en a pas). Elle ne sert qu'à tester si le
  **serveur** vérifie l'origine — et il ne la vérifie pas.

Bilan : le cookie `SameSite=Lax` est une protection **partielle, côté navigateur**.
Elle couvre la victime contre les pièges web, mais ne protège pas le **serveur**,
qui lui n'a **aucune** défense CSRF (ni token, ni vérif `Origin`). C'est ce trou
côté serveur que curl exploite directement.

## Remédiation
- **Token anti-CSRF** (la défense de référence). C'est une valeur **secrète,
  aléatoire et unique** par session/formulaire, générée par le serveur et insérée
  dans chaque formulaire en champ caché :

        <input type="hidden" name="csrf_token" value="a1b2c3...">

  À la soumission, le serveur vérifie que le token reçu correspond à celui qu'il a
  émis. Pourquoi ça bloque l'attaque : une page sur un autre site **ne peut pas
  lire** le token (la same-origin policy l'empêche de lire le HTML de notre site),
  donc elle ne peut pas l'inclure dans sa requête forgée → le serveur rejette.
  Le cookie, lui, est envoyé automatiquement, mais **pas** le token (il est dans le
  corps de la page, pas dans un cookie) → l'attaquant ne peut ni le deviner ni le
  récupérer. C'est le *synchronizer token pattern*.
- Vérifier **`Origin`/`Referer`** sur toute requête d'écriture et refuser les
  origines étrangères.
- Garder un cookie **`SameSite=Lax`/`Strict`** (défense navigateur complémentaire).

## Faille et flag
Faille — Cross-Site Request Forgery (CSRF)
  `POST /profile/me/settings` sans token ni vérif d'origine : une requête
  cross-site authentifiée est acceptée.

Flag : FLAG{csrf_4ny_0r1g1n_1s_w3lc0m3}
