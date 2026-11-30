---
title: "Default Private Comments – Vorbelegung auf allen Wegen, Korrekturen"
version: "0.4.0"
---

# Redmine Default Private Comments

Die Vorbelegung „Privater Kommentar“ gilt jetzt nicht mehr nur im Notizfeld der Ticketseite, sondern auch bei REST-API, E-Mail-Import, Sammelbearbeitung und beim automatischen Schließen von Duplikaten. Die Einstellungen finden Administratoren unter Administration → Plugins → Konfigurieren.

## Neu
- Die Vorbelegung „privat“ wirkt jetzt auch serverseitig: bei Notizen über die REST-API, über den E-Mail-Import, in der Sammelbearbeitung und bei Notizen an automatisch geschlossenen Duplikaten. Voraussetzung ist wie bisher, dass die Vorbelegung im Projekt gilt und der Autor das Recht „Notizen als privat setzen“ hat. Wer über einen dieser Wege ausdrücklich `private_notes` mitschickt (auch mit „0“), behält diesen Wert.
- In der Sammelbearbeitung ist der Haken „Privater Kommentar“ jetzt vorbelegt, wenn die Vorbelegung in allen gewählten Projekten gilt. Wird er abgewählt, bleibt die Notiz öffentlich.
- Die automatische Notiz „Applied in changeset …“, die Redmine bei Commit-Referenzen anlegt, bleibt öffentlich, auch wenn der Committer Notizen privat setzen darf.
- Bei aktivierter projektbasierter Aktivierung erhalten neu angelegte Projekte das Projektmodul „Default Private Comments“ automatisch. Das gilt nicht, wenn beim Anlegen (Formular oder API) Module ausdrücklich gewählt werden, und nicht beim Kopieren eines Projekts.

## Geändert
- Die Einstellungsseite ist in Deutsch und Englisch beschriftet und erklärt jetzt, was die beiden Einstellungen bewirken und wie sie zusammenspielen.
- Wer den Haken „Privater Kommentar“ bewusst abwählt und dann eine Fehlermeldung erhält (zum Beispiel wegen eines fehlenden Pflichtfelds oder eines Bearbeitungskonflikts), sieht das Formular wieder mit abgewähltem Haken. Die Notiz wird nicht mehr nachträglich privat gespeichert.
- Ein Aufruf des Ticketformulars ganz ohne den Parameter `private_notes` ergibt jetzt eine private Notiz (wenn die Vorbelegung gilt und der Autor das Recht hat). Das normale Formular sendet den Parameter immer, dort ändert sich nichts.
- Die Plugin-Beschreibung in der Plugin-Liste ist jetzt englisch.
- Intern: der nicht eingebundene JavaScript-Teil und der Listener (`after_plugins_loaded`) sind entfernt; die Patches werden direkt beim Laden angewendet. Für Anwender ändert sich dadurch nichts.

## Behoben
- Die Beschriftung anderer Kontrollkästchen in Redmine-Formularen ging mit dem Plugin verloren, zum Beispiel „Standard-Version“ unter Version bearbeiten (dort stand „Default project version“ statt „Standard-Version“). Alle Beschriftungen erscheinen wieder wie ohne Plugin.
- Das bewusste Abwählen des Hakens „Privater Kommentar“ ging nach einer Fehlermeldung verloren (siehe oben).
- Bei projektbasierter Aktivierung startete jedes neu angelegte Projekt ohne Vorbelegung, weil das Projektmodul nicht automatisch aktiviert war (siehe oben).

## Hinweis für Betreiber
Instanzen, bei denen `project_based` bereits eingeschaltet ist: Bestehende Projekte werden nicht verändert. Dort muss das Projektmodul „Default Private Comments“ unter Projekt → Einstellungen → Module selbst aktiviert werden; ohne Modul gilt in diesen Projekten keine Vorbelegung.
