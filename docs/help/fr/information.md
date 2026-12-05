# Informations : Histogramme, Mesures et Exposition au scan

La zone Informations est en bas du panneau, dans tous les onglets.

## Histogramme {#histogram}

- Par défaut, l’histogramme du rendu : les pixels tels que l’export les écrit (conversion, tons, couleur), en rouge, vert et bleu, avec la luminance en trait gris. L’axe suit les valeurs encodées d’un export 8 bits : les ombres ne sont pas tassées à gauche.
- La courbe en pointillé montre ce que les tons font à un gris neutre ; sans réglage de tons, c’est la diagonale.
- Un petit triangle dans un coin du haut signale que les barres s’empilent à ce bout : des pixels du cadre rendus noirs ou blancs, ou presque, bord de film compris.
- La ligne « Écrêtés » donne les parts de noir et de blanc de la zone d’analyse, les pixels que mesure l’Auto (sans la marge, ni la lumière à côté du film) : les mêmes valeurs que dans [Dynamique en densité](density-range.md#range). Un bord de film dans le cadre peut donc faire un triangle alors qu’« Écrêtés » reste à 0 %.
- « Rendu » ou « Analysée » : « Analysée » montre l’image analysée, avant la conversion, pour juger le scan lui-même.
- S’il y a un cadre, seuls les pixels dans le cadre comptent. Le zoom ne change rien à l’histogramme.
- « Logarithmique » rend visibles les petites quantités à côté des grands pics.
- La ligne du bas donne le porte-film, la résolution et, pour un master qui l’a enregistrée, la position de mise au point (« mise au point 16651 »). Les masters actuels ne l’enregistrent pas encore.

## Mesures {#measures}

- La ligne « Pointeur » donne, sous le pointeur, les valeurs R, V, B telles que l’export les écrit, puis les densités R, V, B du film.
- Les valeurs sont dans l’unité de Réglages › Affichage (0–255, pourcentage ou 16 bits). Sans conversion, ce sont les valeurs corrigées du scan.
- La zone mesurée est celle de la [pipette de gris](tool-grey-pipette.md) : environ 10 points d’écran, le grain moyenné ; à fort zoom, 5 × 5 pixels.
- Points figés : avec la [Main](tool-hand.md) choisie (H), ⌥-clic sur l’image fige un point, numéroté sur l’image (4 au plus). ⌥-clic sur un point le retire. Leurs valeurs suivent les réglages ; un point garde la zone du zoom auquel il a été figé.
- Effacer, ou Échap sur l’image quand rien d’autre ne l’utilise, retire les points. Ils disparaissent aussi avec une autre image. Ils ne vont ni dans la recette ni dans l’export.

## Densitomètre de la barre d’état {#densitometer}

- En bas de la fenêtre, à côté du zoom : R, V, B sous le pointeur tels que l’export les écrit, puis D et les densités R, V, B du film. C’est la ligne « Pointeur » de Mesures.
- L’infobulle donne la position du pixel, la taille de la zone mesurée et les valeurs brutes du capteur.

## Exposition au scan {#exposure}

- Mesurée après chaque aperçu, sur les valeurs brutes du capteur.
- « Plage CCD utilisée » : la part de la plage du capteur qu’occupe l’image.
- « écrêté » : la part des pixels trop clairs pour le capteur.
- La case « Voir les zones écrêtées et sous le bruit » montre ces pixels sur l’image : voir [Zones d’exposition](tool-exposure-zones.md).
- Un fichier 3F ouvert affiche aussi son gamma : la valeur que déclare FlexColor, retirée à l’ouverture, ou « Aucun (linéaire) » ([Ouvrir une image](open.md#types)).
- La mesure ne change rien à l’image. Pour éclaircir ou assombrir l’image convertie, voir Exposition dans [Tons](tones.md#settings).
