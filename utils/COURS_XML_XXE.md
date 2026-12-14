# Cours — XML, entités et faille XXE (+ SSRF)

Fiche théorique prise pendant le projet Darkly (session du 11/12).
Exemples rattachés au challenge : l'import d'agenda XML (`/agenda/import`) et la lecture
de `/internal/config` qui fait fuiter la clé JWT + les creds admin.

Fiche cousine : [JWT/SSO](COURS_SSO_JWT.md) (ce que la clé volée permet de forger) et
[Contrôle d'accès/IDOR](COURS_controle_acces_IDOR.md) (restriction par rôle vs par origine).

---

## 1. C'est quoi un fichier XML ?

XML (*eXtensible Markup Language*) = une façon de **ranger de l'information dans du texte**,
avec des **balises** qui disent ce que chaque donnée représente. C'est le cousin du HTML,
mais au lieu d'**afficher** une page, il sert à **transporter des données** entre programmes.

Les balises vont **toujours par paire** : une ouvrante `<titre>` et une fermante `</titre>`,
la donnée est au milieu. On peut les imbriquer.

Exemple (le format exact attendu par Darkly) :

```xml
<agenda>
  <event>
    <title>Réunion projet Darkly</title>
    <date>2026-12-11</date>
  </event>
</agenda>
```

Ça se lit comme des boîtes dans des boîtes : un `agenda` contient un `event`, qui contient
un `title` et une `date`. **Rien de dangereux ici** : ce sont juste des données.

---

## 2. XML ressemble à HTML — mais ce n'est pas pareil

Les deux sont des **langages à balises** (markup), de la même famille → ils se ressemblent à
l'écran. Mais ils ne servent pas à la même chose :

| | **HTML** | **XML** |
|---|---|---|
| But | **afficher** une page (titres, boutons, images…) | **transporter/ranger des données** |
| Les balises | **fixes et prédéfinies** (`<p>`, `<div>`, `<a>`…), le navigateur sait ce qu'elles veulent dire | **inventées par toi** (`<agenda>`, `<event>`…), sens libre |
| Qui le lit | un **navigateur** (pour te montrer qqch) | un **programme/serveur** (pour traiter des données) |
| Rigueur | tolérant (balise mal fermée → passe souvent) | **strict** (balise non fermée → erreur) |

- Le « X » = **eXtensible** : en XML **tu crées tes propres balises**. En HTML, non.
- En HTML `<title>` a un sens imposé ; en XML `<title>` ne veut dire que ce que l'appli décide.
- Il existe **XHTML** = du HTML qui suit les règles strictes du XML (preuve qu'ils sont cousins).
- ⚠️ **La fonction qu'on détourne pour le XXE (les entités externes) existe en XML, PAS en HTML.**
  C'est pour ça que la faille s'appelle **XML** External Entity.

---

## 3. Les entités XML (= des raccourcis/variables)

XML permet de définir des **entités** : des sortes de variables, déclarées dans un bloc
`<!DOCTYPE ... [ ... ]>` en haut du fichier.

Entité **normale** (inoffensive) :

```xml
<!DOCTYPE agenda [
  <!ENTITY ville "Lyon">
]>
<agenda>
  <event>
    <title>Réunion à &ville;</title>
    <date>2026-12-11</date>
  </event>
</agenda>
```

Au parsing, le serveur **remplace** `&ville;` par `Lyon`. Le titre devient « Réunion à Lyon ».
Pratique, et sans danger.

---

## 4. Le piège : l'entité EXTERNE → le XXE

XML permet aussi de pointer une entité vers une **ressource extérieure**, avec le mot-clé
**`SYSTEM`**. Là, au lieu d'un texte, l'entité dit au serveur :
*« va chercher le contenu de ce fichier / cette URL et mets-le ici »*.

Exemple de fichier **piégé** (lecture d'un fichier local) :

```xml
<!DOCTYPE agenda [
  <!ENTITY xxe SYSTEM "file:///etc/passwd">
]>
<agenda>
  <event>
    <title>&xxe;</title>
    <date>2026-12-11</date>
  </event>
</agenda>
```

Ligne par ligne :
- `<!ENTITY xxe ...>` → je crée une entité `xxe`.
- `SYSTEM "file:///etc/passwd"` → au lieu d'un texte, je lui dis d'aller lire le **fichier
  `/etc/passwd`** du serveur.
- `<title>&xxe;</title>` → j'utilise l'entité **à un endroit que le serveur va me réafficher**
  (le titre de l'événement importé = le **point de sortie**, là où je lirai le résultat).

**Ce qui se passe côté serveur :**
1. Il lit le `<!DOCTYPE>` et voit l'entité `xxe`.
2. Pour remplir `&xxe;`, il **ouvre vraiment** `/etc/passwd` sur sa propre machine.
3. Il colle le contenu à la place de `&xxe;`.
4. Il m'affiche l'événement « importé »… avec le fichier secret **dedans**. 🎯

> **XXE = XML External Entity** : on abuse des entités externes pour forcer le serveur à
> **aller chercher une ressource qu'on n'a pas le droit de voir** (fichier local ou URL interne)
> et à nous la renvoyer.
>
> **La racine du problème :** c'est le **serveur** qui résout l'entité, mais c'est **l'attaquant**
> qui écrit le XML. On glisse une instruction cachée, le parseur obéit.

---

## 5. Les deux usages du XXE

| Usage | Entité | Effet |
|---|---|---|
| **Lire un fichier local** | `SYSTEM "file:///etc/passwd"` | exfiltration de fichiers du serveur |
| **Requête réseau interne (SSRF)** | `SYSTEM "http://127.0.0.1:4942/internal/config"` | faire faire au serveur une requête qu'on ne peut pas faire soi-même |

Le 2ᵉ usage s'appelle aussi **SSRF** (*Server-Side Request Forgery*) : on utilise le serveur
comme **relai** vers une ressource qu'on ne peut pas atteindre directement.

---

## 6. Pourquoi le XXE/SSRF marche là où le rôle échoue (restriction par ORIGINE)

Point crucial compris sur Darkly : `/internal/config` renvoie `forbidden` **même** en forgeant
un JWT `god`. Pourquoi ? Parce que la restriction ne porte **pas sur le rôle**, mais sur
**d'où vient la requête**.

Les commentaires le disent : *« /internal/config restricted to **localhost only** »* — pas
« staff only ».

| Type de restriction | Ce qu'il vérifie | Comment on passe |
|---|---|---|
| Par **rôle** (`/staff/dashboard`) | ton `role` dans le JWT | monter en cadet/staff/god |
| Par **origine** (`/internal/config`) | l'**IP source** (doit être `127.0.0.1`) | ❌ le rôle n'y change **rien** |

**Le piège du `127.0.0.1` dans la barre d'adresse :** quand tu tapes
`http://127.0.0.1:4942/internal/config` dans **ton** navigateur, le `127.0.0.1` désigne **ton PC**,
pas la VM. Le trajet réel :

```
Ton navigateur (PC) → NAT VirtualBox → la VM → l'appli FastAPI
```

L'appli voit arriver la requête **depuis la passerelle NAT** (ex. `10.0.2.2`) = de l'extérieur.
Pour elle, tu n'es **pas** localhost → `forbidden`. Personne depuis l'extérieur ne peut « être »
le localhost de la VM.

**Comment le XXE contourne ça :** l'entité `SYSTEM "http://127.0.0.1:4942/internal/config"` est
résolue **par le processus FastAPI, sur la VM**. Là, `127.0.0.1` = **la VM elle-même**. La requête
part de l'appli vers l'appli, en interne, sans sortir → la source **est** vraiment localhost →
ça passe → le serveur récupère le contenu et me le recolle dans le titre.

> On ne peut pas **être** le localhost de la VM depuis l'extérieur. Mais avec le XXE, on **force
> la VM à se faire la requête à elle-même** — et elle, elle a le droit. C'est ça le SSRF :
> utiliser le serveur comme **intermédiaire de confiance** pour atteindre ce qui lui est réservé.

---

## 7. Application concrète à Darkly

- Indices (commentaires `/staff` + bandeau staff d'emilie) : *« XML parser: stdlib ET (unsafe) »*,
  *« disabled defusedxml »*, *« XML agenda import not validated server-side »*,
  *« /internal/config (localhost only) »*. → parser XML **sans** protection = entités externes **actives**.
- Endpoint vulnérable : **`POST /agenda/import`**, multipart, champ `file` (upload `.xml`).
  Le `<title>` importé est **réfléchi** dans le tableau « Imported events » = point de sortie.
- `file://` **ne marche pas** ici (entité fichier ignorée). `http://` **marche** (XXE → SSRF).
- Payload qui sort le flag :

```xml
<?xml version="1.0"?>
<!DOCTYPE agenda [ <!ENTITY xxe SYSTEM "http://127.0.0.1:4942/internal/config"> ]>
<agenda><event><title>&xxe;</title><date>2026-12-11</date></event></agenda>
```

- Contenu obtenu via la XXE (`/internal/config`) :

```json
{"jwt_secret":"42network","pb_admin_email":"admin@42network.local",
 "pb_admin_password":"Darkly42Admin!","app_version":"1.0.0",
 "campus":"wilcity","darkly_flag":"FLAG{d3fus3dxml_n3xt_spr1nt_pr0m1s3}"}
```

→ La XXE est la **pièce maîtresse** : elle livre d'un coup le **secret JWT** (→ forger n'importe
quel compte staff/god, cf. [COURS_SSO_JWT](COURS_SSO_JWT.md)) **et** les **creds admin PocketBase**
(→ dernier palier de privilèges).

> ⚠️ Piège pratique rencontré : l'import XXE **fait pendre les workers** (le serveur s'auto-appelle
> sur `:4942`). Si on enchaîne les requêtes, ça sature et renvoie `HTTP 000` (timeout, pas 403).
> Récupération : **reboot à froid de la VM** (poweroff + startvm), puis **un seul** appel propre.

---

## 8. La remédiation (côté défense)

- **Désactiver la résolution des entités externes** dans le parseur XML. En Python :
  remplacer `xml.etree` par **`defusedxml`** (c'est littéralement le TODO d'emilie :
  *« replace stdlib xml.etree with defusedxml »*).
- Ne jamais faire confiance à un fichier uploadé : **valider côté serveur**.
- Pour `/internal/config` : ne pas se reposer uniquement sur « localhost only » (contournable par
  SSRF) ; ne pas exposer de secrets via un endpoint HTTP interne.

> **En une phrase : pas de XML → pas de XXE.** La faille vit entièrement dans la façon dont le
> serveur **parse** le XML qu'on lui envoie. Coupe les entités externes, le piège ne marche plus.
