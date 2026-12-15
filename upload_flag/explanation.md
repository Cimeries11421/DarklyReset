# Cheminement — upload de fichier non restreint

## 1. Reconnaissance : lire le code source de la page
Sur n'importe quelle page du site, clic droit → « Afficher le code source »
(ou `Ctrl+U`). Tout en bas, un **DEPLOY LOG** est laissé en commentaire HTML :

> v1.3.3 — wil — "quick fix on file upload" **(removed the whitelist entirely)**

→ Traduction : la **liste blanche** d'extensions autorisées pour l'upload a été
**entièrement retirée**. Autrement dit, le serveur accepte désormais
**n'importe quel type de fichier**, pas seulement des images.

## 2. Se connecter
On se connecte avec un compte quelconque (ici `benjamin`). N'importe quel compte
fait l'affaire : l'upload n'est pas réservé à un rôle particulier.

## 3. Aller sur la page de profil et uploader un non-image
Page **Profile settings**, section **Avatar / UPLOAD IMAGE**. Le formulaire a un
champ `<input type="file" name="file">`. Au lieu d'une photo, on envoie un
fichier qui **n'est pas une image** — par exemple un script shell `evil.sh` :

    #!/bin/sh
    echo "pwned - ceci n'est pas une image"

## 4. Résultat
Le serveur **accepte** le fichier (aucune vérification d'extension ni de type) :
- il affiche *« Unrestricted upload accepted: FLAG{unr3str1ct3d_upl0ad_g0_brrr} »* ;
- le fichier est **stocké et servi** depuis `/static/uploads/<id>_evil.sh`
  (accessible en HTTP 200) → preuve qu'un fichier arbitraire est bien hébergé.

## La faille, en une phrase
L'upload **ne filtre ni l'extension ni le type réel** du fichier (whitelist
retirée) → on peut déposer n'importe quoi sur un domaine de confiance.

## Impact
Selon la config du serveur de fichiers : dépôt de malware, page de phishing,
contenu actif (HTML/JS → XSS stocké), voire **exécution de code** si le dossier
d'upload est interprété (ex. `.php`). Au minimum, hébergement de fichiers
arbitraires sur un domaine de confiance.

## Remédiation
- **Whitelist** stricte d'extensions ET de types MIME réels (magic bytes), pas la
  valeur déclarée par le client.
- Renommer les fichiers, les stocker **hors de la racine web**, les servir sans
  exécution (`Content-Disposition: attachment`).
- Limiter la taille, re-encoder les images côté serveur.

## Failles et flag
Faille — Upload de fichier non restreint (Insecure Design / unrestricted file upload)
  Le formulaire d'avatar accepte n'importe quel fichier : ni l'extension ni le type
  réel (magic bytes) ne sont vérifiés. On peut donc déposer un script shell (ou tout
  autre fichier) à la place d'une image, et il est stocké puis servi par le site.

Flag : FLAG{unr3str1ct3d_upl0ad_g0_brrr}
