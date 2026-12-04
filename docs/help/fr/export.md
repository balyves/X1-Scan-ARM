# Export

Fichier › Exporter… (⇧⌘E) écrit une version de l’image affichée. Le type (TIFF ou DNG) se choisit dans l’onglet [Sortie](output.md#type).

## Exporter une version {#export}

- Cliquez sur « Exporter » en bas du panneau, à côté de « Numériser », ou choisissez Fichier › Exporter… (⇧⌘E) : l’image affichée est écrite, tournée, redressée et recadrée, puis convertie si Développer › Conversion s’applique ([Développer](develop.md#export)).
- Pendant l’écriture du fichier, la barre d’état affiche son nom et une barre de progression ; puis « Export terminé » quelques secondes, avec « Afficher dans le Finder », qui sélectionne le fichier dans une fenêtre du Finder.
- Un export qui a duré plus de 5 secondes se termine aussi par une notification de macOS (« Export terminé » et le nom du fichier) ; un clic dessus montre le fichier dans le Finder. macOS demande l’autorisation la première fois (Réglages Système › Notifications).
- « Exporter » est grisé tant qu’il n’y a rien à exporter : pas d’image, un aperçu incomplet, pas de dossier d’export, ou DNG choisi sur un aperçu.
- Le fichier a des pixels carrés.
- Les pixels de l’aperçu sont plus hauts que larges : ils sont rééchantillonnés.
- Le cadre garde ses proportions : un cadre 6×6 donne un fichier carré.
- Sur un scan, le cadre n’est pas appliqué pour l’instant : Exporter tourne et redresse le scan entier. Voir [Cadrage](prepare.md#framing).
- Exporter est grisé après un aperçu arrêté ou en échec, même si toutes ses lignes étaient arrivées. Refaites un aperçu.
- Une recette (`.x1recipe.json`) est écrite à côté.
- Chaque export, TIFF ou DNG, porte les informations de la numérisation : marque « X1 Scan », modèle « Flextight X1 », le porte-film comme objectif et, s’il est renseigné (Réglages › Exporter), le propriétaire du scanner. S’y ajoutent les champs du [modèle de métadonnées](metadata.md#default) par défaut. Pour un aperçu, le porte-film et le propriétaire sont ceux réglés à la fin de l’aperçu.
- Une numérisation enregistrée n’est jamais remplacée : ses versions s’appellent _v1, _v2…, en TIFF ou en DNG, sans jamais partager un numéro.
- Réglages › Exporter › « Ouvrir avec » : Aucune, Photoshop, Lightroom ou Autre application… (puis « Choisir l’application… »). Le choix est mémorisé.
- Réglages › Exporter › « Exporter aussi après chaque numérisation » : après le master, écrit l’export comme le ferait Fichier › Exporter… Désactivé par défaut.
- Un fichier existant n’est jamais écrasé.
