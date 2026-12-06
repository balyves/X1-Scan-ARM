# Développer

L’onglet Développer (⌥⌘2) transforme l’image affichée en positif, puis en règle les [tons](tones.md). Rien n’est envoyé au scanner, et le master n’est jamais modifié : les réglages vont dans la recette, puis dans un export.

## Conversion {#conversion}

- Film : Positif, Négatif couleur ou Négatif N&B. C’est le film de l’image affichée, la même valeur que Préparer › Original › Film. Choisir un film, à l’un ou l’autre endroit, applique la conversion à l’image affichée ; avant tout choix, l’image s’affiche telle que numérisée. Chaque nouvel aperçu reprend le film de Préparer › Original ; un fichier ouvert garde le film de sa recette. Sans film dans sa recette (un 3F, un fichier sans recette), le menu montre celui de Préparer et l’image reste telle que numérisée jusqu’à un choix.
- Un DNG positif exporté par X1 Scan s’ouvre en positif : sa recette indique que la conversion est déjà faite.
- Un aperçu est converti une fois complet ; pendant qu’il se fait, ou s’il a été arrêté, il reste tel que numérisé.
- Un négatif est converti en densités : la densité de chaque canal, moins celle de la base du film, puis inversée. Un négatif N&B utilise la moyenne de ses trois canaux.
- Base : la base vierge du film, retirée. Mesurée à la [pipette de base](tool-base-pipette.md) (I) sur le bord vierge : la ligne affiche « Mesurée ». En attendant, elle est estimée sur la partie la plus claire du film, le bord vierge quand il est dans l’image ; la lumière qui passe à côté du film, les perforations et les fentes du porte-film sont écartées quand elles approchent la saturation : la ligne affiche « Estimée ». Suivent les densités R, V, B de la base.
- Profil : « Neutre (sans profil) ». Pas encore de profil du scanner ni d’interprétation de film : les valeurs du scanner sont converties telles quelles. Le profil du scanner viendra dans une version ultérieure.
- FlexColor : présente quand des réglages FlexColor ont été repris d’un 3F. La case Niveaux, les points Noir/Blanc et Gris de chaque canal, et la liste des réglages non repris. Voir [Reprendre une archive FlexColor](flexcolor.md#levels).
- Préréglage : un préréglage de film FlexColor importé (Fichier › Importer des préréglages FlexColor…), par marque puis par film ; Aucun rend les réglages d’avant. Points : les points noir et blanc d’un film qui a plusieurs préréglages, avec ‹ ›. Voir [Préréglages de films](flexcolor.md#presets).
- Annuler la conversion réaffiche l’image telle que numérisée, un négatif en négatif. Le film et la base restent dans la recette : Appliquer la conversion ramène le positif.

## Points noir et blanc (Auto) {#levels}

- Chaque canal est étiré entre ses points noir et blanc, mesurés par l’Auto : 0,1 % des pixels sous le noir, 0,1 % au-dessus du blanc, par défaut (Réglages › Développer). La section [Tons](tones.md) règle ensuite la lumière et le contraste.
- Avec des niveaux FlexColor actifs, ce sont eux qui fixent le noir et le blanc, à la place de l’Auto ([Niveaux FlexColor](flexcolor.md#levels)).
- Ces points sont mesurés à l’intérieur du cadre (toute l’image sur un scan, ou sans cadre), moins les bandes hors film et la marge d’analyse de chaque côté ([Marge](#margin)), pour que le bord du film ne compte pas.
- Une diapositive est étirée de la même façon, sur ses propres valeurs.
- Comme chaque canal est étiré séparément, la base ne change pas le positif : ses densités sont une constante par canal, que l’étirement retire. Caler le noir sur la base a été essayé puis écarté : sur de vrais négatifs, les ombres devenaient moins neutres.

## Marge {#margin}

- Marge (Développer › Conversion) : la part du cadre écartée de chaque côté par les mesures automatiques, de 0 à 10 %, 3 % par défaut. Elle est enregistrée dans la recette.
- Avant la marge, X1 Scan écarte de lui-même les bandes hors film le long des bords (le masque du porte-film, la lumière qui passe à côté du film) : une bande uniforme depuis le bord, puis un saut net. Sur un négatif, les pixels proches de la saturation et les pixels opaques sont aussi écartés. Une petite marge suffit alors. La recherche se fait aussi dans un cadre que vous tracez : un ciel sombre uniforme au-dessus d’un horizon clair peut être écarté des niveaux.
- Le bord vierge sert à la base, jamais aux niveaux : si un bord du film reste dans la zone mesurée, augmentez la marge jusqu’à ce qu’il en sorte.

## Pellicule {#roll}

- « Appliquer à la pellicule » garde la base de l’image affichée pour la pellicule nommée dans Réglages › Exporter › Pellicule. Les aperçus et numérisations suivants de cette pellicule sans base propre la reprennent : la ligne Base affiche alors « De la pellicule ». Un fichier ouvert ne la reprend jamais.
- Un nouvel aperçu oublie la base mesurée sur la vue précédente, et reprend celle de sa pellicule si elle a été appliquée. Une numérisation garde la base mesurée ou appliquée de son aperçu.
- Le bouton est grisé sans nom de pellicule, ou tant que la conversion n’est pas appliquée. Une base reste liée au nom de la pellicule, même un autre jour : changez de nom pour un autre film. La gestion fine de la pellicule viendra dans une version ultérieure.

## À l’écran et dans le fichier {#export}

- L’image est convertie par le processeur graphique, en virgule flottante 32 bits, à partir des pixels 16 bits. À l’écran, une copie réduite adaptée au zoom est convertie, pour qu’un réglage reste fluide sur un grand scan.
- L’export en TIFF écrit le positif, d’abord tourné, redressé et recadré, puis converti avec les mêmes valeurs qu’à l’écran.
- L’export en DNG contient le positif (les pixels convertis, linéaires), ou les pixels tels que numérisés si Sortie › Contenu le demande ; la géométrie reste une instruction pour Lightroom et Camera Raw. Le positif porte une courbe de tons linéaire, pour que Lightroom n’ajoute pas sa propre courbe ; un DNG « Tel que numérisé » est un négatif à développer, sans elle.
- Le TIFF et le DNG positif contiennent les mêmes pixels. Le TIFF porte un profil sRVB linéaire : un logiciel d’image l’affiche comme l’écran.
