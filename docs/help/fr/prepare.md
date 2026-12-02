# Préparer : Original, Cadrage et Scan

L’onglet Préparer (⌥⌘1) décrit l’original et le cadrage de l’image, et règle le scan.

## Original {#original}

### Film {#film}

- Choisissez le type de film : Positif, Négatif couleur ou Négatif N&B.
- C’est le film de l’image affichée : la même valeur que Développer › Conversion › Film. En choisir un convertit l’image ([Développer](develop.md)).
- Pour un aperçu ou une numérisation, le choix est aussi enregistré : chaque nouvel aperçu le reprend. Un fichier ouvert garde son propre film, dans sa recette.
- Rien n’est envoyé au scanner.

### Porte-film {#holder}

- Choisissez le porte-film qui est dans le scanner.
- Seuls les porte-films cochés dans Réglages › Porte-films apparaissent.
- Le bouton {icon:more} à droite ouvre Réglages › Porte-films. Vous pouvez y ajouter un porte-film personnalisé.

## Cadrage {#framing}

Le cadrage change l’affichage et l’export. Il ne change jamais ce que le scanner numérise.

Sur un scan, le cadre n’est pas appliqué : pour l’instant, le scan couvre toujours la même zone fixe. L’orientation et l’angle sont appliqués ; le cadre tracé sur l’aperçu n’est ni affiché ni exporté. Un message le rappelle dans la section Cadrage.

### Orientation {#orientation}

- Le petit cadre à gauche montre l’état : tournée ou non, en miroir ou non.
- {icon:rotate-left} Rotation 90° antihoraire (⌘[), {icon:rotate-right} rotation 90° horaire (⌘]) et {icon:mirror} miroir horizontal.
- Les mêmes commandes sont dans le menu Image.
- Le cadre et l’angle suivent l’image.

### Proportions {#proportions}

- Libre, Original (celles de l’image), des formats courants, ou Personnalisé….
- Le bouton {icon:swap-proportions} à côté inverse largeur et hauteur (touche X en recadrage).
- Le cadenas {icon:lock-open} verrouille les proportions ; fermé {icon:lock-closed}, elles sont verrouillées : le cadre garde sa forme quand on le redimensionne.

### Angle {#angle}

- Rotation fine de l’image, en degrés, jusqu’à ±45°, au dixième de degré : champ Angle, [Règle](tool-rule.md), recette et export DNG. Le curseur règle à vue.
- Tapez une valeur (« 1,3 » ou « 1.3 »), puis appuyez sur Retour (ou la touche Entrée) pour l’appliquer. Le clavier revient ensuite à l’image.
- « −3 » et « 3° » sont compris.
- Avec le Recadrage ou la Règle, les flèches ← → vont au degré entier suivant. Avec Maj, au multiple de 5° suivant.

### Redresser {#straighten}

- « Règle » choisit la [Règle de redressement](tool-rule.md).
- « Auto (bords) » viendra dans une version ultérieure.

### Grille du cadre {#crop-grid}

- La grille affichée dans le cadre pendant le recadrage : Aucune, Tiers, Grille fine ou Croix centrale.
- « Teinte » règle la couleur et l’opacité des lignes de grille, comme le menu de la [Grille](tool-grid.md). Affichage seulement.

### Contraindre à l’image {#constrain}

- Garde le cadre entièrement dans l’image tournée, sans coins vides.

### Réinitialiser le cadrage {#reset}

- Le bouton {icon:reset} sur la ligne de titre de Cadrage remet l’orientation, les proportions, l’angle et le cadre à l’état d’origine.
- Édition › Annuler (⌘Z) le défait, tant que rien d’autre n’a changé.

### Terminé {#done}

- En recadrage, « Terminé » (Retour) garde les changements et revient à l’outil précédent.
- Échap annule les changements faits depuis l’entrée en recadrage.

## Scan {#scan}

La section Scan, la dernière de l’onglet Préparer, règle la résolution et l’échelle, et montre les tailles. Repliée, elle montre la résolution et l’échelle à côté de son titre.

### Résolution {#resolution}

- La résolution du scan, en pixels par pouce (ppp).
- Elle est enregistrée. Pour l’instant, la numérisation reste à 2 000 ppp.

### Échelle {#scale}

- La taille de la sortie par rapport à l’entrée, en pour cent.
- Elle est enregistrée. Elle sera appliquée dans une étape ultérieure ; d’ici là, la taille de Sortie n’en tient pas compte.

### Entrée et Sortie {#sizes}

- Entrée : les pixels de l’image sous le cadre, ou de toute l’image.
- Sortie : la taille du fichier que l’export écrirait, en pixels carrés (voir [Exporter](export.md#export)).

### Numériser {#scan-button}

- Le bouton « Numériser » est en bas du panneau, à côté d’« Aperçu ». Aussi : Scanner › Numériser… (⇧⌘R).
- Il faut d’abord un [dossier d’export](output.md#folder).
- Aujourd’hui, la numérisation rejoue celle de FlexColor à 2 000 ppp, avec son cadre. Le cadre du panneau ne change pas la zone numérisée, et n’est pas appliqué au scan reçu : voir [Cadrage](prepare.md#framing).
- « Arrêter » (⌘. ou Échap) l’interrompt.
- À la fin, le [master DNG](master.md#master) est enregistré dans le dossier d’export, avec sa recette.
