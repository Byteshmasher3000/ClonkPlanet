# ClonkPlanet

Das Godot-Projekt heißt im Editor **ClonkWorld**. Es verwendet Godot 4.8
mit dem Renderer GL Compatibility.

## Projekt starten

1. Im Godot-Projektmanager [project.godot](project.godot) importieren.
2. Das Projekt öffnen und den ersten Import abwarten.
3. Mit **F5** die Hauptszene [world.tscn](world.tscn) starten.

## Gelände und Wasser speichern

**F1** pausiert das Spiel und öffnet das Speichermenü. **Esc** schließt
den aktuellen Dialog oder setzt das Spiel fort. Das Menü nutzt denselben
Speicherplatz wie Strg+F11 und Strg+F12 (`user://saves/world_test.save`).
Beim Laden werden nur Gelände und Wasser wiederhergestellt. Spieler,
Gebäude und Gegenstände behalten ihren aktuellen Zustand.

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
