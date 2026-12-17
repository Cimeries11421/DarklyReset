# Cheminement — doc interne de l'API exposée

Un commentaire HTML pointe `/api/docs-internal` (« still accessible without staff
check »). Il suffit d'être connecté avec un simple compte student (benjamin), pas besoin
d'être staff : on y accède et la doc interne nous est servie, alors qu'elle devrait être
réservée au staff.

Cette doc liste les champs modifiables d'un profil (dont `role`) et des routes comme
`GET /api/grades?student={id}` — ce qui ouvre ensuite les failles `upgrade_role` et
`sub_profile`.

## La faille
Un endpoint interne est accessible à n'importe quel compte connecté, sans contrôle du
rôle staff (Broken Access Control).

## Remédiation
Réserver `/api/docs-internal` au staff (sinon 403) et ne pas exposer la doc interne de
l'API en production.
