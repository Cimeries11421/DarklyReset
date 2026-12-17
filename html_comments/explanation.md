# Cheminement — commentaires sensibles dans le HTML

On regarde le code source des pages du site (`Ctrl+U`, ou un simple `curl`). Les
développeurs y ont laissé des commentaires HTML qui en disent beaucoup trop :
- un « deploy log » qui donne le secret de signature JWT (« ... changed it to
  "42network" ») ;
- « removed the whitelist entirely » sur l'upload de fichiers ;
- l'adresse de l'API interne `/api/docs-internal` et de `/internal/config`.

Pas besoin d'être connecté : ces commentaires sont servis à n'importe quel visiteur. Le
script récupère le HTML de la page et on les y voit.

## La faille
Des informations sensibles sont laissées en commentaire dans le HTML livré au client
(Information Disclosure). Ces indices servent de point de départ à plusieurs autres
failles (forge JWT, upload non restreint, doc interne).

## Remédiation
Retirer tout commentaire sensible du HTML (et du JS) avant la mise en production.
