# Métadonnées

Les modèles de métadonnées réunissent les champs IPTC d’un auteur ou d’un studio. On les règle dans Réglages › Métadonnées.

## Modèles {#templates}

- Le bouton + ajoute un modèle, le bouton − supprime celui qui est affiché.
- Champs : nom du modèle, auteur, copyright, contact (e-mail), mots-clés séparés par des virgules, légende, crédit.
- Un champ vide n’est pas écrit.
- Les mots-clés sont séparés par des virgules ou des points-virgules. Ils sont enregistrés quand vous appuyez sur Retour ou quittez le champ.

## Modèle par défaut {#default}

- « Par défaut » choisit le modèle appliqué à chaque export, TIFF ou DNG.
- Le premier modèle créé devient le modèle par défaut. Si vous supprimez le modèle par défaut, le premier qui reste le remplace.
- Son auteur et son copyright sont aussi écrits dans chaque master, une seule fois, quand il est écrit. Les autres champs ne vont pas dans le master.
- « Aucun » : aucun champ de modèle n’est écrit.

## Fichiers déjà numérisés {#files}

- Fichier › Modifier les métadonnées de fichiers…, ou le bouton du même nom dans Réglages › Métadonnées.
- Choisissez des fichiers ou un dossier (TIFF, DNG, FFF ou 3F), puis le modèle à appliquer. Les sous-dossiers ne sont pas parcourus.
- Une fenêtre montre l’avancement ; « Annuler » s’arrête après le fichier en cours.
- Les champs remplis du modèle remplacent ceux des fichiers. Les autres métadonnées restent.
- Les pixels ne sont jamais réécrits.
- Fichiers TIFF et DNG qui ont déjà des métadonnées XMP (les exports de X1 Scan, mais aussi ceux d’autres applications) : les métadonnées sont modifiées dans le fichier.
- Masters, fichiers Hasselblad (.fff, .3f) et TIFF sans métadonnées XMP (par exemple un export d’une version plus ancienne) : un fichier .xmp du même nom est écrit à côté. Le master verrouillé n’est jamais modifié.
- Le TIFF brut écrit à côté d’un master reçoit un fichier .tif.xmp (par exemple X1-001.tif.xmp) : le fichier X1-001.xmp reste celui du master.
- Lightroom ne lit pas un fichier .xmp à côté d’un DNG ni d’un TIFF. Pour qu’un master porte un auteur, choisissez le modèle par défaut avant de numériser.
