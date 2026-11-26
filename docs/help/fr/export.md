# Export

Fichier › Exporter… (⇧⌘E) écrit une version de l’image affichée. Le type (TIFF ou DNG) se choisit dans l’onglet [Sortie](output.md#type).

## Exporter une version {#export}

- Fichier › Exporter… (⇧⌘E) écrit l’image affichée, tournée, redressée et recadrée.
- Le fichier a des pixels carrés.
- Les pixels de l’aperçu sont plus hauts que larges : ils sont rééchantillonnés.
- Le cadre garde ses proportions : un cadre 6×6 donne un fichier carré.
- Sur un scan, le cadre n’est pas appliqué pour l’instant : Exporter tourne et redresse le scan entier. Voir [Cadrage](prepare.md#framing).
- Exporter est grisé après un aperçu arrêté ou en échec, même si toutes ses lignes étaient arrivées. Refaites un aperçu.
- Une recette (`.x1recipe.json`) est écrite à côté.
- Une numérisation enregistrée n’est jamais remplacée : ses versions s’appellent _v1, _v2…, en TIFF ou en DNG, sans jamais partager un numéro.
- Réglages › Exporter › « Ouvrir avec » : Aucune, Photoshop, Lightroom ou Autre application… (puis « Choisir l’application… »). Le choix est mémorisé.
- Réglages › Exporter › « Exporter aussi après chaque numérisation » : après le master, écrit l’export comme le ferait Fichier › Exporter… Désactivé par défaut.
- Un fichier existant n’est jamais écrasé.
