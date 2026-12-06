# Ouvrir une image

Fichier › Ouvrir… (⌘O) affiche une image enregistrée, sans le scanner : le X1 peut rester éteint.

## Ce qui peut être ouvert {#types}

- Un master DNG écrit par X1 Scan. Sa recette (orientation, angle, recadrage), enregistrée à côté, est reprise. Sans recette, l’image s’ouvre telle que numérisée. Si la recette ne peut pas être lue (écrite par une version plus récente, ou endommagée), la barre d’état le signale et l’image s’ouvre telle que numérisée.
- Un ancien fichier 3F de FlexColor (.fff, .3f) : ses pixels et ses réglages. FlexColor enregistre les pixels d’un 3F avec un gamma (2 en général) ; X1 Scan le retire à l’ouverture, pour que la conversion travaille sur des valeurs linéaires, comme sur un master. Sans ce réglage, le fichier est pris tel quel (linéaire). Le gamma retiré s’affiche dans Informations › [Exposition au scan](information.md#exposure) et va dans la recette de l’export. Les réglages FlexColor (type de film, cadrage, niveaux…) peuvent être repris : voir [Reprendre une archive FlexColor](flexcolor.md).
- Le sélecteur ne propose que les fichiers .dng, .fff et .3f. Un DNG que X1 Scan ne lit pas (d’un appareil photo, par exemple) ou un 3F compressé est refusé avec un message.

## Lecture seule {#read-only}

- Le fichier ouvert n’est jamais écrit, ni la recette à côté de lui. Les rotations, l’angle et le recadrage faits dessus ne sont gardés que dans la recette de l’export.
- Pendant la lecture d’un gros 3F, une copie réduite s’affiche d’abord, avec un indicateur de progression dans la barre d’état.
- La barre d’état affiche le nom du fichier, suivi de « lecture seule ».
- Exporter écrit un nouveau fichier dans le dossier d’export, nommé selon le modèle de nom, jamais à côté du fichier ouvert. {holder} reste vide, et {ppi} aussi quand le fichier n’indique pas de résolution.
- L’export d’un master ouvert garde ce que le master dit de sa numérisation : porte-film (champ Objectif) et propriétaire ; marque X1 Scan, modèle Flextight X1. L’export d’un 3F indique ce qui est connu : marque X1 Scan, modèle Flextight X1, sans porte-film ni propriétaire ; un DNG fait depuis un 3F porte aussi la matrice de couleurs provisoire de X1 Scan.
- L’export en DNG fonctionne pour les deux : un positif quand la conversion est active, sauf si Sortie › Contenu est « Tel que numérisé » ([Développer](develop.md#export)).
- Un aperçu ou une numérisation remplace le fichier affiché. Les rotations, l’angle et le cadre de l’aperçu reviennent tels qu’avant l’ouverture du fichier.
