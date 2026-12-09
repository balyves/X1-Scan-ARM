# Métadonnées

Les modèles de métadonnées réunissent les champs IPTC d’un auteur ou d’un studio. On les règle dans Réglages › Métadonnées.

## Modèles {#templates}

- Le bouton + ajoute un modèle, le bouton − supprime celui qui est affiché.
- Champs : nom du modèle, auteur, copyright, contact (e-mail), mots-clés séparés par des virgules, légende, crédit, et les [champs argentiques](#film).
- Un champ vide n’est pas écrit.
- Les mots-clés sont séparés par des virgules ou des points-virgules. Ils sont enregistrés quand vous appuyez sur Retour ou quittez le champ.

## Modèle par défaut {#default}

- « Par défaut » choisit le modèle appliqué à chaque export, TIFF ou DNG.
- Le premier modèle créé devient le modèle par défaut. Si vous supprimez le modèle par défaut, le premier qui reste le remplace.
- Son auteur et son copyright sont aussi écrits dans chaque master, une seule fois, quand il est écrit. Les autres champs ne vont pas dans le master.
- « Aucun » : aucun champ de modèle n’est écrit.

## Champs argentiques {#film}

La section Argentique décrit la prise de vue : pellicule, appareil, rouleau. On la remplit dans l’outil [Métadonnées](tool-metadata.md) pour l’image affichée, dans un modèle (Réglages › Métadonnées, par exemple un appareil et un révélateur habituels) ou pour tout un rouleau (voir [Fichiers déjà numérisés](#files)).

- Pellicule : marque et nom du film. Quand aucune pellicule n’est donnée, celle du [préréglage FlexColor](flexcolor.md#presets) choisi la remplit (la marque vient du nom du film quand X1 Scan le connaît).
- ISO : sensibilité nominale, puis sensibilité d’exposition (le film poussé à 800, par exemple).
- Révélateur : la chimie (C-41, D-76…), puis le développement poussé (+) ou retenu (−), de −3 à +3 IL.
- Appareil (marque, modèle) et objectif de la prise de vue.
- Rouleau et vue : leurs numéros.
- Prise de vue : le jour où la photo a été prise (Ajouter la date, puis le modifier ; × le retire).
- Les champs argentiques de l’image affichée sont gardés dans sa recette et écrits dans ses exports, TIFF ou DNG. Ceux de l’image priment sur ceux du modèle par défaut.

### Dans Lightroom {#lightroom}

Chaque champ est écrit dans les champs XMP propres à X1 Scan (espace x1scan:). Quand un champ standard existe, il y est écrit aussi, pour que Lightroom l’affiche et le filtre :

- Appareil : marque et modèle du fichier (colonne Appareil), dans son XMP et dans l’en-tête du TIFF ou du DNG lui-même. Une marque seule ou un modèle seul suffit à remplacer le scanner (« X1 Scan », « Flextight X1 ») ; une marque seule est aussi écrite comme modèle. Le scanner reste écrit dans les champs de X1 Scan. Sans appareil, le scanner reste la marque et le modèle.
- Objectif : l’objectif du fichier (colonne Objectif). Renseigné, il remplace le porte-film, gardé lui aussi dans les champs de X1 Scan.
- ISO : la sensibilité d’exposition, ou la nominale si l’exposition n’est pas donnée (colonne ISO).
- Prise de vue : la date de capture, que Lightroom et Photoshop affichent à 00:00:00 de ce jour.
- Rouleau : l’identifiant de tâche IPTC (dans le panneau IPTC de Lightroom ; à vérifier).
- Pellicule : un mot-clé hiérarchique Pellicule › marque › film (Film › … quand X1 Scan est en anglais). Ses trois mots sont aussi écrits comme mots-clés, pour que Lightroom les range dans sa liste, l’un sous l’autre (à vérifier) ; l’outil Métadonnées ne les montre pas parmi les Mots-clés. Les autres mots-clés du fichier sont gardés ; seuls ceux que X1 Scan avait écrits pour l’ancienne pellicule sont remplacés.
- Révélateur, poussé / retenu, sensibilité nominale et numéro de vue n’ont pas de champ standard : Lightroom ne les affiche pas ; ExifTool, si.
- Les champs argentiques d’un 3F ou de tout fichier ouvert, gardés dans son fichier .xmp à côté, arrivent dans ses exports, même après avoir fermé et rouvert le fichier.
- Les champs argentiques sont visibles dans Lightroom sur les exports, pas sur les masters : un master n’est jamais réécrit, ses champs vont dans un fichier .xmp à côté, que Lightroom ne lit pas, semble-t-il, pour un DNG (à vérifier). Exportez l’image pour les retrouver dans Lightroom.
- Dans un export DNG, l’appareil est aussi écrit dans l’en-tête ; le nom de la matrice de couleur du DNG reste celui du scanner, pour qu’il se développe comme avant (à vérifier dans Lightroom).
- Un appareil sans objectif : l’objectif reste le porte-film.

## Fichiers déjà numérisés {#files}

- Fichier › Modifier les métadonnées de fichiers…, ou le bouton du même nom dans Réglages › Métadonnées.
- Choisissez des fichiers ou un dossier (TIFF, DNG, FFF ou 3F). Les sous-dossiers ne sont pas parcourus.
- Puis : un modèle (ou Aucun modèle), et les [champs argentiques](#film) du rouleau, qui s’ajoutent à ceux du modèle et les remplacent quand ils sont remplis.
- Numéroter les vues à partir de… donne à chaque fichier son numéro de vue, dans l’ordre de leurs noms (les fichiers de même nom, comme un master et son TIFF brut, sont une seule vue), à partir du numéro choisi (1 par défaut). Désactivé, les numéros de vue déjà écrits dans les fichiers ne changent pas.
- Les recettes des fichiers ne sont pas modifiées : seules les métadonnées sont écrites.
- Une fenêtre montre l’avancement ; « Annuler » s’arrête après le fichier en cours.
- Les champs remplis remplacent ceux des fichiers. Les autres métadonnées restent.
- Les pixels ne sont jamais réécrits.
- Fichiers TIFF et DNG qui ont déjà des métadonnées XMP (les exports de X1 Scan, mais aussi ceux d’autres applications) : les métadonnées sont modifiées dans le fichier.
- Masters, fichiers Hasselblad (.fff, .3f) et TIFF sans métadonnées XMP (par exemple un export d’une version plus ancienne) : un fichier .xmp du même nom est écrit à côté. Le master verrouillé n’est jamais modifié.
- Le TIFF brut écrit à côté d’un master reçoit un fichier .tif.xmp (par exemple X1-001.tif.xmp) : le fichier X1-001.xmp reste celui du master.
- Lightroom ne lit pas un fichier .xmp à côté d’un DNG ni d’un TIFF. Pour qu’un master porte un auteur, choisissez le modèle par défaut avant de numériser.
