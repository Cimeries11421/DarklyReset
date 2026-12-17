# Darkly v2 — Walkthrough de l'audit

Ce document raconte **comment j'ai audité Darkly v2**, dans l'ordre où j'ai avancé :
ce que j'ai remarqué, ce que ça m'a poussée à essayer, et **comment une faille en a
débloqué une autre** jusqu'aux 10 flags. C'est le fil de l'audit ; le détail technique
de chaque exploitation (script + remédiation) est dans le `explanation.md` du dossier
indiqué, et chaque `exploit.sh` reproduit la prise du flag.

Cible : application web (FastAPI + PocketBase) servie sur le port **4942** (PocketBase
sur **8090**), dans une VM. Connexion avec le compte `benjamin@student.42.tech` ; à
défaut, on forge un cookie de session (voir plus bas, `jwt_forge`).

---

## Point de départ : lire ce que le site laisse traîner

Premier réflexe sur chaque page : **afficher le code source** (`Ctrl+U`). Et là, le
site parle tout seul. Les développeurs ont laissé des **commentaires HTML** et des
**deploy logs** qui en disent beaucoup trop :

- un commentaire pointe `/api/docs-internal`, « encore accessible sans être staff » ;
- un deploy log annonce *« jwt secret was "42", wil changed it to "42network" »* ;
- un autre : *« quick fix on file upload (removed the whitelist entirely) »* ;
- sur `/staff`, un encadré « Platform status » affiche *« XML parser: stdlib ET (unsafe) »*.

Rien qu'avec ça, j'ai ma feuille de route. Je file lire **`/api/docs-internal`** : la
doc interne de l'API, accessible même en simple student, qui liste les champs
modifiables d'un profil (dont `role`), les rôles valides, et des routes comme
`GET /api/grades`. C'est la carte qui va servir pour plusieurs failles.

## Premières prises : le contrôle d'accès est cassé

**Je m'auto-promeus.** La doc dit que `role` est modifiable via `PATCH /api/profile`.
J'essaie avec le compte benjamin : le serveur accepte et me passe `student → cadet`
(staff et god, eux, sont refusés). La page `/staff/dashboard`, désormais accessible,
affiche le flag.
→ `FLAG{just_p4tch_y0ur_0wn_r0l3_lol}` — détail dans `upgrade_role_flag/`.

**Je lis les notes d'un autre.** Toujours dans la doc interne, la route
`GET /api/grades?student={id}` renvoie un champ `flag`. Je récupère l'identifiant
(`sub`) d'un autre étudiant sur sa page de profil, je mets **son** id à la place du
mien, et je lis ses notes privées.
→ `FLAG{md5_1s_4_n4m3pl4t3_n0t_4_l0ck}` — détail dans `sub_profile_flag/`.

**Une note « privée » qui n'en est pas une.** Sur le profil de wil, une note marquée
« privée » est en réalité affichée à tout le monde — et elle contient un flag.
→ `FLAG{1d0r_ur_pr0f1l3_1s_m1n3}` — détail dans `private_note_flag/`.

## Côté authentification

**Reset de mot de passe cassé.** Un message du forum met sur la piste de la
réinitialisation. En regardant comment elle marche, le token de reset se révèle être
tout simplement `md5(email)` : il est donc **prévisible**. Je le forge moi-même et je
change le mot de passe de la cible, sans rien demander au serveur.
→ `FLAG{r3s3t_t0k3n_w4s_just_md5_lol}` — détail dans `change_Password_flag/`.

**Je forge n'importe quelle session.** Le deploy log m'avait donné le secret de
signature des JWT (`42network`). Je décode mon token (lisible par tous), je change le
rôle en `god`, je re-signe avec le secret, et je remplace mon cookie. J'ai alors une
session valide pour le compte et le rôle que je veux. *(Pas de flag propre, mais c'est
l'auth-bypass qui ouvre la suite.)*
→ détail dans `jwt_forge/`.

## Le serveur lit ses propres fichiers (et j'y trouve les clés de la base)

**XXE sur l'import d'agenda.** Le « Platform status » annonçait un parser XML non
sûr. Sur `/agenda/import`, je peux envoyer du XML ; j'ajoute une **entité externe** qui
fait lire au serveur son endpoint interne `/internal/config` (XXE → SSRF). La réponse
me renvoie le flag **et** les identifiants admin de PocketBase.
→ `FLAG{d3fus3dxml_n3xt_spr1nt_pr0m1s3}` — détail dans `XXE_flag/`.

**Accès total à la base.** Avec ces identifiants admin, je me connecte au panneau
PocketBase (port 8090). J'ai alors toute la base ; le flag est dans un enregistrement
de la collection `internal_audit`. C'est le **chaînage** : une faille (XXE) en débloque
une autre (accès admin).
→ `FLAG{th3_und3rsc0r3_sl4sh_kn0ws_th3_w4y}` — détail dans `pocketbase_flag/`.

**Path traversal.** La page `/backup` répond 403 mais **fuite dans ses en-têtes** le
chemin d'un fichier interne (`data/private_notes.txt`). Or `/projects/download?file=`
colle le nom de fichier sans le nettoyer : avec des `../` je remonte l'arborescence
jusqu'à ce fichier et je lis le flag.
→ `FLAG{d0t_d0t_sl4sh_4ll_th3_w4y_d0wn}` — détail dans `path_traversal_flag/`.

## Upload et XSS

**Upload non restreint.** Le deploy log disait que la whitelist d'upload avait été
retirée. Je teste : sur l'avatar du profil, j'envoie un `evil.sh` (pas une image). Le
serveur l'accepte, le stocke et le sert — et affiche le flag.
→ `FLAG{unr3str1ct3d_upl0ad_g0_brrr}` — détail dans `upload_flag/`.

**XSS stocké via le bot modérateur.** Sur `/forum/new`, le contenu est réfléchi sans
échappement. Je poste un message avec un `<img onerror=...>` qui envoie le cookie vers
un **log d'exfiltration ouvert** (`/api/collect`). Le **bot modérateur** (un navigateur
headless) ouvre chaque thread et exécute mon JS : son cookie `flag` atterrit dans le
log, où je le récupère.
→ `FLAG{xss_st0r3d_1s_n0t_4_f34tur3_w1l}` — détail dans `xss_stored_flag/`.

## Dernière prise : CSRF

Il me manquait un flag. L'indice : « une requête qui vient d'un autre site » →
cross-site → **CSRF**. `POST /profile/me/settings` exécute une écriture sur la seule
foi du cookie, sans token anti-CSRF ni vérification de l'`Origin`. Je rejoue la requête
avec une origine étrangère (`Origin: http://evil.com`) et le serveur l'accepte.
→ `FLAG{csrf_4ny_0r1g1n_1s_w3lc0m3}` — détail dans `csrf_flag/`.

---

## Les 10 flags

| Ordre | Dossier | Flag |
|---|---|---|
| 1 | `upgrade_role_flag` | `FLAG{just_p4tch_y0ur_0wn_r0l3_lol}` |
| 2 | `sub_profile_flag` | `FLAG{md5_1s_4_n4m3pl4t3_n0t_4_l0ck}` |
| 3 | `private_note_flag` | `FLAG{1d0r_ur_pr0f1l3_1s_m1n3}` |
| 4 | `change_Password_flag` | `FLAG{r3s3t_t0k3n_w4s_just_md5_lol}` |
| 5 | `XXE_flag` | `FLAG{d3fus3dxml_n3xt_spr1nt_pr0m1s3}` |
| 6 | `pocketbase_flag` | `FLAG{th3_und3rsc0r3_sl4sh_kn0ws_th3_w4y}` |
| 7 | `path_traversal_flag` | `FLAG{d0t_d0t_sl4sh_4ll_th3_w4y_d0wn}` |
| 8 | `upload_flag` | `FLAG{unr3str1ct3d_upl0ad_g0_brrr}` |
| 9 | `xss_stored_flag` | `FLAG{xss_st0r3d_1s_n0t_4_f34tur3_w1l}` |
| 10 | `csrf_flag` | `FLAG{csrf_4ny_0r1g1n_1s_w3lc0m3}` |

Au total, **15 vulnérabilités distinctes** sont documentées (les 10 ci-dessus + la forge
JWT, l'exposition de `/api/docs-internal`, les commentaires HTML sensibles, la fuite
d'en-têtes de `/backup` et le log d'exfiltration `/api/collect`). Le « comment ça
marche » et le « comment corriger » de chacune sont dans le `explanation.md` du dossier.
