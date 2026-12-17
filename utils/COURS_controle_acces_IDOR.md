# Cours — Contrôle d'accès, IDOR, identité (`sub`) et API/JSON

Fiche théorique prise pendant le projet Darkly (session du 10/12).
Exemples rattachés au challenge : les flags `private_note` (note privée de wil) et
`sub_profile` / grades de jdoe (`GET /api/grades?student=...`).

Fiches cousines : [JWT/SSO](COURS_SSO_JWT.md) · [XML/XXE](COURS_XML_XXE.md) ·
[Notions web & curl](COURS_notions_web.md).

---

## 1. Authentification vs Autorisation (ne jamais confondre)

Deux questions différentes, posées **dans cet ordre** à chaque requête :

| | **Authentification** (authn) | **Autorisation** (authz) |
|---|---|---|
| Question | **« Qui es-tu ? »** | **« As-tu le droit de faire ça ? »** |
| Dans Darkly | le JWT prouve que tu es benjamin (signature valide) | as-tu le droit de lire *les notes de jdoe* ? |
| Si ça rate | `401 Unauthorized` (pas/plus identifié) | `403 Forbidden` (identifié, mais pas le droit) |

> **L'image :** l'authentification, c'est montrer ta carte d'identité à l'entrée.
> L'autorisation, c'est vérifier que ton badge ouvre **cette** porte-là.

La plupart des failles « Broken Access Control » viennent d'un serveur qui **authentifie bien**
(il sait qui tu es) mais **oublie d'autoriser** (il ne vérifie pas tes droits sur la donnée demandée).

---

## 2. Le `sub` : l'identité portée par le token

`sub` = **subject** = le claim standard d'un JWT (RFC 7519) qui identifie **à qui appartient le
token** = l'**identifiant unique de l'utilisateur**.

Payload typique dans Darkly :

```json
{ "sub": "8l16vboi47dmand", "login": "benjamin", "role": "cadet", "exp": 1797438916 }
```

- `sub` = **l'ID machine** (la clé de la ligne user en base, ici PocketBase) → `z4p1cnx47mfy50f`
- `login` = **le nom lisible** pour humain → `jdoe`

**À quoi sert le `sub` ?** HTTP est sans état : le serveur t'oublie entre deux requêtes. À chaque
appel il :
1. lit ton token (cookie `session`) ;
2. **vérifie la signature** (est-ce bien un token que *moi serveur* j'ai émis, non modifié ?) ;
3. si valide → lit le `sub` → « c'est l'utilisateur `8l16vboi47dmand` (benjamin) » ;
4. utilise ce `sub` pour charger ton profil, tes droits, savoir à qui sont les données, etc.

```python
user = db.get_user(token.sub)   # le sub = la clé qui relie ton token à ta ligne en base
```

**« Mais je peux mettre ce que je veux dans le `sub` ! »** — oui, *techniquement*. Mais le serveur
ne te croit que si la **signature** est valide. Changer `sub: benjamin → emilie` casse la signature
→ token rejeté (401)… **sauf si tu as la clé secrète** (d'où l'intérêt de voler `jwt_secret` via la
XXE, cf. [COURS_SSO_JWT](COURS_SSO_JWT.md)). Le `sub` est **déclaratif mais vérifié**.

- Le format du `sub` est **libre** (ID numérique, UUID, email, login, ID maison…) : chaque serveur
  décide. La **seule** règle : identifier de façon **unique** le sujet. Ce qui est universel, c'est
  sa **fonction** : « voici qui je suis ».

> `sub` = **« voici qui je suis »**. Signature = **« et voici la preuve »**.

---

## 3. IDOR = Insecure Direct Object Reference

### Le principe
Tu accèdes à l'objet d'un autre en **changeant un identifiant** dans la requête, et le serveur te
le donne **sans vérifier tes droits**.

Dans Darkly : connectée en **benjamin**, tu appelles

```
GET /api/grades?student=z4p1cnx47mfy50f      ← le sub de JDOE, pas le tien
```

Ton token reste benjamin (identité normale, signature valide). Tu changes juste le **paramètre
`student`**. Le serveur lit bien ton `sub` (benjamin)… mais **ne le compare jamais** au `student`
demandé → il renvoie les notes (+ flag) de jdoe.

```python
# code VULNÉRABLE : expose l'objet à partir de l'id fourni, sans contrôle
return db.grades(request.args["student"])

# code CORRECT : vérifie les droits
if token.sub != student and not is_staff:
    return 403
```

### ⚠️ Un identifiant visible n'est PAS une faille en soi
Idée reçue à corriger (les correcteurs 42 y tiennent) :

- Avoir un ID dans une URL est **normal et partout** (`github.com/elodie`, `youtube.com/watch?v=...`).
  Un ID **n'est pas un secret** : c'est une adresse, comme un numéro de maison. Connaître l'adresse
  ne donne pas le droit d'entrer.

| Situation | Faille ? |
|---|---|
| L'ID de jdoe est visible dans l'URL | ❌ non, normal |
| Je demande les grades de jdoe **et le serveur me les donne** (je suis benjamin) | ✅ **oui → IDOR** |

Le mot important dans IDOR n'est pas « Direct » (montrer l'ID) mais **« Insecure »** (pas de contrôle
d'accès derrière). **La vraie faille = le contrôle d'accès manquant, pas la visibilité.**

### La bonne formulation pour un `explain.md`
❌ *« la faille, c'est que l'identifiant est lisible »*
✅ *« la faille, c'est que le serveur ne vérifie pas les droits : il expose l'objet directement à
partir de l'identifiant fourni, sans contrôler que l'utilisateur connecté a le droit d'y accéder »*

### Nuance : « sécurité par l'obscurité »
Mettre des UUID aléatoires au lieu de `1,2,3…` rend la faille plus **dure à deviner**, mais **ne
corrige rien** : si on trouve l'ID (via un profil, par ex.), on accède quand même. C'est un
cache-misère, pas une serrure. **La seule vraie correction = le contrôle d'accès côté serveur.**

---

## 4. Deux cousines à ne pas confondre (même famille, mécanismes différents)

Les deux sont du **Broken Access Control**, mais ce sont **deux failles distinctes** :

| | **private_note** (`FLAG{1d0r_ur_pr0f1l3_1s_m1n3}`) | **grades/jdoe** (`FLAG{md5_1s_4_n4m3pl4t3_n0t_4_l0ck}`) |
|---|---|---|
| Ton action | **passive** : tu regardes le profil de wil | **active** : tu changes `?student=` pour l'id d'un autre |
| Le défaut | le serveur **sur-expose un champ** qui devrait être masqué (*excessive data exposure*) | le serveur **ne vérifie pas tes droits** sur l'objet demandé (*IDOR* au sens strict) |
| Où | page profil (HTML) | route API `/api/grades` |

> **L'image :** `private_note` = une maison dont **le rideau est resté ouvert** 🪟 (tu vois sans rien
> faire). `grades/jdoe` = tu **changes le numéro sur la porte** 🚪 et elle s'ouvre quand même.

---

## 5. API vs page web, et pourquoi c'est du JSON

En tapant `/api/grades` tu obtiens un pavé de texte, pas une jolie page. Normal : c'est une **API**.

| | Page web (`/profile/jdoe`) | API (`/api/grades`) |
|---|---|---|
| Renvoie | du **HTML** (mise en page) | du **JSON** (données brutes) |
| Fait pour | être lu par un **humain** 👁️ | être lu par un **programme** 🤖 |
| Ressemble à | une vraie page | `{"name":"Darkly","flag":"..."}` |

**Fonctionnement prévu :** tu ouvres `/profile` (HTML joli) → en arrière-plan, le **JavaScript** de la
page appelle `/api/grades` → l'API répond en **JSON** → le JS l'affiche joliment. Le JSON est le
« langage interne » entre navigateur et serveur.

**Le lien avec la faille :** tu n'es **pas censée** appeler l'API directement — c'est un tuyau interne
pour le JS. Mais rien ne t'empêche de taper l'URL de l'API **toi-même** : tu court-circuites
l'interface, tu parles **direct au serveur** et tu vois les données brutes — **flag compris**, alors
que l'interface normale ne te l'aurait jamais montré.

---

## 6. Information Disclosure : les commentaires sensibles dans le HTML

Le HTML envoyé au navigateur est **lisible par tous** (`Ctrl+U` / inspecter). Tout ce que les devs y
laissent en commentaire (endpoints internes, TODO, indices, références à des credentials) est
**offert à l'attaquant**. C'est une faille : **Information Disclosure** (*sensitive comments in source*).

Dans Darkly, ces commentaires (surtout sur `/staff` et la home) sont une **carte au trésor** — ils
pointent souvent vers des failles **pas encore** exploitées :

| Commentaire | Pointe vers |
|---|---|
| `JWT config endpoint moved to /internal/config (localhost only)` | cible **XXE** (clé JWT) |
| `replace stdlib xml.etree with defusedxml` | parser XML non sûr → **XXE possible** |
| `PATCH /api/profile accepts a "role" field` | escalade de rôle (Mass Assignment) |
| `/api/docs-internal still accessible without staff check` | endpoint interne exposé |
| `removed hardcoded credentials… see git history if needed` | **creds dans l'historique git** (piste) |
| `TODO: remove debug headers before v1.4` | headers de debug (autre info disclosure) |
| `migrate session cookie to httponly=true` | cookie `httponly=false` → vol de session via XSS |

> C'est **1 seule faille distincte** (des infos sensibles laissées dans le source client), même s'il y
> a plusieurs commentaires → **compte 1×**. Pas de flag dédié, mais à lister dans l'inventaire.
> ⚠️ Ne pas la confondre avec les **headers de debug** (info disclosure via les en-têtes HTTP) : autre faille.

---

## 7. Récap des catégories OWASP vues ici

| Notion | Catégorie OWASP |
|---|---|
| IDOR (grades/jdoe) | Broken Access Control |
| Note privée sur-exposée (private_note) | Broken Access Control / Excessive Data Exposure |
| Escalade de rôle via PATCH (Mass Assignment) | Broken Access Control |
| Commentaires sensibles dans le HTML | Security Misconfiguration / Information Disclosure |
| Restriction « localhost only » contournée | → voir [COURS_XML_XXE](COURS_XML_XXE.md) (restriction par origine, SSRF) |
