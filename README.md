# ClonkPlanet

Das Godot-Projekt heißt im Editor **ClonkWorld**. Es verwendet Godot 4.8
mit dem Renderer GL Compatibility.

## Projekt starten

1. Im Godot-Projektmanager [project.godot](project.godot) importieren.
2. Das Projekt öffnen und den ersten Import abwarten.
3. Mit **F5** die Hauptszene [world.tscn](world.tscn) starten.

## Orientierung im Projekt

| Bereich | Einstieg |
| --- | --- |
| Spielwelt und Szenen | [world.gd](world.gd) |
| Spieler und Anzeige | [player.gd](player.gd), [hud.gd](hud.gd) |
| Gelände und Wasser | [terrain.gd](terrain.gd), [terrain_builder.gd](terrain_builder.gd), [water.gd](water.gd), [water_generator.gd](water_generator.gd) |
| Baumodus, Gebäudeauswahl und Kosten | [build_manager.gd](build_manager.gd) |
| Gebäudestabilität und Reparaturen | [building_manager.gd](building_manager.gd) |
| Stromnetz und Kabel | [power_manager.gd](power_manager.gd), [cable_manager.gd](cable_manager.gd) |
| Spielstände unter `user://saves/` | [save_manager.gd](save_manager.gd) (Autoload) |

## Dateien und Git

In VS Code kannst du [ClonkPlanet.code-workspace](ClonkPlanet.code-workspace)
öffnen. Der Explorer gruppiert gleichnamige Skripte und UID-Dateien unter
ihrer Szene. Die Dateien bleiben im Projektstamm, weil [world.gd](world.gd)
Szenen über feste `res://`-Pfade lädt.

- Beim Hinzufügen oder Umbenennen von Skripten die zugehörigen `.gd.uid`-Dateien mit einchecken.
- Import-Einstellungen wie `icon.svg.import` gehören ins Repository. Den Cache unter `.godot/` erzeugt Godot lokal.
- Für lokale Builds und Exporte sind `build/` und `exports/` im Projektstamm von Git ausgeschlossen.
