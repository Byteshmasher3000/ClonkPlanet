# ClonkPlanet

Das Godot-Projekt heißt im Editor **ClonkWorld**. Es verwendet Godot 4.8
mit dem Renderer GL Compatibility.

## Projekt starten

1. Im Godot-Projektmanager [project.godot](project.godot) importieren.
2. Das Projekt öffnen und den ersten Import abwarten.
3. Mit **F5** die Hauptszene [world.tscn](world.tscn) starten.

## Gebäude und Inventar

- Vor einem Gebäude **W** drücken oder auf den Hinweis tippen. Das Menü zeigt
  die verfügbaren Aktionen und Tasten. **Esc** verlässt das Gebäude.
  Die Welt und die Produktion laufen währenddessen weiter.
- **7**, **8**, **9** oder ein Klick auf einen Platz unten rechts wechseln
  die aktive Hand. **E** nimmt einen Gegenstand auf und wechselt bei Bedarf
  auf einen freien Platz. Ist kein Platz oder kein Gegenstand in Reichweite,
  legt E den aktiven Gegenstand ab. **Q** wirft ihn.
- In der Pumpe **F2** für den Einlass oder **F3** für den Auslass wählen.
  Grün zeigt ein gültiges Leitungsziel. Klicken oder tippen setzt den Punkt.
  **Esc** oder Rechtsklick bricht ab. **F10** schaltet die Pumpe um.

## Spielstände

**F1** pausiert das Spiel und öffnet das Menü. Wähle einen von fünf
Spielständen zum Speichern oder Laden. **Esc** schließt den Dialog oder
setzt das Spiel fort. **Strg+F11** und **Strg+F12** öffnen die Speicher-
und Ladefunktion für den zuletzt ausgewählten Platz.

Alle fünf Minuten laufender Spielzeit aktualisiert das Spiel einen
separaten automatischen Speicherstand. Du kannst ihn im Menü laden.
Beim Laden gehen ungesicherte Änderungen verloren.

Unter `user://saves/` liegen `slot_1.save` bis `slot_5.save` und `auto.save`.
Sie enthalten Gelände, Wasser, Spieler, Rohstoffe, Gegenstände, Bäume,
Loren, Gebäude, Produktion, Pumpenleitungen und Stromnetz. Die alten
Testdateien für einzelne Teile der Welt bleiben separat und können
im neuen Menü nicht geladen werden.

## Speichern und Laden testen

Öffne [save_roundtrip.tscn](tests/save_roundtrip.tscn) und starte die
Testszene mit **F6**. Alternativ nach dem Projektimport im Projektordner
`godot --headless res://tests/save_roundtrip.tscn --quit-after 30` ausführen.
Der Test schreibt ausschließlich in `user://save_tests/`. Bei Erfolg
erscheint `PASS save_roundtrip` ohne Skriptfehler in der Ausgabe.

## Orientierung im Projekt

[world.tscn](world.tscn) und [world.gd](world.gd) bilden den Einstieg im
Projektstamm. Szenen, Skripte und UID-Dateien liegen je Spielbereich zusammen.

- `environment/` – Gelände, Wasser und Bäume
- `gameplay/` – Spieler, Gegenstände und Wagen
- `buildings/` – Baumodus, Gebäudeverwaltung, Lager, Werkstatt und Wasserpumpe
- `power/` – Stromnetz, Kabel, Erzeuger und Batterie
- `ui/` – Spielanzeige
- `persistence/` – Speichern und Laden

| Bereich | Einstieg |
| --- | --- |
| Spielwelt und Szenen | [world.gd](world.gd) |
| Spieler und Anzeige | [player.gd](gameplay/player.gd), [hud.gd](ui/hud.gd) |
| Gelände und Wasser | [terrain.gd](environment/terrain.gd), [terrain_builder.gd](environment/terrain_builder.gd), [water.gd](environment/water.gd), [water_generator.gd](environment/water_generator.gd) |
| Baumodus, Gebäudeauswahl und Kosten | [build_manager.gd](buildings/build_manager.gd) |
| Gebäudestabilität und Reparaturen | [building_manager.gd](buildings/building_manager.gd) |
| Stromnetz und Kabel | [power_manager.gd](power/power_manager.gd), [cable_manager.gd](power/cable_manager.gd) |
| Spielstände unter `user://saves/` | [save_manager.gd](persistence/save_manager.gd) (Autoload) |

## Dateien und Git

In VS Code kannst du [ClonkPlanet.code-workspace](ClonkPlanet.code-workspace)
öffnen. Der Explorer gruppiert gleichnamige Skripte und UID-Dateien unter
ihrer Szene. Beim Verschieben von Szenen auch die `preload`-Pfade in
[world.gd](world.gd) prüfen.

- Beim Hinzufügen oder Umbenennen von Skripten die zugehörigen `.gd.uid`-Dateien mit einchecken.
- Import-Einstellungen wie `icon.svg.import` gehören ins Repository. Den Cache unter `.godot/` erzeugt Godot lokal.
- Für lokale Builds und Exporte sind `build/` und `exports/` im Projektstamm von Git ausgeschlossen.
