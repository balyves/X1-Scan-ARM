# Journal des numérisations

X1 Scan note chaque numérisation et chaque export dans un fichier lisible.

## Le fichier X1Scan-journal.csv {#journal}

- Chaque dossier où X1 Scan écrit contient un fichier X1Scan-journal.csv. Il s’ouvre dans Numbers ou Excel.
- Une ligne par numérisation ou par export : date, fichiers, porte-film, résolution, durée et résultat.
- Le résultat est « réussi », « arrêté » ou « erreur ». La colonne Message donne alors l’identifiant du message, par exemple disk-full ou stopped-by-user (voir [Dépannage](troubleshooting.md)).
- « erreur » avec un master : le master est écrit, mais pas le TIFF brut demandé.
- Si Excel met tout dans une colonne : Données › Convertir, séparateur point-virgule.
- Une numérisation arrêtée ou en échec a aussi sa ligne.
- Le journal n’est jamais réécrit : les lignes s’ajoutent à la fin.
- S’il n’a pas pu être écrit, la barre d’état affiche « Journal non écrit ». Son infobulle donne la raison. L’avertissement reste jusqu’à la prochaine ligne écrite ou la prochaine numérisation.
