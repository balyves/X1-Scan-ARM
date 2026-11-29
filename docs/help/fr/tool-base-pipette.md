# {icon:base-pipette} Pipette de base

La pipette de base mesure la base vierge d’un négatif, la partie du film qui n’a reçu aucune lumière. La conversion la retire ([Développer](develop.md#conversion)).

- Touche : I. Le pointeur prend la forme d’une pipette. L’outil est disponible sur une image complète dont le film est un négatif (Préparer › Original ou Développer › Conversion).
- Un bandeau en haut de l’image indique quoi faire : « Cliquez sur le bord vierge du film · Retour termine · Échap annule ».
- À côté du pointeur, une loupe montre les pixels agrandis, la zone mesurée encadrée (5 × 5 pixels) et ses densités R, V, B.
- « Zone non uniforme » : la zone varie trop (poussière, grain, bord de l’image, lumière à côté du film). Déplacez-vous un peu sur une partie régulière du bord vierge.
- Clic : la moyenne de la zone devient la base de l’image, dans sa recette ; Développer › Conversion › Base affiche alors « Mesurée », et la conversion est appliquée. La pipette reste active : chaque clic remplace la mesure.
- Retour : garde la dernière mesure ; l’outil choisi avant la pipette revient.
- Échap : annule les mesures faites depuis la prise de la pipette : la base, et l’application ou non de la conversion, reviennent comme avant. Afficher une autre image quitte la pipette.
- Mesurez sur le bord vierge, entre les vues ou le long des perforations, jamais sur la lumière qui passe à côté du film ni par les fentes du porte-film.
- La pipette lit les pixels tels que numérisés, avant la conversion. Rien n’est envoyé au scanner.
- Pour l’instant la base mesurée ne change pas le positif : les niveaux de départ étirent chaque canal séparément ([Développer](develop.md#levels)). Elle est gardée dans la recette pour les tons et la couleur d’une version ultérieure.
