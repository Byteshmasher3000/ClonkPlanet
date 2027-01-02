# ClonkPlanet

Das Godot-Projekt heißt im Editor **ClonkWorld**. Es verwendet Godot 4.8
mit dem Renderer GL Compatibility.

## Forschung und Warensuche

- **Ende → Baum** öffnet die zehn Forschungsstufen mit ihren Zweigen.
  Folgeprojekte stehen rechts neben ihrem Vorgänger. Die Karte nennt auch
  die erforderliche Stufe. Der Mauszeiger zeigt Kosten und Wirkung.
  Ein Klick auf eine aktive Karte bezahlt die Stufe oder reiht das Projekt
  ein. Laboraufträge laufen nach dem Schließen des Menüs weiter.
- **Tab** öffnet das Inventar. Die Suche nach Waren und Gruppen wie
  „Metalle“ blendet unpassende Stapel ab und lässt die Plätze unverändert.
  **Rechtsklick** wirft ein Stück in Blickrichtung aus dem Inventar.
  **Umschalt + Rechtsklick** wirft den ganzen Stapel.
- Im Lager filtert die Suche beide Spalten. Fabriken finden zusätzlich
  Zutaten, etwa „Kohle“ für passende Schmelzrezepte. **Enter** oder **Esc**
  gibt die Tastatur wieder für die Spielsteuerung frei.

### Daten und Tests für Phase 4.5

Waren mit stabilen IDs, Handelswerten und Frachtgewichten stehen in
`data/goods.gd`. Baukosten und Stufen stehen in `data/blueprints.gd`,
die Zuordnung von Fabriken und Rezepten in `data/production.gd`.
Neue IDs am Ende ergänzen. Die Reihenfolge der Frachtplätze und der
Rezepte bestimmt die Zuordnung gespeicherter Bestände.

`environment/spatial_index.gd` gruppiert Standorte in 128 × 128 Pixel
großen Zellen. Bei der Welterzeugung und nach dem Laden baut die
Pflanzensuche den Index neu auf. Für weitere Arten von Standorten
kann eine eigene Instanz mit lokalen Weltkoordinaten verwendet werden.

`godot --headless res://tests/scaling.tscn` prüft die Kataloge und
Zellgrenzen und misst mit Seed 4185 die Pflanzensuche und das Frachtgewicht.
Die Tests vergleichen Ergebnisse, die Laufzeiten dienen zur Orientierung.

## Projekt starten

1. Im Godot-Projektmanager [project.godot](project.godot) importieren.
2. Das Projekt öffnen und den ersten Import abwarten.
3. Mit **F5** das [Hauptmenü](ui/main_menu.tscn) starten. Den Spielmodus wählen
   und auf **Neues Spiel** klicken oder unten einen Spielstand laden.

In jeder neuen Welt stehen am Start nur **Lager und Werkstatt**. Fahrzeuge,
Maschinen und weitere Gebäude kannst du im Spiel selbst bauen.

## Grafik & Leistung

Öffne **F1 → Grafik & Leistung**. Die Auswahl wird für alle Welten in
`user://leistung.cfg` gespeichert. Einzelne Werte lassen sich unabhängig
vom Profil ändern. Die Leistungsanzeige bleibt beim Profilwechsel erhalten.

| Profil | FPS-Limit | Energiesparmodus | Sichtweite | Schatten | Wasser | Partikel | Wettereffekte |
| --- | ---: | --- | --- | --- | --- | ---: | --- |
| Energiesparend | 30 | An | Nah | Aus | Niedrig | 35 % | Aus |
| Ausgeglichen | 60 | An | Normal | Mittel | Mittel | 70 % | An |
| Hoch | 120 | Aus | Weit | Hoch | Hoch | 100 % | An |

Die Grafikqualität steuert Himmelsdetails und die Anzahl der Lichtquellen.
Die Sichtweite bestimmt, wie weit Höhlendetails gezeichnet und Geländeblöcke
vorgeladen werden. Der Kamerazoom bleibt unabhängig davon. Die Wetteroption
blendet Niederschlag und Blitze aus. Wetter und Wasser werden weiter simuliert.

Unter **Erweiterte FPS-Einstellungen** kannst du niedrigere Limits für
Stillstand, Kamerafahrten, Inventar, Pause und minimierte Fenster festlegen.
Ohne Energiesparmodus gilt durchgehend die gewählte FPS-Begrenzung.

### Grafikprofile vergleichen

Starte den Benchmark in PowerShell vom Projektordner aus mit der normalen
Godot-EXE. Die Konsolenvariante startet einen zweiten Prozess und würde die
CPU- und RAM-Messung verfälschen.

```powershell
.\tests\profile_benchmark.ps1 -Godot "C:\Pfad\Godot_v4.8-stable_win64.exe"
```

Der Test startet eine eigene Mischwelt mit Seed 4185. Er schaltet die Profile
nacheinander um und wiederholt die Messung in umgekehrter Reihenfolge.
Nach einer Sekunde Aufwärmzeit folgen jeweils vier Sekunden Messzeit.
Die Szenen zeigen die Welt bei Zoom 0,65, eine Kamerafahrt mit 900 Pixeln
pro Sekunde bei Zoom 1,5, ein Gewitter und 80 zusätzliche Gebäude.
Die Wetteroption des jeweiligen Profils bleibt aktiv. Energiesparend
simuliert das Gewitter ohne sichtbaren Niederschlag und Blitze.

Die Datei `build/profile-results.csv` enthält FPS, Framezeiten in Millisekunden,
CPU-Anteil an der gesamten logischen Rechenkapazität und Arbeitsspeicher
des Godot-Prozesses in MiB. `p95_ms` ist die Zeit, innerhalb der 95 Prozent
der Bilder fertig waren. Die Ziffern 0, 1 und 2 stehen für Energiesparend,
Ausgeglichen und Hoch. Die tatsächlich gerenderte Auflösung steht in
`build/profile-run.log`. Die FPS-Grenzen bleiben standardmäßig eingeschaltet.
`draw_calls` gibt den Mittelwert der von Godot gezählten Zeichenaufrufe pro
Bild an. Pro Szene erzeugt der erste Durchlauf auf Hoch nach der Messung
ein Vergleichsbild im Ordner `build/`.

Die Baumkronen verwenden pro Baum ein Mesh, die normalen Lager und Werkstätten
jeweils eine gemeinsame Fassade pro Gebäudetyp. Rauch, Schilder und Ausbau
bleiben getrennt. Berge und Baumlinie verschieben sich mit der Kamera.
Ihre Geometrie wird bei Änderungen an Farben, Jahreszeit, Zoom oder beim
Verlassen des vorbereiteten Bereichs neu aufgebaut.

Mit dem zusätzlichen Parameter `-Uncapped` misst du die Leistungsreserven.
Der Test deaktiviert die dynamische FPS-Regelung, das feste Limit und VSync
für diesen Prozess. Die Grafikoptionen der Profile bleiben erhalten.
Die Ergebnisse landen separat in `build/uncapped-results.csv` und
`build/uncapped-run.log`. Deine gespeicherten Spieleinstellungen bleiben
unverändert.

Für die Wetteranalyse startet `res://tests/weather_profile.tscn` eine
eigene Messung mit Grafik auf Hoch. Sie lässt das Gewitter weiterlaufen
und blendet die Effekte abwechselnd aus und ein. Nach 60 Aufwärmbildern
misst sie jeweils 240 Bilder. Die Konsole zeigt Mikrosekunden pro Bild.
`rain` ist in `sky` enthalten, `splashes` in `nature`. Die Zeiten messen
die Skriptaufrufe einschließlich Zeichenbefehlen, keine GPU-Zeit.
Im Windows-Benchmark beschreibt `main_core_pct` die CPU-Zeit des ältesten
Prozessthreads als Prozent eines logischen Prozessors.

### Hintergrundaufgaben und Vergleichstest

Ab drei logischen Prozessoren verwendet das Spiel Godots `WorkerThreadPool`.
Bei mindestens vier aufwendigeren neuen Geländeblöcken teilen sich bis zu
vier Aufgaben die Erzeugung. Bereits geladene und gespeicherte Blöcke bleiben
im normalen Cache. Nur der Hauptthread übernimmt die Ergebnisse, bevor er
Texturen aktualisiert. Der Wechsel zu einer neuen Welt kann daher keine
alten Aufträge zurücklassen.

Ab 200 Niederschlagspartikeln berechnet eine Aufgabe Regenlinien und
Schneepositionen aus Kopien der sichtbaren Geländespalten. Gleichzeitig
zeichnet der Hauptthread den Himmel. Vor der Darstellung des Niederschlags
wartet er bei Bedarf auf das Ergebnis desselben Bildes. Die Zeitangabe
`rain` umfasst dann nur die Übernahme einschließlich Wartezeit und Zeichnen.
Die gesamte Zeit für den Himmel einschließlich Auftragsstart steht in `sky`.

Mit `godot --headless --path . --script tests/threads.gd` vergleichst du
die Geländedaten, Regenlinien und Schneepositionen mit der seriellen Berechnung.

### Leistungsanzeige

Mit **F3** blendest du draußen die Leistungsanzeige ein und aus. Sie zeigt
zweimal pro Sekunde FPS, Frame- und Physikzeit sowie die Anzahl aktiver und
vorhandener Wasser-, Lava- und Ölpixel. „Blöcke“ zählt die mit Lava oder Öl
belegten 64 × 64 Pixel großen Bereiche. In Gebäuden behält F3 seine Funktion.

## Zwei Arbeiter im Einzelspiel

Mit **Komma (,)** aktivierst du beim ersten Wechsel einen zweiten Arbeiter am
Startpunkt. Danach wechselst du zwischen beiden. Der wartende Arbeiter ist
blau markiert. Beide teilen das Inventar, behalten aber ihre eigene Position,
Gesundheit und Luft. Wechsle draußen bei geschlossenem Inventar und Baumenü
und lass vorher die Lore los.

## Karte, Statistik und Tutorial

Klicke auf die Minikarte oder öffne **Esc → Karte**. Das Spiel pausiert.
Mit dem Mausrad zoomst du bis auf das Zwölffache, mit gedrückter linker
Maustaste verschiebst du die Ansicht. Ein Linksklick setzt einen von 32
nummerierten Pins, ein Rechtsklick entfernt ihn. Die Minikarte zeigt die
Pins ebenfalls an. Der Spielstand speichert sie zusammen mit dem Tutorial
und den Statistiken.

**Esc → Statistik** zeigt fertige Produkte aus Werkstätten, Fabriken und
Landwirtschaft, aktive Betriebe, Lagerbelegung, Beschäftigte und Brotvorrat.
Der Handelssaldo umfasst Verkäufe, Aufträge und Einkäufe am Markt. Bei
älteren Spielständen beginnt die Aufzeichnung nach dem ersten Laden.

**Esc → Tutorial** startet fünf Aufgaben. Klicke auf den Aufgabenhinweis
im Spiel, um das Tutorial fortzusetzen oder zu beenden.

Im Inventar (**Tab**) rüstet ein Klick den Gegenstand aus. Ziehe einen
Stapel auf einen anderen Platz, um ihn zu verschieben oder zu tauschen.
Gleiche Waren lassen sich bis zur Stapelgrenze zusammenlegen. Batterien
und Eimer bleiben einzeln. Im Baukatalog (**B**) sind die Pläne nach
Forschungsstufe sortiert. Suche nach Namen oder Material und kombiniere
die Filter für Kategorie, erforschte und sofort baubare Pläne.

## Spielmodi

Wähle im Hauptmenü links neben dem Seed den Spielmodus. Neue Spiele starten auf der Mischwelt.
Ein Spielstand bringt seinen eigenen Modus und Fortschritt mit. Spielstände
ohne Modusdaten bleiben im freien Spiel.

| Modus | Spielregeln |
| --- | --- |
| Freies Spiel | Bisherige Regeln mit frei wählbarem Kampfmodus. |
| Sandbox | Alle Technologien, kostenloser Bau, Herstellung und Reparaturen. Im Lager kannst du auch bei leerem Bestand Gegenstände entnehmen. |
| Überleben | Kämpfe sind aktiv. Unwetter beschleunigen den Hunger. Bei 60 % Sättigung verbrauchst du automatisch eine der drei Startrationen, danach Brot im nächstgelegenen Wohnhaus innerhalb von 640 Pixeln. Bei 0 % verlierst du Lebenspunkte. |
| Wirtschaft | Die erste Messung mit mindestens 500 Münzen im Geldbeutel gewinnt. Handel und Aufträge helfen beim Aufbau des Vermögens. |
| Kampagne | Baue ein Wohnhaus, erreiche Handwerk und wirb eine Arbeitskraft an, lagere zwei Brote in einem Wohnhaus und erreiche Industrie mit 150 Münzen. Jede Mission bringt 15 Münzen. |
| Verteidigung | Du beginnst mit Schwert und Handwerk. Nach 45 Sekunden folgt der erste Angriff. Zwischen den sechs Wellen liegen jeweils 20 Sekunden. In der letzten Welle erscheint ein Hauptmann. |
| LAN · Kooperation | Gemeinsames Bauen mit Inventar und Lagern des Hosts. |
| LAN · Wettbau | Wer zuerst Wohnhaus, Bauernhof und Getreidefeld errichtet, gewinnt. Jeder dieser drei Pläne ist für jede Seite einmal kostenlos, sobald beide verbunden sind. Die Wertung erfasst abgeschlossene Bauten. Die übrige Wirtschaft bleibt gemeinsam. |

Nach einem Sieg kannst du weiterspielen. Die LAN-Modi öffnen bei einem
Neustart direkt das Verbindungsmenü.

## Sprengen, Wasserdruck und Brandschutz

Öffne **B → Sprengen & Löschen**. Wähle einen Plan und platziere ihn mit
Linksklick. Bei Ladungen kennzeichnet der Kreis den Schadensbereich von
62 Pixeln. Auch im friedlichen Modus können Explosionen dich verletzen.

| Plan | Forschung | Bedienung |
| --- | --- | --- |
| Dynamit | Handwerk | Die Zündschnur läuft ab dem Platzieren fünf Spielsekunden. |
| Sprinkler | Mechanik | Auf ein Gebäude klicken. Der Sprinkler löscht dort automatisch und braucht keinen Rohranschluss. |
| Fernladung | Industrie | Außerhalb von Gebäuden bei geschlossenem Inventar **Punkt (.)** drücken, um alle Fernladungen zu zünden. |

Nahe Ladungen können eine Kettenreaktion auslösen. Materialhärte beeinflusst
Abbauzeit und Kratergröße. Ein Durchbruch unter einem See kann Stollen fluten.
Die Simulation berechnet seitliche Strömung und den Pegelausgleich in kurzen,
wassergefüllten Querverbindungen lokal. Eine Wasserpumpe hilft beim Entwässern.

Lava und Explosionen entzünden Gebäude. Flammen können auf Bäume und
Nachbargebäude übergreifen. Wasser und Niederschlag helfen beim Löschen.
Weise im Wohnhaus über die Tasten **1–4** einer Arbeitskraft den Beruf
**Feuerwehrmann** zu. Wache, versorgte Feuerwehrleute löschen automatisch
Gebäudebrände im Umkreis von 640 Pixeln. Sprinkler arbeiten auch nachts.
Spielstände enthalten laufende Zündschnüre, Fernladungen, Brände und Sprinkler.

## Fahrzeuge und Maschinen

Unter **B → Fahrzeuge** findest du die Baupläne. **L** steigt am nächsten
Fahrzeug ein oder aus. **A/D** steuern, **F** öffnet die Fracht und **M**
schaltet die automatische Übergabe ein oder aus.

| Stufe | Fahrzeug | Bedienung |
| --- | --- | --- |
| 3 | Heißluftballon | ↑/↓ für die Höhe, A/D für langsame Seitenfahrt |
| 4 | Bagger | ↑/↓ verstellt den Arm, Leertaste gräbt auf der gewählten Seite |
| 4 | Radlader | Leertaste nimmt lose Fracht vor der Schaufel auf, bis zu 24 Einheiten |
| 4 | Dampflok | Auf einem geraden Gleis mit mindestens 92 Pixeln Schiene links vom Lokmittelpunkt bauen. Zwei feste Waggons mit gemeinsamem Stauraum für 900 Einheiten |
| 4 | Luftschiff | ↑/↓ und A/D für schnellen Flug |
| 5 | Tunnelbohrer | Leertaste halten und seitlich fahren, um einen 39 Pixel hohen Gang zu fräsen |
| 5 | U-Boot | Im Wasser bauen. ↑/↓ regelt die Tiefe. Die Kabine versorgt den Fahrer mit Luft |

Bagger und Bohrer liefern Rohstoffe wie beim Abbau von Hand. Alle sieben
Fahrzeuge und die Motorlore starten mit vollem Tank. **Einfg** füllt den Tank mit einem Kanister Treibstoff komplett.
Fehlt Treibstoff, bringt eine Kohle bis zu 30 weitere Betriebssekunden.
Für beide Brennstoffe wird zuerst die Fracht und dann das Inventar geprüft.
Ein voller Tank reicht für 60 Sekunden Fahrt oder 30 Sekunden Werkzeugbetrieb.
Flug und Tauchbetrieb verbrauchen auch beim Schweben Energie. Ohne Treibstoff
sinken Fluggeräte und das U-Boot steigt auf.

Unter **G** kosten die automatisch getragenen Tauchgeräte zwei Eisenbarren
und ein Bauteil. Sie vervierfachen die Atemzeit außerhalb des U-Boots.

## Forschung und Technologie

Öffne **B → Forschung** oder drücke **Ende**. Die Welt pausiert. Ein Klick auf
die nächste Stufe verbraucht die angezeigten Rohstoffe aus Inventar und
Lagerhäusern. Die Forschung gilt für die ganze Welt. Für diese Version bitte eine neue Welt starten.

| Stufe | Kosten | Freischaltungen |
| --- | --- | --- |
| 1 Grundlagen | Start | Windrad, Kabel, Werkstatt, Schmelzofen, Sägewerk, Holzkohle |
| 2 Handwerk | 6 Holz, 6 Stein, 3 Ziegel | Forschungszentrum, Küche & Apotheke, Metallwerkzeuge, Schmiede, Landwirtschaft, Handel, Zinn und Bronze |
| 3 Metallurgie | 4 Kupferbarren, 2 Bronze, 4 Kohle, 2 Basispakete | Glas, Zement, Zahnräder, Bauteile, Windrad II, Aufzug und Förderbänder |
| 4 Mechanik | 6 Eisenbarren, 4 Zahnräder, 4 Bretter, 2 Mechanikpakete | Stahl, Beton, Kraftwerke, Fabrikautomatik, Pumpen |
| 5 Industrie | 6 Stahl, 4 Glas, 4 Beton, 2 Industriepakete | Aluminium, Stahlrohre, Kupferdraht, Windrad III, Tunnelbohrer, U-Boot, Raffinerie und Elektromotor |
| 6 Elektrotechnik | 4 Kupferdraht, 3 Stahlrohre, 2 Aluminium, 2 Elektromotoren, 2 Elektropakete | Elektronikfabrik, Treibstoffgenerator, Silizium und 50 % mehr Strom aus Kohle und Wasser |
| 7 Hochtechnologie | 1 Computer, 2 Lithiumakkus, 2 Diamanten, 1 Technikpaket | Bohrmaschine auf Platz 2, Roboterarme und Projekt Tiefbohrung |
| 8 Robotik | 3 Titan, 2 Nickel, 2 Kobalt, 2 Computer | Roboter, Drohnen, Solarenergie, Geothermie, erste Großprojekte |
| 9 Zukunftstechnologie | 4 Wolfram, 3 Seltene Erden, 2 Platin, 2 Technikpakete | Kernkraft, Teleporter, Energiebarrieren, Wetterkontrolle |
| 10 Raumfahrt | 5 Meteoritenerz, 3 Energiekristalle, 3 Computer, 3 Technikpakete | Fusion, Satelliten, Weltraumbahnhof, Weltkernbohrer und Terraforming |

Neue Karten enthalten Lehm nahe der Oberfläche, Kalkstein und Zinnerz in mittleren
Schichten, darunter Bauxit und Quarz. Diamanten liegen besonders tief. Lehm lässt
sich auch mit der Schaufel abbauen. Lithium liegt in violetten Adern etwa
1.850 bis 2.950 Pixel unter der Oberfläche.

### Forschungszentrum und Projekte

Baue ab Handwerk ein Forschungszentrum unter **B → Produktion** für 5 Bretter,
4 Ziegel und 2 Kupferbarren. Im Sägewerk entstehen aus 1 Holz 4 Papier.
Betritt das Zentrum mit **W**. Jeder Auftrag ergibt 2 Pakete.

| Paket | Ab Stufe | Zutaten |
|---|---|---|
| Basispaket | 2 | 1 Papier, 1 Holz, 1 Stein |
| Biopaket | 2 | 1 Papier, 1 Setzling, 1 Erde |
| Mechanikpaket | 3 | 1 Zahnrad, 1 Kupferbarren |
| Industriepaket | 4 | 1 Stahl, 1 Glas, 1 Bauteil |
| Elektropaket | 5 | 2 Kupferdraht, 1 Aluminium, 1 Gummi |
| Technikpaket | 6 | 1 Platine, 1 Silizium, 1 Gold |

Unter **Ende → Forschungszweige** kannst du Projekte in beliebiger Reihenfolge
einplanen, sobald ihre Voraussetzungen erfüllt sind. Klickst du einen Auftrag an,
werden die Zutaten sofort verbraucht. Schließe das Menü, damit die Zeit weiterläuft.
Jedes freie Zentrum arbeitet am ersten Projekt der gemeinsamen Warteschlange.
Mit 30 E arbeitet es doppelt so schnell. Während der Paketproduktion pausiert
die Projektarbeit dieses Zentrums. In der Sandbox ist alles freigeschaltet.

| Zweig | Projekt | Wirkung |
|---|---|---|
| Bergbau | Werkzeugschliff | 25 % schneller graben |
| Bergbau | Tiefbohrung nach Werkzeugschliff | Automatischer Tiefbohrer ab Stufe 7 |
| Energie | Rotorprofile | 20 % mehr Windstrom |
| Energie | Zelltechnik nach Rotorprofilen | Doppelte Zellenausbeute, Batterie lädt und entlädt mit bis zu 120 E/s |
| Landwirtschaft | Fruchtfolge | 30 % schnellerer Feldanbau |
| Transport | Spargetriebe | 25 % weniger Treibstoffverbrauch |
| Industrie | Fließfertigung | 20 % mehr Produktionstempo mit Strom |
| Industrie | Chipfertigung nach Fließfertigung | Zwei Steuerchips pro Auftrag |

### Tierwelt, Jagd und Landwirtschaft

Mit **leerer Hand und E** kannst du Schafe scheren, Kühe melken,
Eier holen, Fische angeln und bei Kristallkäfern Sternkristalle sammeln.
Bei mehreren Zielen haben Bodenfunde und Pflanzen Vorrang.
Zum Angeln genügen bis zu 68 Pixel Abstand und freie Sicht.
**Umschalt + E** jagt das nächste Wild in bis zu 82 Pixeln Entfernung.
Stalltiere sind geschützt. Wild lässt Fleisch und meist eine Tierhaut
zurück. Wildschweine wehren sich, Bären verteidigen ihr Revier und
Wölfe greifen nachts an. Ein Hai wird für Schwimmer gefährlich.

| Forschung | Gebäude unter B → Tierwelt & Anbau | Produktion |
|---|---|---|
| 2 | Tierstall | Ein Getreide für zwei Wolle vom Schaf oder zwei Milch von der Kuh |
| 2 | Hühnerstall | Ein Getreide für drei Eier |
| 2 | Fischerei | Einen Fisch in 180 Pixeln Umkreis fangen oder einen Fisch mit einem Holz räuchern |
| 2 | Imkerei | Eine Portion Beeren für zwei Honig, im Winter ruhen die Bienen |
| 3 | Gerberei | Eine Tierhaut für zwei Leder |
| 3 | Weberei | Zwei Wolle für einen Stoff, zwei Stoff und ein Leder für Winterkleidung |
| 4 | Gewächshaus | Aus einem Getreide werden vier, aus einem Heilkraut oder einer Portion Beeren jeweils drei |

Der Tierstall bringt Schaf und Kuh mit. Am Bauernhof und am Hühnerstall
erscheinen Hühner. Nach dem Scheren, Melken oder Eierholen braucht das
Tier 40 Sekunden Erholung. Ein Stallauftrag füttert das Tier und nutzt
denselben Vorrat wie das Sammeln von Hand. Winterkleidung erhöht das
Lauftempo im Winter um 20 %, solange sie im Inventar liegt.

Tiere suchen Futter und können im Frühjahr und Sommer Nachwuchs bekommen.
Füchse stehlen Brot aus Wohnhäusern, Wildschweine schädigen Felder.
Bären halten Winterruhe. In Höhlen schrecken Lichtquellen Fledermäuse
auf. Tief unter der Oberfläche graben Würmer durch Erde und Stein.
Erzadern und gemauerte Ziegel bleiben erhalten.

### Sammeln, Kochen und Heilen

Mit leerer Hand neben einer Pflanze **E** drücken. Rote Beeren, goldene
Getreideähren und weiße Heilkräuter wachsen an der Oberfläche. Sie reifen
im Frühling nach 90, 120 bzw. 150 Spielsekunden erneut. Bei einer Ernte
im Sommer verkürzt sich die Wartezeit um 20 %, im Herbst verlängert sie
sich um 25 % und im Winter auf das 2,5-Fache. In den Schneebergen blüht
bei winterlichem Frost an einzelnen Standorten die hellblaue Frostblume.
In Höhlen wachsen Leuchtpilze
nach 180 Sekunden nach. Pflanzenkunde halbiert diese Zeiten für neue Ernten.
Wird der Boden einer Pflanze abgetragen, kann sie dort nicht weiterwachsen.

Baue ab Handwerk unter **B → Produktion** die **Küche & Apotheke** aus
4 Brettern, 3 Ziegeln und 2 Stein. Getreide, Mehl und Brot kannst du auch
im Wohnhaus entnehmen oder für die Bewohner zurücklegen.

| Ab Stufe | Zutaten | Ergebnis |
|---|---|---|
| 2 | 2 Getreide | 2 Mehl |
| 2 | 1 Mehl | 2 Brot |
| 2 | 1 Leuchtpilz, 1 Mehl | 2 Pilzeintöpfe |
| 2 | 2 Heilkräuter, 1 Portion Beeren | 1 Medizin |
| 2 | 2 Milch | 1 Käse |
| 2 | 2 Eier | 1 Omelett |
| 2 | 1 Honig, 1 Heilkraut | 2 Medizin |
| 2 | 1 Wildfleisch, 1 Holz | 1 Wildbraten |
| 3 | 1 Räucherfisch, 1 Brot | 2 Reiseproviant |
| 4 | 1 Frostblume, 1 Honig | 1 Elixier |
| 4 | 1 Medizin, 1 Leuchtpilz, 1 Lichtkristall | 2 Elixiere |

Mit **Tab** eine Ware in die Hand nehmen, dann draußen **E** drücken.
**H** verbraucht direkt eine Medizin im Inventar. Bei voller Gesundheit
und Sättigung wird nichts verbraucht. Im Überlebensmodus bleibt die
automatische Versorgung aus Rationen und Wohnhäusern aktiv.

| Ware | Lebenspunkte | Sättigung im Überlebensmodus |
|---|---:|---:|
| Beeren | 8 | 15 Prozentpunkte |
| Brot | 20 | 40 Prozentpunkte |
| Pilzeintopf | 35 | 60 Prozentpunkte |
| Medizin | 50, mit Heilkunde 75 | – |
| Elixier | 100 | – |

### Kristalle, Artefakte und Welttechnologien

In Kristallgrotten **E** mit leerer Hand drücken. Etwa jede fünfte
Kristallgruppe trägt einen goldenen Stern und liefert einen Sternkristall.
Die übrigen liefern Lichtkristalle. Kristalle wachsen nicht nach.

1. Im Museum einen geborgenen Fund anklicken, um ihn auszustellen.
2. Unter **Ende → Forschungszweige** ab Stufe 3 die Artefaktanalyse mit
   2 Basispaketen und 1 Lichtkristall beginnen. Nach Abschluss forschen die
   Zentren 25 % schneller. Das Exponat bleibt in der Vitrine.
3. Ein Kammerrelikt ausstellen, etwa Sonnenkrone, Sternkompass oder Mondkelch.
   Ab Stufe 4 mit 1 Sternkristall und 1 Industriepaket die Technologie
   der aktuellen Welt erforschen.

| Welt | Technologie | Wirkung |
|---|---|---|
| Mischwelt | Vorratsküche | Doppelt so viel Brot und Pilzeintopf in der Küche |
| Schneewelt | Wintergärten | Getreideanbau im Winter |
| Wüstenwelt | Ölrückgewinnung | 20 statt 30 Öl für Treibstoff, 14 statt 20 für Kunststoff |
| Unterwasserwelt | Druckluft | Halbierter Sauerstoffverbrauch beim Tauchen |
| Wild Wild West | Erzwäsche | Doppelte Ausbeute an Gold- und Silberbarren im Schmelzofen |
| Ritterwelt | Plattenrüstung | 25 % weniger Schaden, gerundet auf mindestens 1 Punkt |

### Elektronik und Tiefbohrung

Die Elektronikfabrik benötigt 3 Stahl, 3 Glas, 4 Kupferdraht und 1 Elektromotor.
Sie stellt ab Stufe 6 folgende Produkte her.

| Produkt | Zutaten |
|---|---|
| Lithiumzelle | 1 Lithium, 1 Kupferdraht |
| Lithiumakku | 2 Lithiumzellen, 1 Kunststoff |
| Platine | 2 Kupferdraht, 1 Silizium, 1 Kunststoff |
| Steuerchip | 1 Silizium, 1 Goldbarren |
| Computer | 1 Platine, 1 Steuerchip, 1 Glas |

Der Lithiumakku ist ein Bauteil für Forschung und Tiefbohrer. Als aufstellbarer
Stromspeicher dient weiterhin die Batterie aus dem Gerätemenü.

Nach dem Projekt **Tiefbohrung** kostet ein Tiefbohrer 5 Stahl, 2 Elektromotoren,
1 Lithiumakku und 1 Computer. Schließe 90 E an und öffne das Gebäude mit **W**.
Der Bohrer prüft beim Betreten einen 65 Pixel breiten Streifen ab 48 Pixeln unter
dem Fundament bis zum Kartenboden. Wähle eine verfügbare Rohstoffart, um den
Dauerbetrieb zu starten. **M** beendet ihn nach dem laufenden Auftrag.
Pro Einheit verschwinden 100 Pixel der gewählten Art. Die Ausgabe geht ins Lager.
Fehlt Lagerplatz, wartet der Bohrer. Bei erschöpfter Ader stoppt er.
Mit autonomen Bergbaurobotern wechselt er selbstständig zum förderbaren
Rohstoff mit dem niedrigsten Lagerbestand.

### Zukunftsindustrie und Großprojekte

Die Spezialrezepte des Tiefbohrers brauchen **120 E** und jeweils 100 Pixel
des Ausgangsmaterials. Der Vorrat wird zwischen allen Rezepten derselben Ader geteilt.

| Ab Stufe | Ausgangsmaterial → Produkt |
|---|---|
| 7 | Stein → Titan, Eisen → Nickel, Kupfer → Kobalt, Kohle → Graphit |
| 8 | Stein → Wolfram oder Uran, Quarz → Seltene Erden, Silber → Platin |
| 9 | Stein → Meteoritenerz, Diamant → Energiekristall |

Unter **Ende → Forschungszweige** bezahlst du die Baukosten und legst den
Standort an der Figur fest. Halte mindestens 72 Pixel Abstand zu anderen
Großprojekten. Jedes Projekt kann einmal pro Welt gebaut werden. Die Bauzeit
beträgt 160 bis 200 Sekunden bei einfacher Laborleistung. Schließe das Menü,
damit der Bau fortschreitet. Aktive Funktionen rufst du über dieselbe Karte auf.

| Großprojekt | Bedienung und Wirkung |
|---|---|
| Staudamm | Speist 300 E am ersten Labor ein. Die Schleuse leitet Wasser von links nach rechts. |
| Tiefenaufzug | Fährt von der Anlage bis y = 1150 und zurück. |
| Unterwasserstadt | Unter Wasser bauen. Im Umkreis von 180 Pixeln regeneriert sich die Atemluft. |
| Forschungsuniversität | Verdoppelt das Tempo der Projektwarteschlange. |
| Robotikzentrum | Beschleunigt Bergbau, Warentransport und Reparaturen durch Roboter. |
| Weltraumbahnhof | Nach Satellitenkommunikation. Eine Mission kostet 3 Treibstoff und liefert am Bahnhof 3 Meteoritenerz und 1 Energiekristall. |
| Wetterkontrollstation | Nach Wetterstationen. Wechselt zwischen klarem Himmel, Regen und Gewitter. |
| Weltkernbohrer | Nach Laserschneider. Öffnet eine Diamantkammer auf neuen Karten bei y = 12.214 mit Rückfahrt. |

Solarenergie, Geothermie, Kernkraft und Fusion speisen Strom über die Anschlüsse
der Forschungszentren ein. Geothermie wirkt ab y = 750. Satellitenkommunikation
hält die Warteschlange auch ohne Labor in Gang. Der Teleporter bringt dich zum
Startpunkt. Terraforming legt in Blickrichtung eine Erdplattform an.

### Phase 14 · Reisen zwischen Welten

Nach Fertigstellung des Weltraumbahnhofs erreichst du im Einzelspiel über
**Ende → Reisen** zehn weitere Welten. In der Sandbox ist das Menü sofort
verfügbar. Verlasse vor dem Start Gebäude, Fahrzeuge und den Baumodus.

Die erste Reise zu einem neuen Ziel kostet **30 Münzen**. Die Strecke bleibt
danach dauerhaft frei. Du kannst direkt zwischen besuchten Welten wechseln
oder jederzeit kostenlos zur Heimat zurückkehren. Du kommst am letzten
Aufenthaltsort an. Auf neuen Welten stehen eine Landeflagge und ein Lager.

| Ziel | Besonderheit | Probe für den Weltenatlas |
|---|---|---|
| Vulkanwelt | Lava, Hitze und Gold | Gold |
| Dschungelwelt | Dichte Wälder und Segelfalter | Holz |
| Sumpfwelt | Zäher Boden, Gas und seltene Elixierblüten | Lehm |
| Kristallwelt | Große, abbaubare Kristallspitzen | Diamant |
| Inselwelt | Viele Buchten und schiffbare Wasserwege | Kalkstein |
| Himmelswelt | Schwebende Inseln über der Tiefe | Quarz |
| Mond | 22 % Schwerkraft und Vakuum | Lithium |
| Marsähnliche Welt | Staubstürme bremsen die Bewegung | Bauxit |
| Asteroidenfeld | Silberreiche Felsen und 14 % Schwerkraft | Silber |
| Fremder Planet | Leuchtpilze und Dreiaugen | Kupfer |

Auf dem Mond und im Asteroidenfeld kannst du dich im Umkreis von 85 Pixeln
um die Flagge mit Sauerstoff versorgen. Außerhalb sinkt der Vorrat. Auf der
Vulkanwelt schützt derselbe Bereich vor Hitze. Im Sumpf markieren grüne
Schwaden die Gasfelder.

- **Fracht** verschickt den ganzen Stapel in deiner Hand. Pro Ziel können
  20 Stapel unterwegs sein. Sie erscheinen beim nächsten Besuch am Startpunkt.
- **Export** verkauft die jeweils gefragte Ware an eine bereits besuchte
  Zielwelt. Der Erlös beträgt das Doppelte des Grundpreises.
- **Weltenatlas** nimmt an jedem Reiseziel einmal eine Probe an. Pro Probe
  steigt das gemeinsame Forschungstempo um fünf Prozentpunkte, maximal um 50 %.
- **Spielstände** enthalten alle besuchten Welten. Die Simulation läuft nur
  am aktuellen Ort. Inventar, Ausrüstung, Münzen und Laborforschung reisen mit.
  Gebäude, Baufortschritt, Kartenmarkierungen und Lager bleiben vor Ort.

### Öl und Energie

1. Suche unterirdisch nach Öl (etwa bei y = 1150). Stelle die Pumpe mit **U**
   auf Öl, wähle mit **F2** die Quelle und mit **F3** den Öltank. Mit **F10**
   startest du die Pumpe. Sie benötigt 40 E.
2. Baue ab Stufe 5 unter **B → Produktion** eine Raffinerie für 4 Stahl,
   3 Beton und 2 Stahlrohre. Sie entnimmt das Öl direkt aus offenen Öltanks
   in bis zu 200 Pixeln Entfernung. Ein weiteres Rohr ist nicht nötig.
3. Betritt die Raffinerie mit **W**. **U** produziert Treibstoff, **I**
   Kunststoff und **O** Gummi. **J**, **N** und **P** entnehmen die Produkte.
   **M** schaltet die automatische Produktion mit Lageranbindung durch.
4. Stelle in der Schmiede Elektromotoren her. Zwei davon benötigst du für
   Elektrotechnik. Ab Stufe 6 kannst du unter **B → Energie** einen
   Treibstoffgenerator aus 1 Elektromotor, 3 Stahl und 4 Kupferdraht bauen.
   Verbinde ihn per Kabel mit dem Netz. Im Gebäude lädt **F** jeweils einen
   Kanister aus dem Inventar. Jeder liefert 45 Sekunden lang 300 E.
   Der Generator verbrennt den Vorrat auch ohne angeschlossene Verbraucher.

### Neue Rezepte

Im Produktionsfenster nach unten scrollen, um weitere Aufträge auszuwählen.
Die Zahl vor dem Produkt zeigt die Ausbeute. Neue Waren im Lager per Klick entnehmen.

| Stufe | Betrieb | Zutaten | Ausbeute |
|---|---|---|---|
| 1 | Schmelzofen | 2 Holz | 2 Holzkohle |
| 1 | Schmelzofen | 1 Lehm | 2 Ziegel |
| 2 | Schmelzofen | 2 Zinnerz + 1 Kohle | 1 Zinnbarren |
| 2 | Schmiede | 1 Kupferbarren + 1 Zinnbarren | 2 Bronze |
| 3 | Schmelzofen | 2 Sand + 1 Holzkohle | 2 Glas |
| 3 | Schmelzofen | 2 Kalkstein + 1 Kohle | 2 Zement |
| 3 | Schmiede | 1 Eisenbarren | 2 Zahnräder |
| 4 | Schmelzofen | 1 Eisenbarren + 1 Holzkohle | 1 Stahl |
| 4 | Schmiede | 1 Zement + 1 Sand + 1 Stein | 2 Beton |
| 5 | Schmelzofen | 2 Bauxit + 1 Kohle | 1 Aluminium |
| 5 | Schmiede | 1 Kupferbarren | 4 Kupferdraht |
| 5 | Schmiede | 1 Stahl | 2 Stahlrohre |
| 5 | Raffinerie | 30 Öl | 2 Treibstoff |
| 5 | Raffinerie | 20 Öl | 2 Kunststoff |
| 5 | Raffinerie | 1 Kunststoff + 1 Schwefel | 2 Gummi |
| 5 | Schmiede | 1 Stahl + 2 Kupferdraht + 1 Gummi | 1 Elektromotor |
| 6 | Schmelzofen | 2 Quarz + 1 Holzkohle | 1 Silizium |

Bleib für den Handbetrieb in der Werkstatt oder Fabrik. Ohne Strom dauert
die Arbeit doppelt so lange. Ziegel entstehen in der Werkstatt aus Erde.
Der Bohrer ersetzt automatisch die Spitzhacke und arbeitet 2,5-mal so schnell
wie das Holzwerkzeug. Roboter erhöhen das Produktionstempo um 50 %.

## Gegner und Verteidigung

Im freien Spiel beginnen neue Welten **friedlich**. Überleben und Verteidigung starten mit aktiven Kämpfen. Öffne **Esc**
und schalte **Friedlich** aus, um Angriffe zuzulassen. Nach dem Einschalten
der Kämpfe hat das Team 25 Sekunden Vorbereitungszeit. Zurück zu „Friedlich“
entfernt Gegner und Pfeile sofort. Ausrüstung und Verteidigungsbauten bleiben
erhalten. Umweltgefahren bleiben in beiden Modi aktiv.

Stelle Ausrüstung über **G** aus Inventar und Lager her. Sie gilt dauerhaft
für das Team. Ziele mit der Maus und halte die jeweilige Taste gedrückt.

| Taste | Aktion | Kosten |
| --- | --- | --- |
| 7 | Nahkampf, ohne Schwert ein schwächerer Schlag | Schwert aus 1 Eisenbarren und 1 Holz |
| 8 | Bogenschuss mit fallender Flugbahn, unbegrenzte Pfeile | 3 Holz |
| 9 | Schild in Zeigerrichtung halten, währenddessen keine Angriffe | 2 Bretter und 1 Stein |
| automatisch | Rüstung mindert Gegnerschaden um rund 35 % | 3 Eisenbarren und 1 Brett |

**B → Verteidigung** bietet Wachtürme, Steinmauern und Stachelfallen.
Türme beschießen Gegner in Sichtweite bis 215 Pixel. Bodenangreifer greifen
Mauern und Türme an. Verbündete können sie passieren. Fallen lösen auf
kurze Entfernung aus und sind nach zwei Sekunden wieder bereit.

Räuber kommen in Gruppen. Zwischen 20 und 6 Uhr können Nachtflügel erscheinen,
die bei Tageslicht verschwinden. Unter Tage ab Kartenhöhe 771 lauern
Höhlenkriecher. Jede sechste Oberflächenwelle führt ein Räuberhauptmann an,
der bei weniger als der Hälfte seiner Lebenspunkte schneller wird.
Jede fünfte Höhlenwelle bringt einen Basaltwächter. Verlasse bei seinem
Angriff den markierten Kreis innerhalb von 1,15 Sekunden oder blocke.
Die beiden Bosse bringen 34 bzw. 55 Münzen.

## Eine eigene Siedlung gründen

Öffne **B → Siedlung**. Baue zuerst ein Wohnhaus, dann einen Bauernhof,
ein Getreidefeld, eine Getreidemühle und eine Bäckerei. Ein Wohnhaus bietet vier Betten. Die Betriebe arbeiten für das nächste
Wohnhaus in weniger als 640 Pixeln Entfernung. Getreide, Mehl und Brot kannst du zwischen Wohnhaus und Inventar übertragen.

Betritt das Wohnhaus mit **W**. Alle Aktionen sind auch anklickbar.

| Taste | Aktion |
| --- | --- |
| U | Eine Person für 6 Münzen anwerben |
| 1 bis 4 | Beruf der jeweiligen Person wechseln |
| I | Zwei Brote für 6 Münzen zukaufen |
| 5, 6, 7 | Je ein Getreide, Mehl oder Brot nehmen |
| 8, 9, 0 | Je ein Getreide, Mehl oder Brot abgeben |
| J | Eine andere eigene Siedlung oder ein Dorf als Handelspartner wählen |
| O | Zwei Brote gegen drei Getreide eines anderen Hofs oder fünf Münzen eines Dorfs tauschen |

Nach einem Handel wartet der Hof 30 Sekunden. Jeder Ort kann jeweils 48 Getreide,
Mehl und Brote bevorraten. Achte auf Vorräte vor dem Winter. Wer hungert,
arbeitet erst nach der nächsten Mahlzeit wieder. Von 22 bis 6 Uhr schlafen
die Bewohner. Hunger und Müdigkeit drücken die Zufriedenheit und damit das Arbeitstempo.

Die ersten vier Angeworbenen übernehmen nacheinander folgende Berufe.

- Landwirte ernten mit Hof und Feld sechs Getreide pro Durchlauf. Im Winter ruht die Aussaat.
- Müller verarbeiten zwei Getreide zu zwei Mehl.
- Bäcker backen aus einem Mehl zwei Brote.
- Ingenieure erhöhen das Tempo neuer Fabrikaufträge in der Nähe um bis zu 25 %.

### Verwaltung im Rathaus

Baue das Rathaus unter **B → Stadt** und betrete es mit **W**. Im Reiter
**Haushalte** wählst du den Wohnort, wirbst Bewohner an, kaufst Brot und
änderst Berufe direkt in der Personenliste. **Berufe** zeigt die Besetzung
und den Arbeitsplatz jedes Berufs. **Versorgung** zeigt die vorhandenen
Einrichtungen, ihre Wirkung und die Stromproduktion. Wohnblöcke haben zwölf
Betten und eine eigene Haushaltsansicht.

Alle Unterkünfte auf der Karte entwickeln sich gemeinsam. Die Voraussetzungen
bauen aufeinander auf. Die Anzeige folgt dem aktuellen Versorgungsstand.

| Stufe | Zusätzliche Bedingung |
| --- | --- |
| Lager | Erste Unterkunft |
| Weiler | 3 Personen und Brot |
| Dorf | 8 Personen und 3 verschiedene Berufe |
| Gemeinde | 15 Personen und laufende Stromversorgung |
| Kleinstadt | 25 Personen und ein Industriebetrieb |
| Stadt | 40 Personen, Wasserwerk und Abwasseranlage |
| Metropole | 60 Personen, Universität und Technikstufe 6 |

Mit Rathaus, freien Betten, mindestens 65 % mittlerer Zufriedenheit und
einem Brot je Bewohner im Haus (mindestens zwei) zieht nach 90 Sekunden
eine Person ein. Auch leere Siedlungen können so starten. Wer 120 Sekunden
unter 25 % Zufriedenheit bleibt, wandert ab. Beschäftigte schlafen von
22 bis 6 Uhr und ruhen bei Erschöpfung zusätzlich. Hunger schadet der Gesundheit.
Unter 20 Gesundheit ruht die Arbeit. Talente und Berufserfahrung erhöhen
die Arbeitsleistung. Schule und Universität beschleunigen das Lernen.

- Holzfäller und Bergarbeiter teilen sich den automatischen Lagerarbeiter
  in wechselnden Schichten. Manuelle Lageraufträge haben Vorrang. Förster
  pflanzen an freien Stellen im Umfeld eines Lagers nach.
- Schmiede, Tierpfleger, Fischer und Köche starten das erste Rezept ihres
  Betriebs mit Lagerzutaten. Köche backen bei vorhandenem Mehl Brot. Manuell festgelegte Automatik hat Vorrang.
- Bauarbeiter sparen bei größeren Bauplänen eine Einheit Holz, Brett oder
  Stein und reparieren Schäden. Wissenschaftler erhöhen das Labortempo.
- Ärzte behandeln Kranke in der Umgebung. Soldaten greifen Gegner an.
  Feuerwehrleute bekämpfen Brände. Die jeweiligen Gebäude verstärken sie.
- Transportarbeiter verteilen Brot und gleichen Holzbestände aus.
  Händler kaufen bei Knappheit Brot und handeln mit Überschüssen.

Beim Abriss eines Wohnhauses gehen seine Vorräte und die Belegschaft verloren.

## Siedlungen und Begegnungen

Auf trockenem Boden entstehen bis zu vier Siedlungen. Mit **W** vor der Tür öffnest
du die Innenansicht eines Hauses, mit **Esc** gehst du wieder hinaus. Mit **W**
kannst du auch Ortskundige, Wanderhändler und Reisende ansprechen.

| Ortstyp | Spezialitäten | Spende im Rathaus |
| --- | --- | --- |
| Holzfällerdorf | Holz und Bretter | 3 Stein |
| Bergstadt | Kohle und Eisenerz | 3 Holz |
| Handelsstadt | Kupfer und Kupferbarren | 4 Bretter |
| Bergfestung | Stein und Ziegel | 2 Kohle |

In der **Markthalle** unter der gestreiften Markise stehen die Spezialitäten oben.
Tagespreise und Aufträge gelten weltweit. Die erste Lieferung in einer Markthalle
schließt Freundschaft mit diesem Ort. Alternativ spendest du im **Rathaus**
unter der Fahne mit **U** Baumaterial. Freunde erhalten 10 % Rabatt auf die
örtlichen Spezialitäten. Mit **I** schließt du für 20 Münzen ein Handelsabkommen.
Der Rabatt steigt auf 20 % (auf ganze Münzen gerundet) und deine Wohnhäuser
bekommen für 2 Brot beim Handel mit diesem Ort 8 statt 5 Münzen.
Die Beziehung zu jedem Ort wird getrennt gespeichert.

Neue Welten haben einen Wanderhändler im Startgebiet und einen Ortskundigen
pro Siedlung. Bei Nacht und Sturm bleiben sie in der Nähe ihrer Ausgangspunkte.
Hasen und Füchse fliehen, wenn du näher kommst.

Reisende mit einem **!** brauchen unterwegs Hilfe. Sprich sie mit **W** an und liefere die angezeigten Materialien mit **U** für eine einmalige Münzbelohnung. Nach 75 Sekunden ziehen sie weiter, ein laufendes Gespräch wartet auf dich. Der Spielstand merkt sich Dörfer, Figuren und erledigte Gesuche.

## Wirtschaft und Handel

Unter **B → Produktion → Handelsposten** baust du mit 4 Brettern, 4 Stein
und 2 Ziegeln einen Markt. Betritt ihn mit **W**. Jede Welt startet mit
40 Münzen. Beide Arbeiter und alle Handelsposten teilen sich diese Kasse.

- **Kaufen** legt ein Stück ins Inventar. Bei Platzmangel behältst du
  das Geld. **Verkaufen** nimmt ein Stück zuerst aus dem Inventar,
  danach aus dem nächstgelegenen Lager mit Bestand.
- Unter der Ware stehen der gemeinsame Bestand und die Abweichung des
  Verkaufspreises vom Grundpreis. Die Preise wechseln um Mitternacht.
  Der Kaufpreis liegt über dem Verkaufspreis.
- **Aufträge** zeigt drei Lieferungen pro Spieltag. Sobald du die gesamte
  Menge besitzt, bezahlt **Liefern** den Tageswert plus 25 % aufgerundet
  auf volle Münzen. Jeder Auftrag kann einmal pro Welt und Tag erfüllt
  werden. Nicht erledigte Aufträge verfallen um Mitternacht.
- Münzen und erfüllte Aufträge bleiben beim Laden und beim Abriss eines
  Handelspostens erhalten. Auch ältere Spielstände beginnen mit 40 Münzen.

## Schätze und Museum

Ab Y 1250 kannst du beim Graben Rubine, Saphire, Smaragde und Fossilien
freilegen. Sammle sie mit leerer Hand über **E** ein. **Tab → Funde** zeigt
den Fundort, die Seltenheit und je nach Fund das geschätzte Alter oder
das Gewicht in Karat. Die Sammlung braucht keine Inventarplätze.
Ab Y 3000 steigt die Chance auf legendäre Stücke. Nur etwa jedes vierte
Suchfeld von 180 × 120 Pixeln enthält einen möglichen Edelsteinfund.
Für neue Welten sucht der Generator in fünf Tiefenbereichen jeweils Platz
für eine oder zwei Schatzkammern. Bereits gespeicherte Kammern bleiben erhalten.

Baue unter **B → Produktion → Museum** ein Museum aus 5 Brettern, 6 Ziegeln
und 1 Goldbarren. Öffne es mit **W**. Klicke bis zu drei Funde an, um
sie in den Schaufenstern auszustellen. Ein weiterer Klick nimmt das Stück
wieder heraus. Beim Abriss bleibt die Sammlung erhalten.

Solange ein Museum steht, nennt das Fundbuch die ungefähre Richtung und
Entfernung zur nächsten verschlossenen Schatzkammer. Öffne das Buch
unterwegs erneut, um die Angaben zu aktualisieren. Beim Graben in der Nähe
erscheint der Hinweis „Hohler Klang …“. Durchbrich die Wand und öffne die
Truhe mit leerer Hand über **E**. Jede Kammer enthält genau ein Relikt:
Sonnenkrone, Sternkompass oder Mondkelch.

## Höhlen und unterirdische Seen

Die Grubenlampe schaltet sich in tiefen Höhlen automatisch ein. An der Oberfläche
bleibt sie auch nachts und bei Unwetter aus. Fels wirft im Schein der Grubenlampe weiche Schatten. Beim Graben
wandert das Licht durch neue Öffnungen. Kristalle, Pilze und Lava beleuchten
den Fels in ihrer Umgebung. Bei klarem Wetter kannst du nachts über den
Wiesen Glühwürmchen entdecken.

Im Lampenlicht schwebt Staub. Von Höhlendecken und Tropfsteinen fallen
Tropfen, über manchen Seen auch kleine Wasserfälle. Diese Effekte füllen
die Seen nicht auf und verändern die Wassersimulation nicht.

Wasser auf ebenem Boden kommt zur Ruhe. Wenn du darunter gräbst oder
von oben Wasser nachfließt, bewegt es sich wieder. Große Wassermengen
verteilen sich über mehrere Simulationsschritte.

Auf neuen Karten führen gewundene Gänge zu Kuppelhallen, übereinanderliegenden
Galerien, verzweigten Kammern und schrägen Schächten. Länge, Steigung und Höhe
der Gänge variieren. Unter Tage wechselt die Musik zu „Kristallgrotte“.
Leuchtpilze, Kristalle und Tropfsteine schmücken die Höhlen. Ab einer Kartentiefe
von 1.250 Pixeln kannst du beim Graben versteckte Ammoniten und Fischskelette
freilegen. Die Funde bleiben in der Wand sichtbar und werden mitgespeichert.
Beleuchtete Stollen entstehen erst durch den Bau einer Verkleidung.
An der Oberfläche gehen die Ufer von Seen, Oasen und Inseln über flache
Sandstrände ins Wasser über. Im Osten der Mischwelt liegt ein Binnenmeer.
In den beiden oberen Höhlenebenen findest du Seen und geflutete Gänge mit
zwei Zugängen. Achte beim Durchtauchen auf den Sauerstoffvorrat.
In der tiefsten Ebene liegen Lavaseen. Die Lage hängt vom
Seed ab. Bestehende Spielstände behalten ihre bisherigen Höhlen.

## Welten

### Phase 15 – Große Welten

Die Spielwelt und die Expeditionsziele messen 24.000 × 12.288 Pixel.
Das entspricht der achtfachen Fläche der bisherigen Karte. Die Mischwelt
hat pro 6.000 Pixel Breite ein Meer und fünf kleinere Seen. Das HUD zeigt dauerhaft
die Position in Pixeln an. X wächst nach rechts, Y nach unten. In der Weltkarte kannst du zoomen, die Ansicht
verschieben und Ziele markieren. Nach der Teleporter-Forschung reist du im
Einzelspiel zu Fuß mit Umschalt + Klick zu einem blau markierten Lager.

Das Gelände ist in Blöcke von 128 × 128 Pixeln unterteilt. Die Kamera lädt
Geländetexturen für den sichtbaren Ausschnitt und einen Rand. Der Materialcache
hält bis zu 768 entpackte Blöcke. Der zusätzliche Untergrund entsteht aus
Welt-Seed und Blockkoordinaten. Vorab angelegte und geänderte Blöcke werden
einzeln komprimiert gespeichert. Die Übersicht zeigt für unerforschte Bereiche
eine vereinfachte Vorschau. Die Weltgrenzen sind weiterhin fest, die Oberfläche
wird beim Start über die gesamte Breite erzeugt.

Spielstände mit 6.000 × 6.144, 6.000 × 4.500, 6.000 × 3.000
oder 4.000 × 2.000 Pixeln behalten ihr bisheriges Gelände. Beim Laden
entstehen im zusätzlichen Bereich trockene Höhlen und neue Rohstoffadern.
Die alte Bodenschicht aus Stein kannst du mit der Spitzhacke durchbrechen.
Die größere Karte wird beim nächsten Speichern gesichert.

### Speicher nach Erkundung und Weltwechseln prüfen

Der Materialcache hält maximal 768 entpackte Blöcke mit je 16 KiB
(12 MiB reine Pixeldaten). Beim Weiterziehen baut das Spiel den Bestand
außerhalb des Kamerabereichs schrittweise auf höchstens 32 Gelände- und
8 Wasserblöcke ab. Geändertes Gelände und Wasser bleiben komprimiert
erhalten. Die Minikarte speichert das fertige Bild und fragt geänderte
Zellen direkt ab.

Mit Godot 4.8 im Projektordner laufen die Speichertests so

```sh
godot --headless --path . --script tests/cache.gd
godot --headless --path . res://tests/memory.tscn
```

Der erste Test verschiebt das Sichtfenster über 1.500 Blöcke. Der zweite
stellt denselben Weltzustand viermal im Speicher wieder her und reist
zweimal zum Mond und zurück. Er vergleicht jeweils dieselbe Welt nach
drei Frames und prüft Node-Zahl, verwaiste Nodes und Godots statischen
Speicherverbrauch (4 MiB Toleranz). Das komprimierte Archiv der jeweils
anderen Welt bleibt für die Rückreise erhalten.

### Unterwelt

Neue Heimatwelten haben acht Gebiete von je 6.000 × 6.144 Pixeln.
In jedem Gebiet entstehen 36 große Höhlen, drei von jedem der zwölf Typen.
Die zweite Tiefenreihe beginnt 6.144 Pixel unter der ersten. Ältere Spielstände
behalten ihre bisherigen Höhlen und Erzadern.
Die Höhenangaben beziehen sich auf die Oberkante der Karte.

| Höhe (ca.) | Entdeckungen |
|---|---|
| 1.100–1.350 | In verschütteten Minen markiert eine goldene Schriftrolle eine Schatzkarte. Grabe sie aus, um zwölf Sekunden lang eine Wegbeschreibung zu sehen. Unter den Dinosaurierknochen liegen seltene Fossilien. |
| 1.840 | Pilzwälder und Dschungel mit Wasserfällen |
| 2.680 | Kristallhöhlen mit Diamanten und gefrorene Seen mit längerem Bremsweg |
| 3.570 | Eine goldene Druckplatte öffnet die Ruinen. In Gifthöhlen sammelt sich schädliches Gas am Boden. |
| 4.810 | Unterirdische Ozeane und Energiekammern mit Lithium und Sternkristallen |
| 5.610 | Magmakammern und dunkle Abgründe mit schmalen Steinbrücken |

Die tieferen Schichten werden härter. Granit und vulkanisches Gestein
verwenden beim Abbau die vorhandene Steinressource.

### Spielstart

Mit **Neues Spiel** startest du in jedem Spielmodus auf der **Mischwelt**.
Wähle den Spielmodus und bei Bedarf einen Seed. Über den Weltraumbahnhof
kannst du später alle zehn Reiseziele besuchen und zur Heimat zurückkehren.
Über **Laden** lassen sich auch ältere Spielstände der fünf früheren Startwelten öffnen.

Lass das **Seed-Feld** leer, um eine zufällige Karte zu erzeugen. Eine Zahl
von 0 bis 2147483647 erzeugt mit demselben Welttyp und derselben Spielversion
die gleiche Startkarte mit denselben Rohstoffen, Bäumen und Gewässern.
Im Pausenmenü (**Esc**) stehen Welttyp und Seed. Der Seed wird mitgespeichert.
Ältere Spielstände ohne Seed behalten ihre bisherigen Bauwerke und ihr Gelände.

Über **Esc → Hauptmenü** kannst du
zur Auswahl zurückkehren. Speichere vorher manuell, wenn du den Fortschritt
behalten möchtest. Spielstände ohne Welttyp werden als Mischwelt geladen.

## LAN-Spiel für zwei Personen

Zwei PCs mit derselben Spielversion im vertrauten lokalen Netzwerk verwenden.
Die Verbindung läuft über UDP-Port 28741 ohne Passwort und Verschlüsselung.
Keine Portweiterleitung ins Internet einrichten.

1. **Host** öffnet die gewünschte Welt und wählt **Esc → LAN-Spiel → Diese Welt freigeben**.
   Die eigene IPv4-Adresse steht im LAN-Menü. Bei mehreren Adressen die des gemeinsamen Netzes verwenden.
2. **Gast** startet das Spiel, öffnet **Esc → LAN-Spiel**, trägt die IPv4-Adresse des Hosts ein
   und klickt auf **Beitreten**. Die lokale Welt des Gasts pausiert.
3. Beide spielen mit eigener Kamera und eigenen Lebenspunkten. Die türkise Figur mit
   Pfeil ist der Gast. **A/D** bewegt, **Leertaste** springt, **W/S** schwimmt.
   **1/2/3** wählen Schaufel, Spitzhacke und Axt. Linke Maustaste zum Arbeiten halten.
   Die lokal eingestellte Tastenbelegung gilt auch beim Gast.
4. Beide sammeln beim Darüberlaufen für das Inventar des Hosts. Abbaufortschritt
   zählt gemeinsam. Beide bauen mit **B**. Der Gast wechselt mit dem Mausrad den Plan,
   platziert ihn mit Linksklick und beendet den Baumodus mit Rechtsklick oder **B**.
   Der Host verwaltet Inventar, Lager, Fahrzeuge und Produktion.
   Seine Pause stoppt die Welt für beide. Der Gast öffnet mit **Esc** nur sein LAN-Menü.
5. **Verbindung beenden** bringt den Gast zur vorherigen lokalen Welt zurück.
   Der Host kann weiterspielen oder im LAN-Menü die Freigabe beenden.
   Nur der Host speichert die gemeinsame Welt. Die zweite Spielfigur ist temporär.
   Vor dem Laden eines anderen Spielstands die Freigabe beenden.

## Licht und Atmosphäre

Mit **T** stellst du auf festem, trockenem Boden für ein Holz eine Fackel
an deinen Füßen auf. Das Holz kommt aus Inventar oder Lager. Erneutes **T**
in der Nähe entfernt die Fackel ohne Rückerstattung. Bis zu 96 Fackeln
bleiben im Spielstand erhalten. Wasser bis zur Flamme unterdrückt das Licht.
Im LAN setzt der Host Fackeln. Im Lager bleibt **T** für Ziegel belegt.

Unter Tage folgt der Lichtkegel der Blickrichtung und beim Abbau dem Werkzeug.
Die Lampen der Stollenverkleidungen leuchten automatisch. Schmelzöfen und
Schmieden erzeugen im Betrieb Funken, Rauch und warmes Licht.
Wind, Regen, Schneetreiben und Donner laufen über **Effekte** im Audiomenü.
In Gebäuden werden sie leiser, unter Tage blenden sie aus.

## Jahreszeiten und Naturereignisse

Die Welt startet im Frühling. Nach jeweils acht Spielminuten wechseln sich
Frühling, Sommer, Herbst und Winter ab. Im Herbst verfärben sich Laubbäume.
Im Winter kann auch auf Wiesen und im Mischwald Schnee liegen und ruhendes
Oberflächenwasser gefrieren. Bei Wärme wird die neue Schneedecke wieder
zu Wasser. Das ursprüngliche Schneegelände bleibt bestehen.

Gefällte und verbrannte Bäume hinterlassen eine Stelle für Nachwuchs.
Nach 90 bis 150 Sekunden kann dort ein Setzling wachsen, wenn Boden und
Platz passen. Bäume säen sich auch in der Umgebung aus. Im Winter ruht die Aussaat.

Nach fünf Sekunden Vorwarnung drohen an der Oberfläche örtlicher Starkregen
oder Schneestürme. Unter Tage können Erdbeben ungestützte Decken lockern.
Beim Graben ab Kartenhöhe 800 sind breite, ungestützte Hohlräume auch ohne
Beben gefährdet. Gelber Staub und ein Countdown markieren die Bruchstelle.
Du hast sieben Sekunden, um mit **B → Transport → Stollenverkleidung**
abzustützen oder auszuweichen. Schienen allein schützen nicht.
Beim Einsturz rieselt loses Material herunter und kann den Gang verschütten.

Etwa jede fünfte Schatzkammer ist eine Ruine mit türkisfarbenen Runen.
Berge ihr Relikt mit **E** und leerer Hand für einmalig 25 zusätzliche Münzen.

## Welt und Natur · Option E

Eine neue Welt beginnt um 08:00 Uhr. Ein Spieltag dauert acht Minuten.
Bei genügend Platz zeigt die obere Leiste Uhrzeit, Jahreszeit, Biom, Wetter und Temperatur.
Im Pausenmenü steht die Zeit still. Nach 150 Sekunden beginnt die erste
Regenphase. Regen dauert 22 bis 38 Sekunden und geht mit 20 % Wahrscheinlichkeit
in ein 12 bis 21 Sekunden langes Gewitter über. Danach bleibt es jeweils
140 bis 240 Sekunden trocken. Regen und Starkregen erzeugen zusammen höchstens
96 gleichzeitig markierte Regenwasserpixel. Bei trockenem, sonnigem Wetter verdunstet
ruhendes Regenwasser an der Oberfläche über dem Gefrierpunkt.
Gewitter erhellen kurz die Landschaft. Bei Regen bewegen sich
Stämme und Kronen im Wind, bei Gewitter schwingen sie stärker. Böen treiben die Blätter mit. Tropfen erzeugen
Spritzer und kleine Wellen auf offenen Wasserflächen.
In den Schneebergen fällt auch auf gemischten Karten Schnee. Bei Gewitter
entsteht dort ein Schneesturm. Wolken ziehen im Wind schneller. Sonne und
Mond zeichnen Lichtreflexe auf das Wasser. Tagsüber ziehen kleine Schwärme
über die Landschaft, einzelne Singvögel landen in den Baumkronen.

Mit F6 in [weather_preview.tscn](tests/weather_preview.tscn) erzeugst du
fünf Vorschauen für Wald, Sonnenuntergang, Mondlicht, Gewitter und Schnee
im Ordner `build`.

| Gebiet von West nach Ost | Besonderheiten |
| --- | --- |
| Wiesen ab x = 0 | Startgebiet, Blumen und Schmetterlinge |
| Mischwald ab x = 1000 | Dunkler Boden, mehr Bewuchs und dichter Baumbestand |
| Dünen ab x = 2200 | Sandfarbene Hügel und Kakteen |
| Schneeberge ab x = 3040 | Steile Hänge, schneebedeckte Fichten und helle Gipfel |
| Östlicher Wald ab x = 4250 | Dichte Baumgruppen am Gebirgsrand |
| Wiesen ab x = 5160 | Sanfte Hügel bis zur östlichen Grenze |

Die Bodenfarben verwenden weiterhin die vorhandenen Materialtypen.
Blumen, Kakteen, Vögel und Schmetterlinge sind dekorativ.
In fünf Tiefenbereichen verlaufen je sechs verzweigte Stollen mit Kammern.
Die beiden tiefsten Ebenen liegen ungefähr bei y = 3220 und y = 3960.
Stein und Erz können den Weg versperren. Um y = 1150 gibt es Öl,
um y = 2860 und 4180 Lava. Öl steigt in Wasser auf. Lava fließt langsamer,
verursacht bei Kontakt 30 Schaden und erstarrt an Wasser zu Stein.
Die Pumpe fördert Wasser, Lava oder Öl. Bewässern ist nur mit Wasser möglich.

Sand rieselt beim Untergraben nach unten und kann seitlich abrutschen.
In den Schneebergen gefriert ruhendes Oberflächenwasser bei Minusgraden.
Bei Plusgraden taut die Eisdecke wieder auf. Die Spitzhacke zerkleinert Eis
zu Schnee. Lava schmilzt Schnee und Eis. Bei direktem Kontakt mit dem
Schmelzwasser erstarrt die Lava zu Stein.

Lava am Stamm entzündet Bäume. Wasser am Stamm oder Regen löscht das Feuer.
Ein vollständig verbrannter Baum liefert kein Holz.

Spielstände speichern Wetter, Tageszeit, brennende Bäume und Flüssigkeiten.
Beim Laden älterer Welten bleiben die Geländeformen erhalten.
Neue Höhlen und Flüssigkeitsvorkommen entstehen nur beim Weltstart
in einer frisch generierten Welt.

## Bedienung · Option D

- **0** blendet die runde Minimap unten links ein oder aus. Weiß markiert deine Figur, Türkis
  den Partner, Gold die Gebäude. Der Rahmen zeigt den Kameraausschnitt.
- **Bild ↑ / Bild ↓** oder **+ / −** vergrößern und verkleinern die Ansicht.
  **Pos1** stellt den Standardzoom von 1,5 wieder her. Das **Mausrad** zoomt
  stufenlos zwischen 0,5 und 4,0.
- **4** wählt den Hammer. Außerhalb der Bauvorschau auf ein nahes Gebäude,
  einen Mast oder eine Transportanlage zeigen und **X für 1,5 Sekunden**
  halten. Loslassen oder Wegzeigen bricht den Abriss ab. Lagerbestände,
  fertige Waren und ein Teil der Baumaterialien fallen als Gegenstände
  heraus. Angeschlossene Kabel werden entfernt. Laufende Produktion und
  besetzte Gebäude verhindern den Abriss. Mobile Geräte wie die Batterie
  mit leerer Hand über **E** oder im Gerätemenü einpacken.

- Im Baumenü kannst du nach Gebäuden und Materialien suchen, nach Produktion,
  Energie oder Transport filtern und mit **Baubar** nur finanzierbare Pläne anzeigen.
- **B** oder **Inventar → Bauen** öffnet die Baupläne. Die Simulation pausiert
  bis zur Auswahl. Jeder Bauplan zeigt Bestand und Bedarf pro Zutat. Grüne
  Mengen reichen aus, gelbe zeigen einen Mangel an. Fahre mit der Maus über
  einen Plan, um die genaue Fehlmenge zu sehen. Bei gesperrten Plänen stehen
  Forschungsstufe und Name unten auf der Karte. Freigeschaltete Pläne lassen
  sich auch bei Materialmangel zur Vorschau auswählen.
- **Esc** schließt zuerst die aktuelle Ansicht oder den Baumodus.
  Im freien Spiel öffnet es die Pause, ebenso wie **F1** und **Menü**.
- Unter **Tastenbelegung** eine Aktion anklicken und eine Taste drücken.
  Belegte Tasten tauschen ihre Funktionen, auch für zugehörige Lagerkürzel.
  **Esc** bricht die Eingabe ab. Die Belegung liegt separat vom Spielstand
  in `user://steuerung.cfg`. Die Anleitung nennt die Standardtasten.
- **W** am Gebäude öffnet die Bedienung. In Produktionsgebäuden
  einen Auftrag anklicken und nach Fertigstellung die Ware abholen.
  Im Lager verschiebt jeder Klick ein Stück zwischen den Spalten.

## Werkzeuge

- **Leertaste** oder **↑** auf dem Touchscreen springt. Im Fallen kannst
  du einmal erneut springen, auch wenn du einfach über eine Kante gelaufen
  bist. Drücke dafür die Taste erneut. Die Landung gibt den Sprung wieder frei.
- **W** wählt das nächstgelegene erreichbare Gebäude, Gerät oder Gegenüber.
- Beim Laufen steigst du automatisch über bis zu acht Pixel hohe Stufen, sofern über dir Platz ist.
- **Umschalt + linke Maustaste** gräbt mit Schaufel oder Spitzhacke im Radius von drei Pixeln.
  Der Kreis zeigt die Abbaufläche. Beim normalen Tunnelbau zeigt ein Rechteck den Schnitt.
- **Umschalt + Mausrad** wechselt zwischen allen sechs Werkzeugen. Im Baumodus
  wechselt es stattdessen den Gebäudetyp.
- Beim Fällen bleiben drei Holzstücke und ein Setzling zurück.
  Wähle den Setzling mit **Tab** im Inventar aus.
  Ein grüner Umriss zeigt einen freien Pflanzplatz auf Erde oder Gras.
  **Rechtsklick** pflanzt genau einen Setzling.
- Neue Welten enthalten 528 Steinvorkommen, je 48 Adern Eisenerz und Kohle,
  24 Kupferadern und je 54 Vorkommen Gold, Silber und Schwefel.
  Adern variieren in Breite, Neigung, Krümmung und Verzweigung. Kupfer kann
  direkt an Eisen grenzen. In der Tiefe treffen Gold, Silber und Schwefel
  aufeinander. Die Spitzhacke
  liefert pro 100 Pixel ein Stück. Im Lager sind die Tasten **6**, **7** und **8**
  für diese Rohstoffe belegt. Auch Loren und Boote können sie transportieren.
  In den ersten 600 Pixeln unter der Geländeoberfläche liegen nur Stein und
  Kohle. Eisen und Kupfer findest du zwischen 600 und 1.250 Pixeln Tiefe.
  Ab 1.400 Pixeln kommen Silber, Gold und Schwefel vor. Stein gibt es in
  allen Schichten. Im Wilden Westen führen die Mineneingänge zu Kohle,
  während die zwölf zusätzlichen Goldadern tief liegen.
  Im Lager holst du Eisenerz mit **I**
  und Setzlinge mit **U** ab. Bestehende Spielstände behalten ihr Gelände.
- **1** Schaufel, **2** Spitzhacke, **3** Axt. Linke Maustaste halten
  und auf die Abbaustelle zeigen. Im Stand arbeitest du punktgenau.
  Mit **A/D** in Zielrichtung entsteht ein begehbarer Tunnel. Ziele
  schräg nach oben, um Stufen stehen zu lassen.
- In neuen Welten liegen Sand in den Dünen und Schnee in den Schneebergen.
  Mit der Schaufel ergeben je 300 Pixel ein Stück Sand oder Schnee.
- 300 Pixel Erde oder Gras ergeben einen Erdklumpen. Mit der Schaufel
  oder ausgewählter Erde die rechte Maustaste halten und am Rand eines
  Lochs entlangziehen. Die Erde schliesst an festen Boden an.
  Pro Klumpen lassen sich 300 Pixel platzieren. Reste bleiben erhalten.

## Freileitungen

Lange horizontale Leitungen erhalten automatisch hölzerne Zwischenmasten,
wenn der Boden in Reichweite ist. Sie dienen als sichtbare Stützen.
Für zusätzliche Anschlüsse kannst du weiterhin Strommasten bauen.

## Fahrzeuge und Transport

**B** drücken, einen Plan anklicken und mit Linksklick platzieren.
Das Material kommt aus deinem Inventar und den Lagern. Die Unterkante der Vorschau
bestimmt die Höhe, auch über einem Schacht oder im Wasser.

- **Tunnelbau** – Zeige im freigelegten Raum auf den Boden oder knapp darüber.
  Das Gebäude braucht über die gesamte Breite einen ebenen Boden und genug
  Platz bis zur Decke. Die Oberfläche bleibt dabei unverändert.
- **Aufzug** – Geh an den bereits gegrabenen Schacht. Die freie Plattform
  kommt auf deine Höhe und fährt nach dem Verlassen wieder nach oben.
  Stelle eine Lore mittig auf die Plattform. Mit **W** übernimmst du die
  Steuerung. Halte **↑** oder **↓** für die manuelle Fahrt. Zweimal kurz
  drücken startet die Dauerfahrt bis zum Anschlag oder Hindernis.
  Eine der beiden Pfeiltasten stoppt die Fahrt. **W** gibt den Aufzug frei.

- Unter **B → Transport** findest du **Stollenverkleidung** (2 Bretter und
  1 Kohle) und **Loren-Schiene** (1 Brett und 1 Eisenbarren). Beide sind
  48 Pixel breit und können übereinander liegen. Die Vorschau rastet an
  angrenzenden Abschnitten ein. Linksklick baut weitere Abschnitte,
  **Esc** beendet den Bau. Zum Abreißen mit dem Hammer **X** halten.
  Ziele auf die Schiene am Boden oder auf die Verkleidung darüber.
- **F** öffnet direkt an der Lore oder am Boot die Fracht. Klicke links zum
  Einladen oder rechts zum Entladen. **Umschalt + Klick** oder **Alles**
  verschiebt alle Stapel der angeklickten Ware, soweit Platz ist.
  **F** und **Esc** schließen das Menü.
- Handlore, Motorlore und Dampflok fassen 150, 300 und 900 Einheiten.
  Beim Bauen und in Werkstätten und Fabriken zählt ihre Fracht im Umkreis
  von 96 Pixeln um den Bauplatz oder Betrieb. Manuell werden zuerst das
  Inventar, dann nahe Loren und zuletzt Lager geleert.
- Im Frachtmenü schaltest du **Bremse** und **Licht** ein oder aus.
  Zum Fahren die Bremse lösen und mit **L** einsteigen. Das Licht benötigt
  keinen Brennstoff. Unter **Filter** wählst du pro Fahrzeug, welche losen
  Waren es im Automatikbetrieb einsammelt. **Ins Lager** entlädt einmalig
  im Umkreis von 48 Pixeln, auch bei abgeschalteter Automatik.
- Fossilien kommen selten beim Graben in der Tiefe zum Vorschein. Berge sie
  mit leerer Hand über **E**. **Tab → Funde** zeigt Namen und geschätztes Alter.
- Auf Schienen kannst du auch die Handlore mit **L** besteigen. Mit **A/D**
  fährst du über das Gleis. Schienen tragen beide Lorentypen über Lücken.
- **Elektroaufzug** per Kabel mit Strom versorgen (15 Leistungseinheiten).
  Auf der Plattform oder am oberen Antrieb mit **W** auswählen, dann **↑/↓**
  zum Fahren halten. Beim Absenken gräbt die Plattform durch Erde und Gras.
  Stein, Erze und Mauerwerk stoppen sie. Erneut **W** beendet die Bedienung.
- **Strommast** im Baumenü für zwei Bretter und einen Eisenbarren bauen.
  Den Anschluss oben am Mast mit den Leitungen beider Seiten verbinden.
  Jeder Kabelabschnitt darf bis zu 300 Pixel lang sein.
- **Seilwinde** über einer abgestellten Lore anbringen. Am Antrieb mit
  **↓** den Haken zur Lore ablassen und mit **↑** hochziehen. Zum Lösen
  die Lore mit **L** greifen.
- **Förderband** direkt auf den Boden setzen. Lose Waren laufen nach
  rechts. **J** kehrt das nächstgelegene Band um. Weitere Segmente rasten
  im Abstand von 48 Pixeln ein. **Esc** beendet den Serienbau.
- **Sortierband** und **Lorenbelader** findest du unter **B → Transport**.
  Direkt am Modul wählst du mit **U** die nächste Frachtart, mit **Umschalt+U**
  die vorherige. Andere Waren fahren weiter. Bei „Alle“ erfasst das Modul
  jede Ware, die eine Lore transportieren kann.
- Das Sortierband legt passende Stapel im nächsten Lager mit Platz ab
  (maximal 96 Pixel). Der Belader füllt eine Lore auf der Ausgabeseite.
  Stelle sie unter den Ausleger und schließe das Frachtmenü. Bei vollem
  Ziel bleibt der Rest auf dem Band. Am Ladeplatz pausiert die eigene
  Automatik der Lore. Boote werden vom Belader ignoriert.
- **Beispiel für Kupfer**. Sortierband auf Kupfer stellen, Kohle ins Lager
  legen und am angeschlossenen Schmelzofen mit **M** Kupferbarren wählen.
  Den Lorenbelader höchstens 96 Pixel vom Lager entfernt auf Kupferbarren
  stellen. Mit einem konkreten Filter holt er zusätzlich bis zu zwei Stück
  pro Sekunde direkt aus dem Lager. Bei „Alle“ nimmt er nur lose Bandware.
- **Motorlore** an Land oder **Boot** auf dem Wasser mit **L** betreten
  und verlassen. **A/D** steuert die Fahrt. Beide fassen 15 Waren.
- **M** schaltet die Automatik der nächsten Lore oder des Boots um.
  Außerhalb des Lagerbereichs nimmt das Fahrzeug lose Waren im Umkreis
  von 26 Pixeln auf. Innerhalb von 48 Pixeln entladen Loren und Dampfloks
  alle passenden Waren. Erde, Sand und Stein gehen bevorzugt ins Schüttgutlager.
  Der Rest geht in normale Lager oder bleibt bei Platzmangel an Bord.
  Boote entladen vier Stück pro Sekunde. Manuell mit **P** einladen,
  mit **Ä** die Ware wählen und mit **Ö** entladen.

## Gebäude und Inventar

- Die Auswahl eines Plans öffnet den Baumodus und legt den Gegenstand aus der Hand zurück
  ins Inventar. Die Vorschau zeigt **Bestand / Bedarf**. Bei „Brett 3/4“
  fehlt ein Brett. Zuerst werden die Materialien aus deinem Inventar
  verbraucht, dann aus den Lagern in der Nähe des Bauplatzes.
  Die gelbe Linie zeigt die Fundamenthöhe.
  Orange markiert den Abtrag, Grün die Aufschüttung. Mit **Rechtsklick**
  ebnest du den Bauplatz auch ohne Baumaterial ein. Kleine Unebenheiten
  gleicht das Spiel beim Bauen mit **Linksklick** direkt aus.
  Bei steilen Hängen oder Hohlräumen zuerst mit der Schaufel nacharbeiten.
- Vor einem Gebäude **W** drücken oder auf den Hinweis tippen. Das Menü zeigt
  die verfügbaren Aktionen und Tasten. **Esc** verlässt das Gebäude.
  Die Welt und die Produktion laufen währenddessen weiter.
- Beim Darüberlaufen sammelst du Gegenstände automatisch ein.
  **Tab** oder die Inventartaste unten rechts zeigt 20 Plätze mit
  je maximal 47 gleichen Gegenständen. Klicke einen Stapel an, um ihn
  auszuwählen. **E** legt ein Stück ab, **Q** wirft es zum Mauszeiger.
  Eine Werkzeugtaste legt den Stapel zurück ins Inventar.
- Im Lager stehen links deine Waren und rechts die Lagerbestände.
  Ein Klick auf eine Zeile verschiebt ein Stück auf die andere Seite.
  **F** lagert die Handware oder das erste verfügbare Stück ein.
- **G** öffnet das Gegenstandsmenü für Batterie, Wasserpumpe und Metalleimer.
  Alternativ im Inventar (**Tab**) auf **Geräte** klicken. Die Rezepte
  zeigen den Gesamtbestand und den Bedarf. Klicke auf ein verfügbares
  Rezept, um das Gerät herzustellen und direkt in die Hand zu nehmen.
  Für einen Metalleimer brauchst du zwei Eisenbarren. Ziele mit der Maus
  auf Wasser oder Lava in Reichweite (48 Pixel) und drücke **E**, um 16
  zusammenhängende Pixel zu schöpfen. Ziele zum Ausgießen auf freien Platz
  und drücke erneut **E**. **Q** wirft den Eimer mitsamt Inhalt.
  Wähle eine Batterie oder Pumpe mit **Tab** und stelle sie mit **E** an deinen Füßen auf.
  Mit leerer Hand packst du das Gerät direkt mit **E** wieder ein. Alternativ
  öffnet **W** die Bedienung und **E** packt das Gerät dort ein. Jede Batterie
  belegt einen eigenen Platz und behält ihre Ladung.
  Nach dem Aufstellen müssen Kabel und Schläuche neu angeschlossen werden.
- Vor dem Kohlekraftwerk legt **F** jeweils eine Kohle aus dem Inventar nach.
  **W** zeigt Leistung, Vorrat und Restbrennzeit. Beim Generator funktioniert
  das mit Treibstoff. Steht dort eine Lore, öffnet **Umschalt + F** die Fracht.
- **W** öffnet das Pumpenmenü. Die aktive Flüssigkeit steht oben.
  Klicke auf Wasser, Lava oder Öl oder wechsle mit **U**.
  Ziehe draußen den markierten Einlass oder Auslass mit gedrückter
  linker Maustaste und lasse am Ziel los.
- Alternativ im Pumpenmenü **F2** für den Einlass oder **F3** für den Auslass wählen.
  Grün zeigt ein gültiges Leitungsziel. Klicken oder tippen setzt den Punkt.
  **Esc** oder Rechtsklick bricht ab. **F10** schaltet die Pumpe um.
  Beide Schläuche reichen je 400 Pixel weit. Verbinde die Pumpe per
  Kabel mit einer Stromquelle. Mit **F4** wechselst du den Modus.
  - **Umpumpen** benötigt 40 E. Mit **U** zwischen Wasser, Lava und Öl
	wechseln. Der Einlass kann in einem Vorkommen oder an einem Tank liegen.
	Am Auslass landet die Flüssigkeit im Gelände oder in einem passenden Tank.
  - **Bewässern** benötigt 15 E. Setze den Auslass über junge Bäume.
	Innerhalb von 65 Pixeln teilen sie sich das Wasser. Ein einzelner
	Setzling wächst bei voller Versorgung viermal so schnell. Ohne
	junge Bäume im Kreis pausiert die Pumpe automatisch.

## Tanks und Rohrleitungen

Unter **B → Flüssigkeiten** gibt es Wasser-, Lava- und Öltanks mit jeweils
2.400 Pixeln Fassungsvermögen und den Rohrverteiler. Tank und Verteiler
brauchen keinen Strom. Für den Transport sorgt die elektrische Pumpe.

1. An der Pumpe **W**, dann **U** für die gewünschte Flüssigkeit drücken.
2. Mit **F2** die Quelle anklicken, mit **F3** den goldenen Anschluss am
   Zieltank. **F10** startet oder stoppt die Förderung.
3. Für mehrere Tanks den Pumpenauslass mit einem Verteiler verbinden.
   Am Verteiler mit **W** öffnen, **F2** und **F3** mit Tanks oder weiteren
   Verteilern verbinden. Pro Rohr sind 400 Pixel möglich. **U** und **I**
   schalten die beiden Zweige einzeln, **F4** trennt beide Rohre.
4. Zum Entleeren den Tank oder Verteiler als Pumpeneinlass wählen.
   Im Tankmenü schaltet **U** das Ventil. Mit einem passenden Metalleimer
   in der Hand überträgt **E** jeweils 16 Pixel Wasser oder Lava.
   Vor dem Abriss muss der Tank leer sein.

## Erste Produktion

1. Öffne mit **B** die Kategorie **Energie**. Ein Windrad kostet **5 Holz und 3 Stein**.
   Wähle das Kabelwerkzeug und klicke nacheinander auf die Anschlüsse am Windrad und an der Werkstatt.
   Gehe für jeden Klick dicht an den jeweiligen Anschluss heran. Die direkte Verbindung reicht bis 300 Pixel.
2. Betritt die Werkstatt mit **W**. **U** macht aus 1 Holz 2 Bretter, **I** aus 2 Erde 2 Ziegel und
   **O** aus 2 Gold einen Goldbarren. **F6** baut aus 4 Brettern und 2 Stein eine Lore.
3. Baue den Schmelzofen aus 4 Stein und 5 Ziegeln. **U** schmilzt 2 Eisenerz und 1 Kohle
   zu einem Eisenbarren. Hole ihn mit **J** ab. Das Sägewerk liefert 4 Bretter pro Holz.
4. Erforsche Handwerk. Baue die Schmiede mit 4 Ziegeln, 3 Brettern und 2 Eisenbarren.
   Ab Metallurgie stellt sie Bauteile und Zahnräder als getrennte Waren her.

Das Windrad liefert je nach Wind 0 bis 100 E. Die Werkstatt benötigt während der Arbeit
20 E für Bretter, 30 E für Ziegel, 50 E für Goldbarren und 60 E für eine Lore.
Schmelzofen, Sägewerk und Schmiede brauchen je nach Rezept 25 bis 55 E.
Bei Windstille kannst du in diesen Betrieben von Hand weiterarbeiten.

## Werkstattausgabe

Bretter, Ziegel und Goldbarren kommen nach der Herstellung automatisch
ins Spielerinventar. Die Auswahl in der Hand bleibt erhalten. Bei Platzmangel
oder während der Wiederbelebung bleiben die übrigen Waren in der Werkstatt.
Dort kannst du sie mit **J**, **N** oder **M** abholen. Eine fertige Lore
steht neben der Werkstatt.

## Musik

An der Oberfläche wechseln sich Morgental und Abendwiese ab. Unter Tage
spielt Kristallgrotte. Die
Musiklautstärke im **F1**-Menü gilt für alle drei Stücke.

## Produktionsketten und Strom

Im Sägewerk bewegt sich der Stamm zur Kreissäge, im Schmelzofen fließt
glühendes Metall und in der Schmiede schlägt der Hammer auf den Amboss.
Die Kontrollleuchte ist grün bei laufender Arbeit, gelb bei einer Pause
und grau im Leerlauf. Das gilt auch für den Handbetrieb.

Mit **B** und dem Mausrad wählst du den Bauplan. Verbinde die Betriebe
per Kabel mit einem Stromerzeuger. Werkstätten und Fabriken nutzen zuerst
Zutaten aus deinem Inventar, dann aus den nächstgelegenen Lagern.
Mit **F** legst du im Kraftwerk Kohle aus dem Inventar nach.
Starte im Betrieb mit **U** oder **I**. Ohne Strom läuft der Auftrag nur weiter, solange du im Betrieb bleibst.
In der Schmiede stellt **U** ein Werkzeug (Hammer) her und **I** ein Bauteil
für Maschinen. Beide kommen direkt ins Inventar. Bei Platzmangel oder für
ältere Aufträge holst du Werkzeuge mit **J** und Bauteile mit **N** ab.
Im Schmelzofen und Sägewerk holst du das erste Produkt mit **J** und das zweite mit **N** ab.

Die weiteren Ofenprodukte holst du mit **P** (Kupfer), **V** (Silber)
und **C** (Gold) ab. Mit **M** wechselst du in jedem Betrieb durch alle
Rezepte und zurück zum Handbetrieb. Die Automatik verwendet
Lagerbestände und Fracht naher Loren und lagert fertige Waren ein. Bei Platz- oder Materialmangel
wartet sie und versucht es erneut. Laufende Aufträge werden abgeschlossen.

### Lager, Arbeitsaufträge und Ausbau

- Im Lager zeigt **Hier / Gesamt** je Ware den örtlichen Bestand und die Summe
  aller Lager. Entnehmen kannst du nur vor Ort. Für die Produktion zählen alle Lager.
- **F4** im Lager wechselt zwischen Pause, Holzfällen, Bergbau und Transport.
  Jedes Lager stellt einen Helfer. Er folgt begehbarem Boden bis etwa 260 Pixel
  nach links oder rechts. Er überquert keine Schächte und baut keine Wege.
  Holzfäller fällen ausgewachsene Bäume und holen loses Holz. Bergleute suchen
  seitliche Fels- und Erzflächen und hinterlassen pro 100 Materialpixel eine Ware.
  Transporthelfer holen lose, lorentaugliche Ware stückweise ins Lager.
  Volle Lager pausieren die Arbeit. Beim Laden startet der Helfer am Lager.
- **F2** im Lager oder in einer Fabrik bezahlt den Ausbau aus Inventar und Lagern.
  Stufe 2 kostet 2 Bretter und 2 Stein, Stufe 3 kostet 4 Bretter und 2 Eisenbarren.
  Lager bieten 100, 250 oder 500 Plätze. Fabriken arbeiten ab dem nächsten Auftrag
  mit 100 %, 125 % oder 150 % der Grundgeschwindigkeit.
- **Umschalt + Klick** auf eine Ware im Lager überträgt alle Stapel dieser Ware
  bis zur Platzgrenze. Links wird eingelagert, rechts entnommen. Der Schalter
  **Alles** aktiviert diese Funktion bis zum Verlassen des Lagers.
- Das **Schüttgutlager** unter Produktion kostet 6 Holz und 4 Stein und bietet
  1.000 gemeinsame Plätze für Erde, Sand und Stein. **F** lagert alle drei
  Waren bis zur Kapazitätsgrenze ein. **F4** schaltet den Transportdienst um.
- Unter **Inventar → Filter** lässt sich die automatische Aufnahme pro Ware
  abschalten. Manuelles Aufheben bleibt möglich. Die Auswahl wird mitgespeichert.
- **U** am normalen Förderband wählt eine Lagerausgabe, **Umschalt + U**
  blättert zurück. Das freie Band holt jeweils ein Stück aus dem nächsten
  passenden Lager im Umkreis von 96 Pixeln. „Aus“ behält den normalen
  Bandbetrieb bei. **J** kehrt die Richtung um.

### Produktionsketten

Stelle mit **F4** in je einem Schmelzofen, Sägewerk und einer Schmiede
dieselbe Kette ein. Alle drei brauchen Strom. **M** wechselt zurück zur
Einzelautomatik. Lege Holz, Eisenerz und Kohle in die Lager und halte Platz
für Zwischenprodukte frei.

- **Werkzeug** verbindet Eisenbarren und Bretter in der Schmiede.
- **Pumpe** verarbeitet zwei Eisenbarren zum Bauteil. Das Sägewerk wechselt
  selbst zwischen Brettern und der Montage aus zwei Brettern und einem Bauteil.
  Für die erste Pumpe reichen 4 Eisenerz, 2 Kohle und 1 Holz.

Ab drei fertigen Produkten im Lager pausieren neue Kettenaufträge, bis der
Bestand wieder sinkt. Laufende Aufträge werden fertiggestellt. Bei der
Einzelautomatik mit M brauchst du für parallele Brett- und Pumpenfertigung
zwei Sägewerke.

| Betrieb | Zutaten | Ergebnis | Leistung |
| --- | --- | --- | --- |
| Schmelzofen | 2 Eisenerz + 1 Kohle | 1 Eisenbarren | 45 E |
| Schmelzofen (I) | 1 Eisenbarren + 1 Kohle | 1 Metalleimer | 40 E |
| Schmelzofen (O) | 2 Kupfer + 1 Kohle | 1 Kupferbarren | 35 E |
| Schmelzofen (T) | 2 Silber + 1 Kohle | 1 Silberbarren | 45 E |
| Schmelzofen (Y) | 2 Gold + 1 Kohle | 1 Goldbarren | 40 E |
| Sägewerk (U) | 1 Holz | 4 Bretter | 25 E |
| Sägewerk (I) | 2 Bretter + 1 Bauteil | 1 Wasserpumpe | 40 E |
| Schmiede (U) | 1 Eisenbarren + 1 Brett | 1 Werkzeug | 35 E |
| Schmiede (I) | 2 Eisenbarren | 1 Bauteil | 40 E |

Lagere die fertigen Waren für den nächsten Schritt wieder ein.
**O**, **N** und **M** entnehmen Eisenbarren, Werkzeug und Bauteil im Lager.
Am beschädigten Windrad reparierst du mit **R** und freien Händen für
ein Werkzeug aus dem Lager. Das Fundament muss ausreichend gestützt sein.

Das Wasserkraftwerk benötigt zwei Bauteile. Baue es am linken Ufer,
sodass das Rad rechts ins Wasser reicht. Je nach Wasserstand liefert es
bis zu 80 E. Auch stehendes Wasser treibt das Rad an.

## Spielstände

**F1** pausiert das Spiel und öffnet das Menü. Wähle einen von fünf
Spielständen zum Speichern oder Laden. **Esc** schließt den Dialog oder
setzt das Spiel fort. **Strg+F11** und **Strg+F12** öffnen die Speicher-
und Ladefunktion für den zuletzt ausgewählten Platz.

Alle fünf Minuten laufender Spielzeit aktualisiert das Spiel einen
separaten automatischen Speicherstand. Du kannst ihn im Menü laden.
Beim Laden gehen ungesicherte Änderungen verloren.

Nach dem Start eines Speichervorgangs kannst du mit **Esc** weiterspielen.
Die Meldung bestätigt den Abschluss. Bis dahin bleiben Speichern und Laden
gesperrt. Beim regulären Beenden wartet das Spiel auf den Schreibvorgang.

Beim Überschreiben bleiben pro Platz die letzten drei Vorgängerversionen
erhalten, auch beim automatischen Spielstand. Wähle im Hauptmenü oder mit
**F1** den Eintrag **Backup 1** für die neueste Sicherung oder **Backup 2**
und **Backup 3** für ältere Versionen. Lade die gewünschte Sicherung und
speichere sie anschließend auf einem manuellen Platz. Die Sicherungen
selbst lassen sich nur laden. Sie liegen neben dem Spielstand mit den
Endungen `.bak1` bis `.bak3`. Erkennt das Spiel beim Überschreiben eine
beschädigte Datei, bewahrt es sie separat als `.damaged` auf.

Unter `user://saves/` liegen `slot_1.save` bis `slot_5.save` und `auto.save`.
Sie enthalten Gelände, Wasser, Spieler, Rohstoffe, Gegenstände, Bäume,
Loren, Gebäude, Produktion, Pumpenleitungen und Stromnetz. Die alten
Testdateien für einzelne Teile der Welt bleiben separat und können
im neuen Menü nicht geladen werden.

## Speichern und Laden testen

Öffne [save_roundtrip.tscn](tests/save_roundtrip.tscn) und starte die
Testszene mit **F6**. Alternativ nach dem Projektimport im Projektordner
`godot --headless res://tests/save_roundtrip.tscn` ausführen.
Der Test schreibt ausschließlich in `user://save_tests/`. Bei Erfolg
erscheint `PASS save_roundtrip` ohne Skriptfehler in der Ausgabe.

## Orientierung im Projekt

[world.tscn](world.tscn) und [world.gd](world.gd) bilden die Spielszene im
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
