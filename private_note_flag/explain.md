# Cheminement - note privee exposee

## Cheminement
Le profil de wil affiche une note censee etre privee contenant le flag.

## Failles et flag
Faille — Donnee privee exposee / IDOR (Broken Access Control)
  Une note marquee comme "privee" est quand meme affichee sur la page de profil de
  wil, visible par n'importe qui. On accede donc a une donnee confidentielle d'un
  autre utilisateur sans y avoir droit, parce que le serveur ne verifie pas qui a le
  droit de voir cette note.

Flag : FLAG{1d0r_ur_pr0f1l3_1s_m1n3}