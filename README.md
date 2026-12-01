# Redmine Default Private Comments

Das Plugin hakt im Notizfeld eines Tickets die Option „Privater Kommentar“ vorab an, wenn der Benutzer Notizen als privat markieren darf. Neue Notizen werden dadurch privat, solange der Haken nicht entfernt wird. Mit der zusätzlichen Einstellung `apply_default_server_side` (Standard: aus) gilt die Vorbelegung auch serverseitig für REST-API, E-Mail-Import, Sammelbearbeitung und automatisch geschlossene Duplikate.

Plugin-ID: `redmine_default_private_comments` · Version: siehe `lib/redmine_default_private_comments.rb` (`VERSION`) · Änderungen: `update-change.md`

## Voraussetzungen

- Redmine 6.0.0 oder höher (getestet mit 6.1.6).
- Basis-Plugin `ccredmine_base` ab Version `1.0.0` (hart; ohne es startet Redmine nicht, `Redmine::PluginRequirementError`). Es muss vor diesem Plugin installiert sein (Verzeichnis `plugins/ccredmine_base`, Quelle: Repository `plugin-design-system`, dessen Wurzelinhalt, nicht das Unterverzeichnis `showcase/`).
- Keine weichen Abhängigkeiten zu anderen Plugins.

## Installation

1. Basis-Plugin `ccredmine_base` installieren (siehe dessen README).
2. Das Plugin-Verzeichnis muss `redmine_default_private_comments` heißen (Redmine verlangt Verzeichnis = Plugin-ID), auch wenn das Repository `default_private_comments` heißt:

   ```
   cd /pfad/zu/redmine/plugins
   git clone https://github.com/ccredmine/default_private_comments.git redmine_default_private_comments
   ```

   Ergebnis: `plugins/redmine_default_private_comments/`
3. Migrationen: keine, das Plugin legt keine Tabellen an.
4. Redmine neu starten (bei Passenger z. B. `touch tmp/restart.txt`).
5. Nur bei projektbasierter Aktivierung: Projekt → Einstellungen → Module: „Default Private Comments“ aktivieren (siehe Einstellungen und Grenzen).

## Rücknahme

Plugin-Verzeichnis entfernen und Redmine neu starten. Es gibt keine Migrationen und keine eigenen Tabellen. Die gespeicherte Einstellung (Tabelle `settings`, Name `plugin_redmine_default_private_comments`) und die Zuordnungen des Projektmoduls (Tabelle `enabled_modules`) bleiben in der Datenbank stehen.

Die Anbindung an die Basis ist der letzte Commit (`git revert`); danach läuft das Plugin allein, und die Basis kann entfernt werden. Wird nur die Basis entfernt, ohne die Anbindung zurückzunehmen, startet Redmine nicht.

## Funktionen

- Die Option „Privater Kommentar“ ist im Notizfeld der Ticketseite und im Bearbeiten-Formular vorangehakt. Wer sie abwählt, schreibt eine öffentliche Notiz; die Abwahl bleibt auch erhalten, wenn das Formular nach einer Fehlermeldung neu angezeigt wird. Das gilt unabhängig von `apply_default_server_side`.
- Nur mit der Einstellung `apply_default_server_side` = `1` (Standard `0`, aus) wirkt die Vorbelegung auch serverseitig: Notizen über die REST-API, den E-Mail-Import, die Sammelbearbeitung und an automatisch geschlossenen Duplikaten werden privat, wenn der Autor das Recht hat und `private_notes` nicht ausdrücklich mitgesendet wurde (auch „0“ gilt als ausdrücklich). Auch ein Aufruf des Formulars ganz ohne den Parameter `private_notes` gehört dazu. In der Sammelbearbeitung ist der Haken dann vorangehakt, wenn die Vorbelegung in allen gewählten Projekten gilt.
- Ohne diese Einstellung (Standard und fehlender Schlüssel) arbeitet das Plugin auf allen anderen Wegen wie der Kern: Notizen über REST-API, E-Mail-Import, Sammelbearbeitung ohne Angabe und beim Schließen von Duplikaten bleiben öffentlich, in der Sammelbearbeitung ist der Haken nicht vorangehakt.
- Die Vorbelegung gilt global oder nur in Projekten, in denen das Projektmodul „Default Private Comments“ aktiv ist.
- Bei projektbasierter Aktivierung hat ein neu angelegtes Projekt das Projektmodul nicht; es wird je Projekt von Hand eingeschaltet (Verhalten von 0.3.0). Nur mit der Einstellung `module_for_new_projects` = `1` erhalten neue Projekte das Modul automatisch (nicht, wenn beim Anlegen Module ausdrücklich gewählt werden, und nicht beim Kopieren).
- Die Notiz „Applied in changeset …“ aus Commit-Referenzen bleibt öffentlich.
- Redmines Beschriftungen anderer Kontrollkästchen bleiben unverändert.

## Berechtigungen

| Berechtigung | Erlaubt | Modul |
|---|---|---|
| `use_default_private_comments` | nichts Prüfbares: wird im Plugin nirgends geprüft | `default_private_comments` |

Die Berechtigung hat keine Aktionen. Sie sorgt nur dafür, dass das Projektmodul „Default Private Comments“ in der Rollenmaske und in den Projektmodulen erscheint. Sie schaltet die Vorbelegung weder ein noch aus: Eine Rolle ohne diese Berechtigung bekommt die Vorbelegung trotzdem, wenn sie das Kernrecht hat (Befund Q12, offen).

Maßgeblich für die Vorbelegung ist das Kernrecht „Kommentar als privat markieren“ (`set_notes_private`) im jeweiligen Projekt; Nutzer ohne dieses Recht sehen und erhalten keine Vorbelegung.

## Einstellungen

Administration → Plugins → Redmine Default Private Comments → Konfigurieren.

| Schlüssel | Standard | Bedeutung |
|---|---|---|
| `enabled` | `1` (an) | Vorbelegung global an- oder abschalten. Nur der Wert `0` schaltet aus. |
| `project_based` | `0` (aus) | Wenn `1`: Die Vorbelegung gilt nur in Projekten mit aktivem Projektmodul „Default Private Comments“ und nur, solange `enabled` an ist. Das Modul wird je Projekt von Hand eingeschaltet; neue Projekte erhalten es nur mit `module_for_new_projects`. |
| `module_for_new_projects` | `0` (aus) | Wenn `1`: Bei `project_based` = `1` erhält jedes neu angelegte Projekt das Projektmodul „Default Private Comments“ automatisch (abwählbar beim Anlegen; nicht beim Kopieren), die Vorbelegung gilt dann in jedem neuen Projekt, nicht nur in ausgewählten. Bestandsprojekte bleiben unverändert. Nur der Wert `1` schaltet ein; ein fehlender Schlüssel (Bestandsinstallation) und jeder andere Wert heißt aus. |
| `apply_default_server_side` | `0` (aus) | Wenn `1`: Die Vorbelegung „privat“ gilt auch serverseitig (REST-API, E-Mail-Import, Sammelbearbeitung ohne Angabe, Formular ohne Parameter, Schließen von Duplikaten), nur für Benutzer mit dem Recht „Kommentar als privat markieren“ und nur, solange `enabled` an ist (und bei `project_based` im Projekt mit Modul). Nur der Wert `1` schaltet ein; ein fehlender Schlüssel (Bestandsinstallation) und jeder andere Wert heißt aus. |

Warnung zu `apply_default_server_side`: Andere Plugins (z. B. zur Fristüberwachung oder für Benachrichtigungen) sehen eine private Notiz als privat; Benachrichtigungen an Benutzer ohne das Recht „Private Kommentare sehen“ entfallen. Wer die Einstellung einschaltet, sollte prüfen, ob solche Plugins davon abhängen, dass Notizen öffentlich sind.

## Grenzen

- Plugins von Dritten, die Journale direkt per `Journal.create` ohne Autor anlegen, bekommen keine Vorbelegung (ohne Autor lässt sich das Recht nicht prüfen).
- Projekte bei projektbasierter Aktivierung: Wer `project_based` einschaltet, muss das Projektmodul in vorhandenen und (ohne `module_for_new_projects`) auch in neuen Projekten selbst aktivieren; ohne Modul gilt dort keine Vorbelegung.
- Die Vorbelegung gilt nur für Benutzer mit dem Recht „Kommentar als privat markieren“ im Projekt.
- Commit-Referenznotizen („Applied in changeset …“) bleiben öffentlich.
- Bestehende Notizen (Bearbeiten einer vorhandenen Notiz) und Journale ohne Notiztext werden nicht verändert.
- Die Berechtigung `use_default_private_comments` wird nicht geprüft (siehe Berechtigungen).
- Die serverseitige Vorbelegung gibt es nur mit `apply_default_server_side` = `1`; sonst bleiben Notizen auf allen Wegen außer dem Notizformular der Ticketansicht öffentlich.

## Tests

In der Testumgebung: `scripts/test-variant.sh redmine_default_private_comments <Pfad zum Plugin>`.
Direkt in einer Redmine-Instanz: `bundle exec rake redmine:plugins:test NAME=redmine_default_private_comments RAILS_ENV=test`.
Die Tests brauchen die Basis (`--with-dir ccredmine_base=<Pfad>` bzw. `ccredmine_base` unter `plugins/`); die Mail-Sperre kommt aus dem Test-Helfer der Basis.
Testdaten sind synthetisch; Mails gehen nur an den lokalen Testmailserver (die Tests verwenden ausschließlich `ActionMailer::Base.deliveries`).

## Aufbau

```
init.rb                                   Laden, Patches anwenden, Registrierung (mit Voraussetzung ccredmine_base), Projektmodul
lib/redmine_default_private_comments.rb   Namensraum, VERSION, Aktivierungsregel
lib/redmine_default_private_comments/
  settings.rb                             Zugriff auf die Einstellungen (enabled, project_based, apply_default_server_side, module_for_new_projects); Leser der Basis
  patches.rb                              hängt die Patches ein
  patches/journal_patch.rb                serverseitige Vorbelegung am Journal
  patches/issue_patch.rb                  Vorbelegung im Formular, Duplikate schließen
  patches/labelled_form_builder_patch.rb  Haken im Ticketformular
  patches/issues_helper_patch.rb          Haken in der Sammelbearbeitung
  patches/changeset_patch.rb              Commit-Referenznotizen bleiben öffentlich
  patches/project_patch.rb                Modul für neue Projekte (nur mit module_for_new_projects)
app/views/settings/                       Einstellungsseite
config/locales/                           de, en
test/                                     Unit-, Funktions- und Integrationstests
```

## Version und Änderungen

Eine Quelle: `RedmineDefaultPrivateComments::VERSION`. `update-change.md` trägt dieselbe Version im Kopf (ein Test prüft das) und beschreibt die Änderungen für Anwender.

## Lizenz

Die Datei `LICENSE` enthält den MIT-Lizenztext mit der Copyright-Zeile „2025 leanderkretschmer“. Herkunft und Lizenz: offen (Q14).

## Repository

https://github.com/ccredmine/default_private_comments
