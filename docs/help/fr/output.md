# Sortie

L’onglet Sortie (⌥⌘3) règle le fichier exporté.

## Format {#format}

- RVB 16 bits linéaire, RVB 8 bits sRVB, Gris 16 bits linéaire ou Gris 8 bits sRVB.
- Le 8 bits utilise une courbe et un profil sRVB provisoires. Il a moins de niveaux que le 16 bits linéaire.

## Compression {#compression}

- Aucune, LZW ou ZIP. Toutes sont sans perte.

## Nom de fichier {#name}

- Un modèle de nom, avec des éléments comme {roll} (pellicule), {frame} (vue), la date ou un numéro.
- Autres éléments : {holder} (format du porte-film), {ppi} (résolution d’une numérisation) et {batch} (nom du sous-dossier du lot).
- Un élément vide disparaît avec son séparateur.
- Le numéro {n} n’est jamais réutilisé dans un dossier, même après l’effacement de son fichier. Il est commun à tous les modèles de ce dossier.
- Départ ne fait pas redescendre le numéro sous le dernier utilisé dans ce dossier.
- Le nom du prochain fichier s’affiche dessous. Réglages › Exporter montre aussi celui de la prochaine numérisation.
- Le bouton {icon:more} à droite ouvre Réglages › Exporter pour modifier les modèles.

## Dossier {#folder}

- « Choisir… » choisit le dossier où l’export et la numérisation enregistrent les fichiers.
- Aussi dans Fichier › Choisir le dossier d’export…
- « Afficher dans le Finder » montre le dernier fichier exporté.

## Sous-dossier par lot {#batch}

- Réglages › Exporter › « Un sous-dossier par lot » range les fichiers dans un sous-dossier du dossier d’export.
- Son nom est un nom libre, ou la date du jour. Un nom libre vide prend la date.
- Il est créé avec le premier fichier. Le dossier d’export lui-même n’est jamais recréé.

## Master DNG {#master}

- Chaque numérisation est enregistrée une fois comme master : un DNG linéaire, encore en négatif, ni tourné ni recadré.
- Il est compressé sans perte et contient les données de la numérisation : porte-film, résolution, cadre envoyé, date, version de l’app.
- Le champ Objectif du master contient le porte-film, par exemple « Porte-film 6×7 (50200401) ».
- Il n’est jamais réécrit. Sa recette note son empreinte SHA-256.
- Il est verrouillé dans le Finder si le disque le permet. Sinon, la barre d’état indique « non verrouillé ».
- Ses couleurs sont provisoires, en attendant un profil du X1 : un négatif couleur devrait garder son masque orangé.
- Réglages › Exporter › « Enregistrer aussi un TIFF brut » ajoute un TIFF 16 bits des mêmes pixels, à côté du master. S’il ne peut pas être écrit, la barre d’état l’indique.

## Exporter {#export}

- Fichier › Exporter… (⇧⌘E) écrit l’image affichée, tournée, redressée et recadrée.
- Le fichier a des pixels carrés.
- Les pixels de l’aperçu sont plus hauts que larges : ils sont rééchantillonnés.
- Le cadre garde ses proportions : un cadre 6×6 donne un fichier carré.
- Sur un scan, le cadre n’est pas appliqué pour l’instant : Exporter tourne et redresse le scan entier. Voir [Cadrage](prepare.md#framing).
- Exporter est grisé après un aperçu arrêté ou en échec, même si toutes ses lignes étaient arrivées. Refaites un aperçu.
- Une recette (`.x1recipe.json`) est écrite à côté.
- Une numérisation enregistrée n’est jamais remplacée : ses versions s’appellent _v1, _v2…
- Un fichier existant n’est jamais écrasé.
