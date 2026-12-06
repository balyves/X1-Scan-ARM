# Reprendre une archive FlexColor

Un ancien fichier 3F (.fff, .3f) garde les réglages que FlexColor y a enregistrés. X1 Scan peut les reprendre à l’ouverture, pour retrouver l’image telle que réglée dans FlexColor. Le fichier n’est jamais modifié ; le X1 peut rester éteint.

## À l’ouverture {#ask}

- Fichier › [Ouvrir…](open.md) (⌘O) un 3F sans recette X1 Scan à côté de lui : X1 Scan demande « Reprendre les réglages FlexColor ? » et dit ce qui sera repris et ce qui ne le sera pas.
- Reprendre les réglages : les réglages repris remplissent la recette ; tout reste modifiable. Édition › Annuler (⌘Z) revient à l’image sans eux.
- Ne pas reprendre : l’image s’ouvre telle que numérisée, comme avant.
- Réglages › Développer › Fichiers FlexColor choisit une fois pour toutes : Toujours, Demander (par défaut) ou Jamais.
- Un 3F garde parfois plusieurs versions de ses réglages : X1 Scan reprend celle que le fichier marque comme en cours (en pratique, la dernière enregistrée).

## Ce qui est repris {#taken}

- Type de film : positif, négatif couleur, négatif noir et blanc ([Développer › Conversion](develop.md)).
- Rotation et cadrage du 3F ([Préparer › Cadrage](prepare.md#framing)).
- Niveaux : noir, blanc et gris de chaque canal, appliqués au plus près de FlexColor (voir [Niveaux FlexColor](#levels)).
- Gamma : la part qui dépasse 2 devient les Tons moyens ([Tons](tones.md#settings)) ; par exemple, un gamma de 2,27 donne Tons moyens +18.
- Saturation, telle quelle ([Couleur](color.md#saturation)).
- Signature, copyright et légende, écrits à l’export (Auteur, Copyright, Légende), par-dessus le modèle de métadonnées par défaut. Un fichier .xmp du même nom à côté du 3F passe en premier.

## Ce qui n’est pas repris {#not-taken}

Ces réglages n’ont pas d’équivalent dans X1 Scan. Ils sont listés sous les niveaux, dans Développer › Conversion (« Non repris : … »), et gardés dans la recette :

- correction CC, courbes, accentuation, FlexTouch, filtre de bruit couleur, détail ombre ;
- contraste, luminosité et Lightness : leur échelle chez FlexColor n’est pas encore mesurée ;
- Auto % et neutralisation : les niveaux repris en sont déjà le résultat ;
- courbe de film, IL, température et teinte, mode de sortie gris ou CMJN ;
- les niveaux quand l’histogramme de FlexColor était désactivé.

## Niveaux FlexColor {#levels}

- Dans Développer › Conversion : la ligne FlexColor, avec la case Niveaux, les points Noir/Blanc et Gris de chaque canal (rouge·vert·bleu, sur l’échelle de 0 à 255 de FlexColor).
- Activés, ils remplacent les points noir et blanc d’Auto et la [Dynamique en densité](density-range.md) : Tons › Dynamique indique « Niveaux FlexColor » et Densité et Auto sont inactifs. Les autres tons et la couleur s’appliquent par-dessus.
- Désactivés, Auto revient ; les valeurs restent dans la recette.
- Le bouton Réinitialiser de la ligne retire les niveaux (⌘Z les remet).
- Pour revenir à l’image sans aucun réglage : Réinitialiser dans Cadrage, Tons et Couleur, et dans la ligne FlexColor ; ou annuler la reprise juste après l’ouverture.
- On ne peut pas encore modifier les niveaux un par un : un éditeur viendra plus tard.

## Préréglages de films {#presets}

- Fichier › Importer des préréglages FlexColor… copie les préréglages de films de FlexColor (fichiers .xml, ou dossiers entiers) dans X1 Scan (dans votre Bibliothèque, Application Support › X1 Scan › Presets). Les fichiers choisis ne sont pas modifiés. Les préréglages d’un seul outil (netteté, courbes…) sont laissés de côté, ainsi que les préréglages FlexFrame de FlexColor (faits pour le dos FlexFrame) ; une copie FlexFrame laissée par un import précédent est retirée des préréglages de X1 Scan. Aucun préréglage n’est livré avec X1 Scan ; Aide › Vérifier l’installation… propose aussi cet import, en étape facultative (Importer depuis FlexColor quand son dossier est trouvé sur ce Mac, ou Choisir des préréglages…). Au tout premier lancement, tant qu’aucun préréglage n’est importé, cette fenêtre s’ouvre une fois d’elle-même, avec Plus tard.
- Chaque préréglage est classé selon le type de film qu’il règle : Positif, Négatif couleur, Négatif N&B. Deux sortes sont écartées et non copiées : la copie d’un préréglage déjà présent (même nom et même contenu, depuis un autre dossier), et la version CMJN d’un préréglage RVB aux mêmes tons (X1 Scan écrit du RVB). Le compte rendu donne les préréglages copiés par type de film, et ceux qui sont écartés, avec la raison.
- Les préréglages importés auparavant sont reclassés à chaque lancement ; leurs doublons et leurs versions CMJN n’apparaissent plus (leurs fichiers restent en place).
- Développer › Conversion › Préréglage propose les préréglages du type de film de l’image (Développer › Conversion › Film) : d’abord les réglages standard de FlexColor pour ce type (les préréglages d’un dossier « Standard… »), puis un menu par marque, puis par film. La marque vient du nom du film quand X1 Scan le connaît (Portra, Ektar, Gold, HP5, Delta, Tri-X… : une collection de préréglages Ektar va sous KODAK), sinon du dossier d’où viennent les préréglages. Afficher tous les types de film, en fin de menu, propose tous les types, chacun dans son sous-menu (Autre type : les préréglages dont le type est inconnu) ; l’option est mémorisée.
- Choisir un préréglage règle le type de film, les [niveaux FlexColor](#levels), les Tons moyens et la Saturation ; son cadrage et sa rotation sont ignorés. Édition › Annuler (⌘Z) le retire.
- Aucun rend les réglages d’avant le premier préréglage ; les changements faits depuis aux autres réglages restent.
- Un film qui a plusieurs préréglages ne différant que par leurs points noir et blanc (un nom terminé par « 06-231 », le point noir puis le point blanc) : la ligne Points (noir, puis blanc) propose les paires importées, et ‹ › les parcourent dans l’ordre.
- Le nom du film est écrit dans le XMP des fichiers exportés, dans un champ propre à X1 Scan (x1scan:FilmStock), en attendant des champs argentiques complets. Lightroom n’affiche pas ce champ ; ExifTool, si.
- Ce qu’un préréglage contient et que X1 Scan ne reproduit pas (une correction CC, une courbe) est listé sous les niveaux, comme pour un 3F.

## Exporter toute une archive {#batch}

- Fichier › Exporter des fichiers FlexColor… : choisissez des fichiers 3F, ou des dossiers (parcourus avec leurs sous-dossiers). Chaque fichier est lu, reçoit ses réglages FlexColor, et est exporté comme le dit [Sortie](output.md) (TIFF ou DNG, dossier), sans être affiché. L’image à l’écran ne change pas.
- Chaque export porte le nom de son 3F (« ancien 001.tif ») ; un nom déjà pris reçoit « -2 ».
- Un 3F avec une recette X1 Scan à côté de lui est exporté avec cette recette ; Réglages › Développer › Fichiers FlexColor ne s’applique pas ici : les réglages sont toujours repris.
- La barre d’état montre le fichier en cours et l’avancement (« 2/12 »). La même commande devient Arrêter l’export des fichiers FlexColor : le fichier en cours se termine, les autres sont laissés. Quitter X1 Scan attend aussi la fin du fichier en cours.
- Les réglages de Sortie sont ceux du départ : les changer pendant l’export vaut pour les exports suivants.
- À la fin, un compte rendu : combien de fichiers ont été exportés, ceux qui n’ont pas pu être lus ou écrits, et pour chaque fichier les réglages non repris. Un long export se termine aussi par une notification.

## Différences avec FlexColor {#differences}

- FlexColor appliquait aussi un profil d’entrée et, pour les négatifs couleur, une courbe de film. X1 Scan ne les reproduit pas : un négatif couleur peut différer davantage qu’un positif ou un noir et blanc.
- Voir le [Dépannage](troubleshooting.md#flexcolor).
