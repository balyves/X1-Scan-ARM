# Sortie

L’onglet Sortie (⌥⌘4) règle le fichier exporté.

## Type {#type}

- TIFF : l’image affichée, tournée, redressée, recadrée et convertie.
- DNG : les pixels, non tournés, avec les métadonnées. L’orientation, l’angle et le recadrage sont écrits comme instructions pour Lightroom et Camera Raw, qui les gardent modifiables.
- Contenu (DNG) : avec la conversion active ([Développer](develop.md)), « Positif (converti) », par défaut, ou « Tel que numérisé », un négatif restant un négatif. Sans la conversion, les pixels tels que numérisés.
- Le DNG s’exporte depuis une numérisation enregistrée (une version à côté de son master) ou depuis un fichier ouvert (dans le dossier d’export). Sur un aperçu, Exporter est grisé.
- Format et Compression ne concernent que le TIFF : avec DNG, ces lignes disparaissent.

## Format {#format}

- RVB 16 bits linéaire, RVB 8 bits sRVB, Gris 16 bits linéaire ou Gris 8 bits sRVB.
- Le 8 bits utilise une courbe et un profil sRVB provisoires. Il a moins de niveaux que le 16 bits linéaire.
- 16 bits linéaire : une image convertie ([Développer](develop.md)) porte un profil sRVB linéaire (ou gris linéaire), pour que Photoshop l’affiche comme X1 Scan ; les valeurs brutes du scanner, non converties, ne portent pas de profil.

## Compression {#compression}

- Aucune, LZW ou ZIP. Toutes sont sans perte.

## Nom de fichier {#name}

- Un modèle de nom, avec des éléments comme {roll} (pellicule), {frame} (vue), la date ou un numéro.
- Autres éléments : {holder} (format du porte-film), {ppi} (résolution d’une numérisation) et {batch} (nom du sous-dossier du lot).
- Un élément vide disparaît avec son séparateur.
- Le numéro {n} n’est jamais réutilisé dans un dossier, même après l’effacement de son fichier. Il est commun à tous les modèles de ce dossier.
- Départ ne fait pas redescendre le numéro sous le dernier utilisé dans ce dossier.
- Le nom du prochain fichier s’affiche dessous. Réglages › Exporter montre aussi celui de la prochaine numérisation.
- Le bouton {icon:more} à droite ouvre Réglages › Exporter pour modifier les modèles.

## Dossier {#folder}

- « Choisir… » choisit le dossier où l’export et la numérisation enregistrent les fichiers.
- Aussi dans Fichier › Choisir le dossier d’export…
- « Afficher dans le Finder » montre le dernier fichier exporté.

## Sous-dossier par lot {#batch}

- Réglages › Exporter › « Un sous-dossier par lot » range les fichiers dans un sous-dossier du dossier d’export.
- Son nom est un nom libre, ou la date du jour. Un nom libre vide prend la date.
- Il est créé avec le premier fichier. Le dossier d’export lui-même n’est jamais recréé.

## Voir aussi {#see-also}

- [Export](export.md)
- [Master DNG](master.md)
- [Journal des numérisations](journal.md)
- [Métadonnées](metadata.md)
