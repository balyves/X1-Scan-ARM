# {icon:metadata} Métadonnées

Le bouton Métadonnées, en bas de la colonne d’outils, affiche les métadonnées IPTC de l’image affichée, pour les voir et les modifier.

- Disponible pour une numérisation enregistrée (son master) et un fichier ouvert par Fichier › Ouvrir…. Un aperçu n’a pas encore de fichier, ni une numérisation dont le master n’est pas enregistré : le bouton est grisé.
- Champs : Auteur, Copyright, Contact, Mots-clés (séparés par des virgules), Légende, Crédit, les mêmes que les modèles de [Réglages › Métadonnées](metadata.md).
- Argentique : pellicule, ISO, révélateur, appareil, objectif, rouleau et vue, jour de la prise de vue (voir [Champs argentiques](metadata.md#film)). La pellicule du préréglage FlexColor choisi y est déjà remplie quand aucune n’est donnée. Enregistrer garde aussi ces champs dans la recette de l’image, pour ses exports. Dans Lightroom, ils se voient sur les exports, pas sur le master ([Dans Lightroom](metadata.md#lightroom)). La section se replie ; son état est mémorisé. Un champ argentique vidé reste vide, même quand le fichier lui-même le garde (un master) : le fichier .xmp à côté le marque comme effacé.
- Remplir avec un modèle : les champs remplis du modèle remplacent ceux affichés ; rien n’est écrit avant Enregistrer.
- Enregistrer écrit les champs modifiés, comme Fichier › Modifier les métadonnées de fichiers… : dans un export qui a déjà des métadonnées XMP ; sinon dans un fichier .xmp à côté du fichier (un master, un 3F, un fichier verrouillé). Un master n’est jamais réécrit, ni les pixels d’aucun fichier.
- Un champ vidé est retiré de ce qui est écrit. Un champ écrit dans un master (les champs du modèle par défaut, écrits une fois à la numérisation) y reste ; la valeur du fichier .xmp le remplace dans les logiciels qui le lisent. Vidé ici, il réapparaît : une note le signale.
