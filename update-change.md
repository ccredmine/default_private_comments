---
title: "Default Private Comments – Voraussetzung: Basis-Plugin ccredmine_base"
version: "0.5.0"
---

# Redmine Default Private Comments

Das Plugin braucht ab dieser Version das Basis-Plugin `ccredmine_base`. Für Anwender ändert sich sonst nichts: Die Vorbelegung „Privater Kommentar“ funktioniert wie in 0.4.0. Die Einstellungen finden Administratoren weiterhin unter Administration → Plugins → Konfigurieren.

## Voraussetzung: Basis-Plugin
- Das Plugin braucht jetzt das Basis-Plugin `ccredmine_base` (Version 1.0.0 oder höher). Es muss vor diesem Plugin installiert sein (Verzeichnis `plugins/ccredmine_base`). Fehlt es oder ist es zu alt, startet Redmine nicht und meldet das fehlende Plugin (Fehler `PluginRequirementError`).
- Reihenfolge der Installation: erst das Basis-Plugin, dann dieses Plugin.
- Funktion, Einstellungen und Daten ändern sich dadurch nicht; es gibt keine Migration.
- Wird die Anbindung an die Basis zurückgenommen (Revert), entfällt die Voraussetzung.

## Frühere Änderungen (0.4.0)
Mit 0.4.0 gilt die Vorbelegung „Privater Kommentar“ auch bei REST-API, E-Mail-Import, Sammelbearbeitung und beim automatischen Schließen von Duplikaten. Außerdem wurden verlorene Beschriftungen anderer Kontrollkästchen, die verlorene Abwahl des Hakens nach einer Fehlermeldung und der Start neuer Projekte ohne Projektmodul bei projektbasierter Aktivierung korrigiert; neue Projekte erhalten das Projektmodul dann automatisch.

## Hinweis für Betreiber
Instanzen, bei denen `project_based` bereits eingeschaltet ist: Bestehende Projekte werden nicht verändert. Dort muss das Projektmodul „Default Private Comments“ unter Projekt → Einstellungen → Module selbst aktiviert werden; ohne Modul gilt in diesen Projekten keine Vorbelegung.
