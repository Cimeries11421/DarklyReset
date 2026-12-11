# Cours — Path Traversal (Directory Traversal / LFI)

Fiche théorique prise pendant le projet Darkly (session du 11/12).
Exemple rattaché au challenge : flag `path_traversal` via
`GET /projects/download?file=../../data/private_notes.txt`.

Fiches cousines : [Contrôle d'accès/IDOR](COURS_controle_acces_IDOR.md) ·
[XML/XXE](COURS_XML_XXE.md).

---

## 1. C'est quoi, et d'où vient le nom

**Path traversal** = *traverser le chemin* = se déplacer dans l'arborescence des
fichiers du serveur pour sortir du dossier prévu et lire des fichiers qu'on ne devrait
pas voir.

Le nom vient du mécanisme : **`../`**
- `..` = le **dossier parent** (remonter d'un cran)
- `/` = séparateur de dossiers
- `../../` = remonter de 2 crans, puis on redescend ailleurs

> **L'image :** un guichet. Tu donnes un **nom de fichier** sur un papier, l'employé
> va le chercher. Le path traversal, c'est écrire *« le fichier 2 salles plus loin,
> dans le bureau privé »* — et l'employé, trop bête, va quand même te le chercher.

Synonymes : *directory traversal* ; **LFI** (Local File Inclusion) quand ça sert à
lire/inclure un fichier local.

---

## 2. La cause : un chemin construit avec un input client

La faille existe dès qu'un **paramètre fourni par l'utilisateur** sert à construire un
**chemin de fichier**, sans nettoyage :

```python
# code VULNÉRABLE
open(base_dir + "/" + request.args["file"])   # file = "../../data/private_notes.txt"
# -> open(".../projects/../../data/private_notes.txt") -> remonte hors de base_dir
```

Le serveur **colle** ton texte au dossier de base et l'ouvre. Si tu mets `../`, le
système de fichiers remonte réellement → tu sors de la zone prévue.

Dans Darkly, le fichier cible l'avoue lui-même :
`« /projects/download joins paths without sanitizing »`.

---

## 3. Comment on le repère

**Réflexe :** tout paramètre dont la valeur est un **nom de fichier** est suspect.
`file=`, `path=`, `download=`, `doc=`, `page=`, `template=`, `img=`…

**Le test témoin :** viser un fichier qui existe sur tout Linux et lisible par tous :

```
?file=../../../../etc/passwd
```

Si on voit `root:x:0:0:...` → traversal confirmé.

---

## 4. Lire les réponses = la vraie technique

On ne devine pas au hasard : on **compare les messages d'erreur**. Dans Darkly :

| Payload | Réponse | Ce que ça apprend |
|---|---|---|
| `../../../../etc/passwd` | `forbidden` | un garde-fou existe (hors périmètre) |
| `../data/private_notes.txt` | **`not found`** | 🔑 un `../` **passe** ! mauvais niveau |
| `../../data/private_notes.txt` | **le fichier** | bonne profondeur |
| `../../../data/private_notes.txt` | `forbidden` | trop loin |

**Le déclic : `not found` ≠ `forbidden`.** Deux erreurs différentes = deux
comportements internes différents. `not found` prouve que `..` n'est **pas** bloqué →
le traversal marche, il faut juste la bonne **profondeur** → on incrémente les `../`.

---

## 5. Quoi viser (la cible utile)

- `/etc/passwd` sert à **prouver** la faille.
- Pour le **flag / l'impact**, il faut une **cible sensible**. Souvent on l'apprend par
  une **autre fuite**. Ici : les en-têtes de `/backup` donnaient
  `x-backup-exclude: data/private_notes.txt`. Le nom **"private note"** + l'exclusion
  des sauvegardes = fichier à ne pas voir = cible idéale.

> **Une fuite en amène une autre.** Les headers donnent *le nom du fichier*, le
> paramètre `file=` donne *le moyen de le lire*. L'exploit = l'assemblage des deux.

**Shopping list** d'un attaquant une fois le traversal trouvé : code source de l'appli
(`main.py` → toutes les autres failles + secrets), fichiers `.env`/config, base de
données (`pb_data`), clés SSH (`~/.ssh/id_rsa`), `/etc/passwd`. Une fonction « lire un
fichier » sans garde-fou = **lire n'importe quel fichier**.

---

## 6. Remédiation

- **Ne jamais** construire un chemin par concaténation avec un input client.
- **Normaliser** le chemin final (`realpath`) et **vérifier** qu'il reste dans le
  dossier autorisé ; refuser sinon.
- Mieux : **liste blanche** — un identifiant → un fichier connu, pas de chemin libre.
- Bonus Darkly : supprimer les en-têtes `x-backup-*`, `x-42-internal` (ils donnent la
  cible).

> ⚠️ Mettre un **filtre** qui bloque la chaîne `../` ne suffit pas : contournable par
> encodage (`..%2f`), double-encodage (`..%252f`), ou `....//`. La **seule** défense
> fiable = normaliser + vérifier le périmètre.

---

## 7. Catégorie OWASP

| Notion | Catégorie OWASP |
|---|---|
| Path traversal (`/projects/download?file=`) | **Broken Access Control** (A01) |
| Fuite d'infos via en-têtes `/backup` | Security Misconfiguration / Information Disclosure |

> Faille voisine mais différente : la **fuite d'info via les en-têtes HTTP**
> (`x-backup-exclude`…) est une info disclosure *via headers* — à ne pas confondre avec
> les **commentaires sensibles dans le HTML** (cf. [IDOR](COURS_controle_acces_IDOR.md) §6).
