# Ouvrir une image

Fichier › Ouvrir… (⌘O) affiche une image enregistrée, sans le scanner : le X1 peut rester éteint.

## Ce qui peut être ouvert {#types}

- Un master DNG écrit par X1 Scan. Sa recette (orientation, angle, recadrage), enregistrée à côté, est reprise. Sans recette, l’image s’ouvre telle que numérisée. Si la recette ne peut pas être lue (écrite par une version plus récente, ou endommagée), la barre d’état le signale et l’image s’ouvre telle que numérisée.
- Un ancien fichier 3F de FlexColor (.fff, .3f) : seuls ses pixels sont lus. Ses réglages FlexColor ne sont pas lus ; une version ultérieure les lira.
- Le sélecteur ne propose que les fichiers .dng, .fff et .3f. Un DNG que X1 Scan ne lit pas (d’un appareil photo, par exemple) ou un 3F compressé est refusé avec un message.

## Lecture seule {#read-only}

- Le fichier ouvert n’est jamais écrit, ni la recette à côté de lui. Les rotations, l’angle et le recadrage faits dessus ne sont gardés que dans la recette de l’export.
- La barre d’état affiche le nom du fichier, suivi de « lecture seule ».
- Exporter écrit un nouveau fichier. Pour un master DNG, une version de ce master, écrite à côté de lui. Pour un 3F, un fichier nommé selon le modèle de nom, dans le dossier d’export ; {holder} reste vide, et {ppi} aussi quand le 3F n’indique pas de résolution.
- L’export d’un fichier ouvert ne porte ni porte-film ni propriétaire : X1 Scan ne les relit pas dans le fichier.
- L’export en DNG demande un master : il n’est pas disponible pour un 3F.
- Un aperçu ou une numérisation remplace le fichier affiché. Les rotations, l’angle et le cadre de l’aperçu reviennent tels qu’avant l’ouverture du fichier.
