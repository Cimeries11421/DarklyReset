# Cheminement — path traversal (on remonte l'arborescence)

## 1. /backup fuite des infos dans ses headers
On va sur `/backup` (403), mais ses en-têtes de réponse donnent :

    x-backup-exclude:  data/private_notes.txt

Rien que par son nom — **"private note"** — on sait que c'est un fichier qu'on ne
devrait pas voir. On garde le chemin : cible à récupérer plus tard.

## 2. On peut télécharger des fichiers
Sur `/projects`, les liens sont du type `/projects/download?file=welcome.pdf`. Le
paramètre `file=` est un nom de fichier qu'on fournit → on peut peut-être lire le
fichier vu plus tôt.

## 3. On remonte l'arborescence
On sort du dossier des PDF avec `../` et on cherche la bonne profondeur :

    file=../data/private_notes.txt       -> not found   (un ../ passe !)
    file=../../data/private_notes.txt    -> le fichier

## 4. Le flag
    GET /projects/download?file=../../data/private_notes.txt
    -> recovery_flag=FLAG{d0t_d0t_sl4sh_4ll_th3_w4y_d0wn}

## La faille
`/projects/download` colle le nom de fichier fourni au dossier de base sans le
nettoyer, donc `../` nous laisse lire des fichiers internes. (N'importe quel compte
connecté suffit.)

## Remédiation
- Ne pas construire un chemin avec un input client ; normaliser et vérifier qu'il
  reste dans le dossier autorisé (ou servir par liste blanche).
- Supprimer les en-têtes `x-backup-*`, `x-42-internal` (fuite d'info).

## Failles et flag
Faille 1 — Path Traversal (Broken Access Control)
  `/projects/download?file=` sans sanitation : `../` sort du dossier et lit
  `data/private_notes.txt`.

Faille 2 — Fuite d'info via les en-têtes HTTP (Information Disclosure)
  `/backup` fuite des en-têtes internes qui nous donnent la cible.

Flag : FLAG{d0t_d0t_sl4sh_4ll_th3_w4y_d0wn}
