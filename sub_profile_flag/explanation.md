# Cheminement — accès aux notes d'un autre étudiant

## 1. Reconnaissance : la zone staff parle d'une API interne
On va sur `/staff` et on inspecte la page (clic droit → inspecter / `Ctrl+U`). Dans
les commentaires HTML laissés par les devs, l'un dit que `/api/docs-internal` est
encore accessible sans être staff ("still accessible without staff check"). On a donc
l'adresse d'une doc d'API interne, qu'on n'est pas censé pouvoir lire.

## 2. Lire la doc interne
On va sur `/api/docs-internal` (accessible par tout le monde, même en student). Elle
décrit les routes de l'API. Celle qui nous intéresse est la méthode **GET** sur les
`grades` (les notes) :
- champs d'une note : `["id","student","project","score","flag"]` — il y a un champ `flag` ;
- note de la doc : *"flag field accessible via `GET /api/grades?student={id}`"*.

Donc la doc nous dit elle-même comment récupérer les infos (notes + flag) d'un profil
**à partir de son identifiant** (`student={id}`).

## 3. Récupérer l'identifiant de la cible
Le `{id}` attendu est le `sub` (l'identifiant interne) de l'étudiant visé. On le
récupère sur sa page de profil public. Pour jdoe : `sub = z4p1cnx47mfy50f`.

## 4. Exploiter : demander les notes d'un AUTRE étudiant
On est connecté avec un compte quelconque (ici benjamin) pour avoir le cookie de
session. Puis on appelle la route en mettant le `sub` de **jdoe**, pas le nôtre :

    GET /api/grades?student=z4p1cnx47mfy50f

Le serveur répond `200 OK` avec, en JSON, toutes les notes de jdoe — dont celle du
projet Darkly qui contient le champ `flag`. On peut le faire directement dans le
navigateur (le cookie est envoyé automatiquement) ou avec le script.

## La faille, en une phrase
L'API renvoie les notes correspondant à l'identifiant fourni **sans vérifier qu'on a
le droit de voir celles de cet étudiant** : on remplace notre `sub` par celui d'un
autre et on lit ses données privées (IDOR).

## Remédiation
- Vérifier côté serveur que `student` demandé == `sub` de l'utilisateur connecté
  (ou que l'appelant est staff/god) avant de renvoyer quoi que ce soit → sinon `403`.
- Ne jamais exposer un champ secret (`flag`) dans une réponse d'API destinée au client.
- Ne pas exposer `/api/docs-internal` sans contrôle d'accès (il sert de carte à l'attaque).

## Failles et flag
Faille 1 — IDOR / contrôle d'accès cassé (Broken Access Control)
  La route `GET /api/grades?student={id}` renvoie les notes de l'identifiant fourni
  sans vérifier les droits de l'appelant. Connecté en benjamin, on met le `sub` de
  jdoe (`z4p1cnx47mfy50f`) et on accède à ses notes privées, flag compris.

Faille 2 — Exposition d'un endpoint interne (Security Misconfiguration) (on a deja eu ce flag, compte pour 1)
  La doc interne `/api/docs-internal` est accessible sans être staff. Elle documente
  elle-même comment lire le champ `flag` par identifiant, c'est-à-dire la carte qui
  permet d'exploiter la faille 1.

Faille 3 — Commentaires sensibles laissés dans le HTML (Information Disclosure) (compte 1x, aussi dans upgrade_role)
  Le code source de `/staff` contient des commentaires HTML laissés par les devs,
  lisibles par tout le monde (Ctrl+U). L'un d'eux donne l'adresse de l'API interne
  `/api/docs-internal`. C'est grâce à ce commentaire qu'on trouve le chemin de l'API,
  puis la requête `GET /api/grades?student={id}` qui permet l'exploit.

Flag : FLAG{md5_1s_4_n4m3pl4t3_n0t_4_l0ck}
