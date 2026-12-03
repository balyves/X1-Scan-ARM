# Développer : Couleur

La section Couleur de l’onglet Développer (⌥⌘2) règle l’équilibre des couleurs et la saturation de l’image convertie, après les [tons](tones.md). Rien n’est envoyé au scanner et le master n’est jamais modifié : les réglages vont dans la recette, puis dans un export. Il faut une image convertie : choisissez d’abord un film dans [Conversion](develop.md#conversion).

## Balance C/M/J {#balance}

- Cyan, Magenta, Jaune : des points de tireuse, de −20 à +20. Un point vaut 0,025 D (environ 1/12 de diaphragme). Plus de cyan retire du rouge, plus de magenta retire du vert, plus de jaune retire du bleu ; une valeur négative fait l’inverse.
- Le menu Balance choisit les tons sur lesquels agissent les trois curseurs : Global (tous les tons), Hautes lumières, Tons moyens ou Ombres. Chaque plage garde ses propres points ; ils s’ajoutent à ceux de Global.
- Les trois plages se recouvrent en douceur : leur poids dépend de la luminance du pixel, et leur somme fait toujours 1 (pas de saut entre deux plages).
- Les curseurs vont par points entiers ; la [pipette de gris](tool-grey-pipette.md) (touche N) règle les points Global au dixième, que le champ affiche.

## Saturation {#saturation}

- De −100 à +100 : des couleurs plus ou moins vives autour du gris de même luminance. À −100, l’image est en noir et blanc. Les gris ne bougent jamais.

## Annuler et réinitialiser {#undo}

- Un double-clic sur le nom d’un curseur le remet à 0.
- Le bouton Réinitialiser, dans le titre de la section, remet toute la couleur à neutre, dans toutes les plages.
- Édition › Annuler (⌘Z) annule chaque réglage, un déplacement de curseur en un seul pas ; ⇧⌘Z le rétablit. Un changement de cadrage, de film ou d’image vide l’historique.
- Repliée, la section montre les points Global, « plages » si une plage a ses propres points, et la saturation ; ou « Neutre ».

## Ordre et fichier {#export}

- La couleur s’applique après les tons, sur la lumière, puis la saturation : voir l’[ordre des opérations](tones.md#order).
- Le TIFF et le DNG positif contiennent les mêmes valeurs qu’à l’écran.
