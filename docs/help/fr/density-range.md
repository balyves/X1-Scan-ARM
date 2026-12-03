# Développer : Dynamique en densité

Au pied de la section [Tons](tones.md) de l’onglet Développer (⌥⌘2) : la plage de densités imprimée, ce qu’elle écrête, et l’adoucissement de ses bouts. Rien n’est envoyé au scanner et le master n’est jamais modifié : les réglages vont dans la recette, puis dans un export.

## Dynamique {#range}

- Dynamique : la plage de densités imprimée, du noir au blanc, en D au-dessus de la base (un positif : densités du film). Le nombre à droite est sa largeur, par exemple « 1,80 D ».
- Faites glisser l’une ou l’autre poignée. Par défaut, c’est la dynamique mesurée par l’[Auto](tones.md#auto) ; les écarts entre les canaux R, V, B sont gardés, pour la neutralité. Densité déplace les deux poignées ; Blancs et Noirs agissent après, sur le rendu.
- Le curseur couvre la dynamique de l’Auto, élargie de sa largeur de chaque côté (au moins 0,5 D). Une poignée sélectionnée se règle aussi avec ← → ; l’infobulle donne les deux bouts.
- Un double-clic sur « Dynamique » revient à celle de l’Auto ; Auto et Réinitialiser aussi.
- Écrêtés : la part des pixels de la zone d’analyse que la dynamique rend noirs et blancs, dans le canal le plus touché. Elle suit les poignées.
- Adoucir › Ombres (pied) et Lumières (épaule) : au lieu d’être écrêtés net, les tons juste au-delà de la dynamique (jusqu’à 15 % de sa largeur) se fondent dans le noir ou le blanc ; seuls ceux au-delà comptent alors comme écrêtés.
