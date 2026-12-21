# STACK IT HOME! – so geht es weiter

Staple Beute auf deinen Kopf und bring den wackelnden Turm nach Hause, bevor er umfällt.

## In 5 Schritten online
1. `build/StackItHome.rbxl` herunterladen und doppelklicken. Roblox Studio öffnet das komplette Spiel (Code, Map, alles).
2. **F5** drücken und 5 Minuten spielen. Fehler stehen im Fenster *Output* (rot).
3. *File → Publish to Roblox As… → Create new experience*.
4. In den Spieleinstellungen:
   - **Server Size: 8** (es gibt 8 Grundstücke)
   - *Security → Enable Studio Access to API Services* an, sonst speichert das Spiel in Studio nicht
5. Icon `art/icon.png` und Thumbnails `art/thumb1.png`, `art/thumb2.png` hochladen, dann auf *Public* stellen.

## Geld verdienen (kann später kommen)
Die Pässe und das Produkt auf der Roblox-Seite anlegen und die Nummern in `ReplicatedStorage.Stack.Config`
bei `Config.Passes` und `Config.Products` eintragen. Solange dort `Id = 0` steht, bleibt der Shop unsichtbar.

## In Studio unbedingt ansehen
- Klingen die Sounds und die Musik gut?
- Fühlt sich das Balancieren am Handy gut an? Stellschrauben: `Config.Balance` (`Gain` = wie stark Kurven wackeln).
- Läuft es auf einem schwachen Handy flüssig?
- Zu zweit testen (*Test → Clients and Servers → 2 Players*): Aufsteigen, Bonk, Umfallen.

## Für Entwickler
`tools/build.sh` baut die Datei neu (braucht `rojo` und `lune`). Tests: `lune run tests/smoke.luau` (ganzer
Durchlauf mit simulierten Spielern) sowie `balance`, `pacing`, `items`, `client_logic`, `world`.
