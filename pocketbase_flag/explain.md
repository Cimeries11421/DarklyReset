# Cheminement — admin PocketBase (creds exposés → accès total à la base)

Faille : les **identifiants admin PocketBase** traînent dans un endpoint interne. Récupérés
via la XXE, ils donnent un accès **administrateur** à toute la base de données.
OWASP : Identification & Authentication Failures / Sensitive Data Exposure.

## 1. On a les creds admin (grâce à la XXE)
La faille XXE (`/agenda/import` → `/internal/config`) a fuité :

    admin@42network.local / Darkly42Admin!

C'est le chaînage : une faille (XXE) en débloque une autre (accès admin PocketBase).

## 2. On se connecte à l'admin PocketBase
PocketBase écoute sur le port **8090** (vu dans le Platform status de `/staff` et dans les
headers `x-pocketbase`). On ouvre l'admin : `http://localhost:8090/_/`, login avec les creds
ci-dessus. (Le `script.sh` fait pareil via l'API : `POST /api/.../auth-with-password` → token.)

## 3. On explore les collections → le flag
Une fois admin, on a **toute la base** : `users`, `grades`, `posts`, `internal_audit`…
Dans la collection **`internal_audit`**, un enregistrement contient dans son champ `note` :

    god-tier export OK — flag retained for the security audit:
    FLAG{th3_und3rsc0r3_sl4sh_kn0ws_th3_w4y}

(Le `script.sh` lit directement `/api/collections/internal_audit/records` avec le token admin
et `grep` le flag.)

## Impact
Accès administrateur complet à la base de données : lecture/écriture de tous les
utilisateurs, notes, flags… Compromission totale des données.

## Remédiation
- Ne jamais stocker les identifiants admin dans un endpoint/fichier accessible (`/internal/config`).
- Mot de passe admin fort + rotation (il a fuité).
- Restreindre l'accès au panneau admin PocketBase (réseau interne / IP autorisées uniquement).

## Faille
Identifiants admin exposés → accès total à la base PocketBase.
Flag : FLAG{th3_und3rsc0r3_sl4sh_kn0ws_th3_w4y}
