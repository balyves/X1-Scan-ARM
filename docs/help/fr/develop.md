# Développer

L’onglet Développer (⌥⌘3) transforme l’image affichée en positif. Rien n’est envoyé au scanner, et le master n’est jamais modifié : les réglages vont dans la recette, puis dans un export.

## Conversion {#conversion}

- Film : Positif, Négatif couleur ou Négatif N&B. Choisir un film applique la conversion à l’image affichée. Avant tout choix, le menu montre le film de Préparer › Original, et l’image s’affiche telle que numérisée. Une fois choisi, le film de Développer reste pour les images suivantes : il ne suit plus Préparer › Original. Pour un fichier ouvert, vérifiez le menu : le film de Préparer › Original ne dit rien de ce fichier.
- Un aperçu est converti une fois complet ; pendant qu’il se fait, ou s’il a été arrêté, il reste tel que numérisé.
- Un négatif est converti en densités : la densité de chaque canal, moins celle de la base du film, puis inversée. Un négatif N&B utilise la moyenne de ses trois canaux.
- Base : la base vierge du film, retirée. Pour l’instant elle est estimée sur la partie la plus claire du film, le bord vierge quand il est dans l’image ; la lumière qui passe à côté du film, les perforations et les fentes du porte-film sont écartées quand elles approchent la saturation. La ligne affiche « Estimée » et les densités R, V, B de la base. La pipette de base vient ensuite.
- Profil : « Neutre (sans profil) ». Pas encore de profil du scanner ni d’interprétation de film : les valeurs du scanner sont converties telles quelles. Le profil du scanner viendra dans une version ultérieure.
- Annuler la conversion réaffiche l’image telle que numérisée, un négatif en négatif. Le film et la base restent dans la recette : Appliquer la conversion ramène le positif.

## Niveaux de départ {#levels}

- Pour que le positif soit lisible avant les réglages de tons d’une version ultérieure, chaque canal est étiré entre ses valeurs les plus sombres et les plus claires : 0,1 % des pixels sous le noir, 0,1 % au-dessus du blanc.
- Ces niveaux sont mesurés à l’intérieur du cadre (toute l’image sur un scan, ou sans cadre), moins une marge de 3 % de chaque côté, pour que le bord du film ne compte pas. Ils sont provisoires : l’Auto et les curseurs de tons les remplaceront dans une version ultérieure.
- Une diapositive est étirée de la même façon, sur ses propres valeurs.

## À l’écran et dans le fichier {#export}

- L’image est convertie par le processeur graphique, en virgule flottante 32 bits, à partir des pixels 16 bits. À l’écran, une copie réduite adaptée au zoom est convertie, pour qu’un réglage reste fluide sur un grand scan.
- L’export en TIFF écrit le positif, d’abord tourné, redressé et recadré, puis converti avec les mêmes valeurs qu’à l’écran.
- L’export en DNG reste un négatif pour l’instant : la conversion est notée dans sa recette.
