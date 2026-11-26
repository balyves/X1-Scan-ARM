# Master DNG

Chaque numérisation est enregistrée une fois, comme master, dans le dossier d’export (ou son sous-dossier de lot).

## Le fichier {#master}

- Chaque numérisation est enregistrée une fois comme master : un DNG linéaire, encore en négatif, ni tourné ni recadré.
- Il est compressé sans perte et contient les données de la numérisation : porte-film, résolution, cadre envoyé, date, version de l’app.
- Le champ Objectif du master contient le porte-film, en anglais, par exemple « Film holder 6×7 (50200401) » (« 6x7 » dans l’EXIF).
- Réglages › Exporter › « Propriétaire du scanner » : écrit dans chaque master (champ Propriétaire de Lightroom). Vide par défaut : rien n’est écrit.
- Il n’est jamais réécrit. Sa recette note son empreinte SHA-256.
- Il est verrouillé dans le Finder si le disque le permet. Sinon, la barre d’état indique « non verrouillé ».
- Ses couleurs sont provisoires, en attendant un profil du X1 : un négatif couleur devrait garder son masque orangé.
- Réglages › Exporter › « Enregistrer aussi un TIFF brut » ajoute un TIFF 16 bits des mêmes pixels, à côté du master. S’il ne peut pas être écrit, la barre d’état l’indique.

## Avant une numérisation {#before-scan}

- X1 Scan vérifie que le dossier d’export existe et est accessible en écriture.
- Sinon, la numérisation ne démarre pas et un message dit pourquoi.
- Si le master ne peut pas être écrit après la numérisation, « Choisir un autre dossier… » l’enregistre dans le dossier choisi, sans refaire la numérisation. Ce dossier devient le dossier d’export.
