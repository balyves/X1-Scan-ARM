# {icon:base-pipette} Pipette de base

La pipette de base mesure la base vierge d’un négatif, la partie du film qui n’a reçu aucune lumière. La conversion la retire ([Développer](develop.md#conversion)).

- Touche : I. Dans la colonne d’outils, la pipette de base et la [pipette de gris](tool-grey-pipette.md) partagent un bouton, marqué d’un petit triangle : un clic prend la pipette affichée ; maintenir le bouton ou un clic droit propose l’autre. Le pointeur prend la forme d’une pipette vide. L’outil est disponible sur une image complète dont le film est un négatif (Préparer › Original ou Développer › Conversion).
- Un bandeau en haut de l’image, avec l’icône de la pipette, indique quoi faire : « Pipette de base : cliquez sur le bord vierge du film · Retour termine · Échap annule ».
- À côté du pointeur, une loupe montre les pixels agrandis, la zone mesurée encadrée (5 × 5 pixels) et ses densités R, V, B.
- « Zone non uniforme » : la zone varie trop (poussière, grain, bord de l’image, lumière à côté du film). Le clic la mesure quand même ; déplacez-vous un peu sur une partie régulière du bord vierge pour une mesure plus sûre.
- Clic : la moyenne de la zone devient la base de l’image, dans sa recette ; Développer › Conversion › Base affiche alors « Mesurée », et la conversion est appliquée. La pipette reste active : chaque clic remplace la mesure.
- Retour : garde la dernière mesure ; l’outil choisi avant la pipette revient. Retour et Échap agissent où que soit le clavier dans la fenêtre (sauf pendant une saisie).
- Échap : annule les mesures faites depuis la prise de la pipette : la base, et l’application ou non de la conversion, reviennent comme avant. Afficher une autre image quitte la pipette.
- Mesurez sur le bord vierge, entre les vues ou le long des perforations, jamais sur la lumière qui passe à côté du film ni par les fentes du porte-film.
- La pipette lit les pixels tels que numérisés, avant la conversion. Rien n’est envoyé au scanner.
- La base mesurée ne change pas le positif : les points noir et blanc de l’Auto étirent chaque canal séparément ([Développer](develop.md#levels)). Elle est gardée dans la recette.
