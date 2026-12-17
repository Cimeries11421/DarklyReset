# Cheminement - escalade de privilège (on change notre propre rôle)

## 1. Aller dans la zone staff
On va sur `/staff`. On inspecte la page (clic droit -> inspecter / Ctrl+U), et on
tombe sur des commentaires HTML bizarres laissés par les devs. L'un d'eux dit que
`/api/docs-internal` est encore accessible sans être staff ("still accessible
without staff check"), et un autre que `PATCH /api/profile` accepte un champ `role`.

## 2. Lire la doc interne
On va sur `/api/docs-internal` (accessible par tout le monde, donc même en student).
Elle liste tout :
- les champs modifiables de l'utilisateur, dont `role` ;
- toutes les valeurs de rôle : visitor, student, cadet, staff, god ;
- la note : "role writable via PATCH /api/profile".

Donc on apprend qu'on peut changer notre propre rôle nous-mêmes.

## 3. Changer notre rôle
Il suffit d'être connecté avec un compte quelconque (ici benjamin, un student) pour
avoir le cookie de session, puis d'envoyer une requête qui change la valeur du rôle :

    PATCH /api/profile   {"role":"cadet"}

Le serveur accepte et nous repasse en cadet. (staff et god sont refusés :
"role not assignable". cadet est le max qu'on peut s'auto-attribuer.)

## 4. Récupérer le flag
Une fois cadet, la page `/staff/dashboard` devient accessible et affiche le flag :
"Cadet+ access granted — internal staff flag: FLAG{...}".

## La faille, en une phrase
L'API laisse le client écrire son propre champ `role` (Mass Assignment) : on monte
de student à cadet tout seul, sans aucune autorisation.

## Remédiation
- Ne jamais laisser le champ `role` modifiable par l'utilisateur (liste blanche des
  champs autorisés côté serveur = une courte liste de champs prédéfinis).
- Vérifier les droits côté serveur, pas se fier à ce que le client envoie.
- Ne pas exposer `/api/docs-internal` sans contrôle d'accès (si ce n'est pas un staff → 403 Forbidden).

## Attention
Une fois en cadet, le reset de mot de passe ne marche plus sur le compte
("Staff and god accounts use 42 SSO"). Penser à repasser en student quand on a fini,
sinon le compte est bloqué si on perd le mot de passe et le cookie.

## Failles et flag
Faille 1 — Mass Assignment / escalade de privilège (Broken Access Control)
  L'API laisse le client écrire son propre champ `role` via PATCH /api/profile. On
  s'auto-attribue donc un rôle plus élevé (student -> cadet) sans aucune autorisation.
  Le serveur fait confiance au champ envoyé par le client au lieu de l'interdire.

Faille 2 — Exposition d'un endpoint interne (Security Misconfiguration)
  La doc interne de l'API, /api/docs-internal, est accessible sans être staff. Elle
  révèle les champs modifiables de l'utilisateur et les rôles valides, c'est-à-dire
  la carte qui permet d'exploiter la faille 1.

Faille 3 — Commentaires sensibles laissés dans le HTML (Information Disclosure) (compte 1x, aussi dans sub_profile)
  Le code source de /staff contient des commentaires HTML laissés par les devs,
  lisibles par tout le monde (Ctrl+U). Ils donnent l'adresse de l'API interne
  (/api/docs-internal) et indiquent que PATCH /api/profile accepte un champ `role`.
  C'est grâce à ces commentaires qu'on trouve le chemin de l'API et les requêtes à
  faire pour l'exploit.

Flag : FLAG{just_p4tch_y0ur_0wn_r0l3_lol}
