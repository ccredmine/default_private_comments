---
title: "Default Private Comments – Neue Einstellung „Auch serverseitig vorbelegen“ (standardmäßig aus)"
version: "0.6.0"
---

# Redmine Default Private Comments

Neu in dieser Version: Die Einstellung „Auch serverseitig vorbelegen“. Sie ist standardmäßig ausgeschaltet. Ohne sie ändert sich für Anwender nichts gegenüber dem Stand vor 0.4.0: Der Haken „Privater Kommentar“ ist im Notizfeld der Ticketansicht vorangehakt, auf allen anderen Wegen bleibt eine Notiz öffentlich, wenn nichts anderes gewählt wird. Die Einstellung finden Administratoren unter Administration → Plugins → Konfigurieren.

## Neue Einstellung „Auch serverseitig vorbelegen“
- Standardmäßig aus. Auch Instanzen, die bereits eine gespeicherte Einstellung haben (Bestandsinstallationen), starten mit „aus“; es gibt keine Migration.
- Eingeschaltet gilt die Vorbelegung „Privater Kommentar“ zusätzlich auf diesen Wegen: REST-API, E-Mail-Import, Sammelbearbeitung ohne Angabe, Aufruf des Formulars ganz ohne den Wert „Privater Kommentar“ und Notizen an automatisch geschlossenen Duplikaten. Die Notiz wird privat, wenn der Autor das Recht „Kommentar als privat markieren“ im Projekt hat und nichts ausdrücklich mitgesendet wurde. Wer „privat“ ausdrücklich abwählt oder „öffentlich“ mitsendet, schreibt eine öffentliche Notiz.
- In der Sammelbearbeitung ist der Haken „Privater Kommentar“ dann vorangehakt, wenn die Vorbelegung in allen gewählten Projekten gilt.
- Die Einstellung gilt nur, solange „Plugin aktivieren“ angehakt ist (und bei projektbasierter Aktivierung nur in Projekten mit dem Modul „Default Private Comments“).
- Ausgeschaltet bleibt das Verhalten wie vor 0.4.0: Notizen über REST-API, E-Mail-Import, Sammelbearbeitung ohne Angabe und beim Schließen von Duplikaten bleiben öffentlich. Antworten per E-Mail auf einen privaten Kommentar werden weiterhin privat (das macht Redmine selbst).
- Achtung beim Einschalten: Andere Plugins sehen eine private Notiz als privat. Benachrichtigungen zu solchen Notizen gehen nur an Benutzer mit dem Recht „Private Kommentare sehen“; Plugins, die auf öffentliche Notizen angewiesen sind (z. B. zur Fristüberwachung oder für Benachrichtigungen an Kunden), reagieren dann nicht mehr auf diese Notizen. Vor dem Einschalten prüfen, ob solche Plugins im Einsatz sind.

## Voraussetzung: Basis-Plugin (seit 0.5.0)
- Das Plugin braucht das Basis-Plugin `ccredmine_base` (Version 1.0.0 oder höher). Es muss vor diesem Plugin installiert sein (Verzeichnis `plugins/ccredmine_base`). Fehlt es oder ist es zu alt, startet Redmine nicht und meldet das fehlende Plugin (Fehler `PluginRequirementError`).
- Reihenfolge der Installation: erst das Basis-Plugin, dann dieses Plugin.
- Funktion, Einstellungen und Daten ändern sich dadurch nicht; es gibt keine Migration.

## Frühere Änderungen (0.4.0)
Mit 0.4.0 war die Vorbelegung „Privater Kommentar“ immer auch serverseitig wirksam (REST-API, E-Mail-Import, Sammelbearbeitung und automatisch geschlossene Duplikate). Seit 0.6.0 gilt das nur noch mit der Einstellung „Auch serverseitig vorbelegen“ und ist standardmäßig aus. Bei Instanzen, die auf 0.4.0 oder 0.5.0 laufen, ändert sich beim Update daher das Verhalten dieser Wege: Dort bleiben Notizen öffentlich, bis die Einstellung eingeschaltet wird. Weiterhin gelten aus 0.4.0: verlorene Beschriftungen anderer Kontrollkästchen, die verlorene Abwahl des Hakens nach einer Fehlermeldung und der Start neuer Projekte ohne Projektmodul bei projektbasierter Aktivierung wurden korrigiert; neue Projekte erhalten das Projektmodul dann automatisch.

## Hinweis für Betreiber
- Instanzen, die auf 0.4.0 oder 0.5.0 laufen und die serverseitige Vorbelegung nutzen: nach dem Update „Auch serverseitig vorbelegen“ einschalten, sonst bleiben Notizen über REST-API, E-Mail-Import, Sammelbearbeitung und Duplikate öffentlich.
- Instanzen, bei denen `project_based` bereits eingeschaltet ist: Bestehende Projekte werden nicht verändert. Dort muss das Projektmodul „Default Private Comments“ unter Projekt → Einstellungen → Module selbst aktiviert werden; ohne Modul gilt in diesen Projekten keine Vorbelegung.
