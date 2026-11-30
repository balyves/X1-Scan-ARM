# Tons

La section Tons de l’onglet Développer (⌥⌘3) règle la lumière et le contraste de l’image convertie. Rien n’est envoyé au scanner et le master n’est jamais modifié : les réglages vont dans la recette, puis dans un export. Il faut une image convertie : choisissez d’abord un film dans [Conversion](develop.md#conversion).

## Ordre des opérations {#order}

- X1 Scan applique toujours les réglages dans cet ordre : géométrie (orientation, angle, cadre), conversion, exposition, rendu des tons et réglages de tons, tons moyens, puis couleur et sortie.
- Sans aucun réglage, l’image est exactement celle de la conversion : une recette écrite avant ces réglages s’affiche comme avant.

## Auto {#auto}

- Auto mesure les points noir et blanc de chaque canal sur la zone d’analyse (le cadre, moins les bandes hors film et la [marge](develop.md#margin)) : 0,1 % des pixels sous le noir, 0,1 % au-dessus du blanc, par défaut. Ces parts se règlent dans Réglages › Développer (avancé).
- Ces points sont toujours mesurés, dès la conversion. Le bouton Auto, dans le titre de la section, applique les parts de Réglages › Développer à l’image affichée et remet Blancs et Noirs à 0 ; les autres réglages restent.
- Chaque nouvelle conversion prend les parts de Réglages › Développer ; une image garde celles de son rendu jusqu’à un clic sur Auto.

## Les réglages {#settings}

- Exposition : de −2 à +2 IL, un gain sur la lumière, avant la courbe de rendu. +1 IL double la lumière ; ce qui dépasse le blanc est écrêté. À ne pas confondre avec Informations › [Exposition au scan](information.md#exposure), qui mesure la plage du capteur utilisée par l’aperçu.
- Rendu : la courbe de tons appliquée après l’inversion, la même pour tous les films. Linéaire (par défaut) garde la conversion telle quelle ; Standard ajoute un léger S ; Contrasté un S plus marqué ; Doux aplatit la courbe. Les flèches ‹ › à côté du menu passent au rendu précédent ou suivant sans ouvrir le menu.
- Densité : de −0,50 à +0,50 D. Déplace la plage de densités imprimée, comme un tirage plus ou moins exposé : plus haut, l’image est plus dense (plus sombre).
- Contraste : de −100 à +100. Accentue ou adoucit le milieu de la courbe ; le noir, le gris moyen et le blanc ne bougent pas.
- Lumières et Ombres : de −100 à +100. Éclaircissent ou assombrissent les tons clairs (surtout vers les trois quarts) ou les tons sombres (surtout vers le quart), sans bouger le blanc ni le noir.
- Blancs : positif, les tons les plus clairs deviennent blancs (écrêtés) ; négatif, le blanc devient un gris clair. Noirs : positif, le noir devient un gris sombre ; négatif, les tons les plus sombres deviennent noirs (écrêtés). Jusqu’à 10 % de l’échelle à ±100.
- Tons moyens : de −100 à +100, un gamma strict sur la lumière (de γ 0,50 à 2,00) : le noir et le blanc restent, les tons moyens s’éclaircissent (positif) ou s’assombrissent. L’infobulle donne le gamma.

## Annuler et réinitialiser {#undo}

- Un double-clic sur le nom d’un curseur le remet à sa valeur par défaut.
- Le bouton Réinitialiser, dans le titre de la section, remet tous les réglages de tons à leur valeur par défaut.
- Édition › Annuler (⌘Z) annule chaque réglage, un déplacement de curseur en un seul pas, Auto et Réinitialiser aussi ; ⇧⌘Z les rétablit. Un changement de cadrage, de film ou d’image vide l’historique, comme pour la réinitialisation du cadrage.
- Les réglages de tons restent d’un aperçu au suivant et à la numérisation, comme la conversion ; un fichier ouvert garde ceux de sa recette.

## À l’écran et dans le fichier {#export}

- Les tons sont calculés par le processeur graphique, dans le même passage que la conversion, pour l’écran et l’export : le TIFF et le DNG positif contiennent les mêmes valeurs qu’à l’écran ([Développer](develop.md#export)).
