# frozen_string_literal: true

require File.expand_path('../test_helper', __dir__)

# F08 bis F14: Notizfeld im Ticketformular (IssuesController).
#
# Rechte in den Kern-Fixtures (test/fixtures/roles.yml, members.yml, member_roles.yml):
#   jsmith (Id 2) ist in Projekt 1 "Manager" (Rolle 1): add_issue_notes, set_notes_private, view_private_notes,
#     log_time, edit_issues. Das ist der Nutzer mit Haken.
#   dlopper (Id 3) ist in Projekt 1 "Developer" (Rolle 2): add_issue_notes, aber weder set_notes_private noch
#     view_private_notes.
#   Kern: Issue#safe_attributes 'private_notes' nur wenn !new_record? und allowed_to?(:set_notes_private);
#     issues/_edit.html.erb rendert `f.check_box :private_notes` nur dann; der Plugin-Patch am Builder wird
#     über @issue (View-Variable) gesteuert.
# Überwiegend Ist-Verhalten; Q02 (F10), Q04 (neue Projekte) und Q01 (serverseitige Vorbelegung, F13) sind behoben.
class IssueFormTest < Redmine::ControllerTest
  include DefaultPrivateCommentsTestHelper
  include DefaultPrivateCommentsControllerAssertions

  tests IssuesController

  def as(user_id)
    @request.session[:user_id] = user_id
  end

  def journals_of(issue_id = 1)
    Journal.where(journalized_id: issue_id, journalized_type: 'Issue').order(:id)
  end

  # ---------------------------------------------------------------- F08 Ticketseite

  test 'F08 Ticketseite: Haken "Privater Kommentar" im Formular ist angehakt (Manager, Plugin an)' do
    as 2
    get :show, params: { id: 1 }
    assert_response :success
    assert_select 'form#issue-form' do
      assert_select 'textarea#issue_notes', 1
      assert_private_notes_checkbox true
      assert_select 'label[for=issue_private_notes]', text: 'Private notes'
    end
    assert_select 'input[type=hidden][name=?][value=?]', 'issue[private_notes]', '0', 1
    assert_select 'input#issue_private_notes[name=?][value=?]', 'issue[private_notes]', '1', 1
  end

  test 'F08 Ticketseite auch in Projekt 5 (Manager Rolle für jsmith nur in Projekt 1), Ticket 2 in Projekt 1' do
    as 2
    get :show, params: { id: 2 }
    assert_response :success
    assert_private_notes_checkbox true
  end

  test 'F08 Ticketseite in der Sprache de: Beschriftung "Privater Kommentar", Haken angehakt' do
    dpc_set_language(2, 'de')
    as 2
    get :show, params: { id: 1 }
    assert_response :success
    assert_private_notes_checkbox true
    assert_select 'label[for=issue_private_notes]', text: 'Privater Kommentar'
  end

  # ---------------------------------------------------------------- F09 Bearbeiten-Formular

  test 'F09 GET /issues/1/edit: Haken angehakt' do
    as 2
    get :edit, params: { id: 1 }
    assert_response :success
    assert_private_notes_checkbox true
  end

  test 'F09 GET /issues/1/edit als XHR (replaceIssueFormWith): enthält nur die Ticketfelder, kein Notizfeld und keinen Haken' do
    # Kern: issues/edit.js.erb rendert nur das Attribute-Formular, nicht das Notizfeld (_edit.html.erb)
    as 2
    get :edit, params: { id: 1 }, xhr: true
    assert_response :success
    assert_includes response.body, 'replaceIssueFormWith'
    assert_not_includes response.body, 'issue_private_notes'
  end

  # ---------------------------------------------------------------- F10 Fehlerfall

  test 'F10 Q02 behoben: Absenden mit abgewähltem Haken und Validierungsfehler: Haken bleibt abgewählt' do
    as 2
    patch :update, params: { id: 1, issue: { subject: '', notes: 'öffentlich gemeint', private_notes: '0' } }
    assert_response :success
    assert_select 'div#errorExplanation'
    assert_select 'textarea#issue_notes', text: /öffentlich gemeint/
    assert_private_notes_checkbox false
    assert_equal 0, journals_of(1).where(notes: 'öffentlich gemeint').count, 'nichts gespeichert'
  end

  test 'F10 Q02 behoben: erneutes Absenden nach dem Fehler speichert die Notiz öffentlich' do
    as 2
    patch :update, params: { id: 1, issue: { subject: '', notes: 'öffentlich gemeint', private_notes: '0' } }
    assert_private_notes_checkbox false
    patch :update, params: { id: 1, issue: { subject: 'Wieder gültig', notes: 'öffentlich gemeint', private_notes: '0' } }
    assert_redirected_to '/issues/1'
    assert_equal false, dpc_last_journal(dpc_issue).private_notes
  end

  test 'F10 Q02 behoben: Bearbeitungskonflikt (StaleObjectError) mit abgewähltem Haken: Haken bleibt abgewählt' do
    as 2
    patch :update, params: { id: 1, issue: { notes: 'öffentlich gemeint', private_notes: '0',
                                             lock_version: dpc_issue.lock_version - 1 } }
    assert_response :success
    assert_select 'div.conflict'
    assert_private_notes_checkbox false
  end

  test 'F10 Q02 Fehlerfall ohne ausdrückliche Eingabe (Parameter private_notes fehlt): Vorbelegung gilt, angehakt' do
    as 2
    patch :update, params: { id: 1, issue: { subject: '', notes: 'ohne Feld' } }
    assert_response :success
    assert_private_notes_checkbox true
  end

  test 'F10 Absenden mit angehaktem Haken und Validierungsfehler: bleibt angehakt' do
    as 2
    patch :update, params: { id: 1, issue: { subject: '', notes: 'privat gemeint', private_notes: '1' } }
    assert_response :success
    assert_private_notes_checkbox true
  end

  test 'F10 Fehlerfall mit Plugin aus (F11): die Abwahl bleibt erhalten, der Haken bleibt aus (Kern-Verhalten, jetzt wie mit Plugin)' do
    dpc_settings(enabled: '0')
    as 2
    patch :update, params: { id: 1, issue: { subject: '', notes: 'x', private_notes: '0' } }
    assert_response :success
    assert_private_notes_checkbox false
  end

  test 'F10 Fehlerfall mit Plugin aus: angehakter Haken bleibt angehakt (Kern-Verhalten)' do
    dpc_settings(enabled: '0')
    as 2
    patch :update, params: { id: 1, issue: { subject: '', notes: 'x', private_notes: '1' } }
    assert_response :success
    assert_private_notes_checkbox true
  end

  # ---------------------------------------------------------------- F11 Vorbelegung aus

  test 'F11 Plugin global aus (enabled=0): Ticketseite und Bearbeiten-Formular ohne Haken' do
    dpc_settings(enabled: '0', project_based: '0')
    as 2
    get :show, params: { id: 1 }
    assert_response :success
    assert_private_notes_checkbox false
    get :edit, params: { id: 1 }
    assert_response :success
    assert_private_notes_checkbox false
  end

  test 'F11 Q04 project_based=1, bestehendes Projekt ohne Projektmodul: kein Haken (bewusst unverändert)' do
    # Befund Q04: neue Projekte erhalten das Modul nur mit module_for_new_projects (übernächster Test). Ein bestehendes Projekt
    # ohne Modul wird nicht migriert: das Umschalten auf projektbasiert schaltet es weiterhin ab.
    dpc_settings(enabled: '1', project_based: '1')
    assert_not dpc_project.module_enabled?(MODULE_NAME)
    as 2
    get :show, params: { id: 1 }
    assert_private_notes_checkbox false
    get :edit, params: { id: 1 }
    assert_private_notes_checkbox false
  end

  test 'F11 Q04 Vorgabe aus (wie Altstand): project_based=1, NEU angelegtes Projekt hat das Modul nicht, kein Haken' do
    dpc_settings(enabled: '1', project_based: '1', new_project_module: '0')
    project = Project.create!(name: 'dpc Q04 alt', identifier: 'dpc-q04-alt')
    assert_not project.module_enabled?(MODULE_NAME)
    project.enable_module!(:issue_tracking)
    Member.create!(project: project, user: User.find(2), roles: [Role.find(1)])
    issue = Issue.create!(project: project, tracker: project.trackers.first, author: User.find(2), subject: 'dpc Q04 Ticket alt')
    as 2
    get :show, params: { id: issue.id }
    assert_response :success
    assert_private_notes_checkbox false
  end

  test 'F11 Q04 Einstellung an: project_based=1, NEU angelegtes Projekt hat das Modul, Haken ist angehakt' do
    dpc_settings(enabled: '1', project_based: '1')
    project = Project.create!(name: 'dpc Q04', identifier: 'dpc-q04')
    assert project.module_enabled?(MODULE_NAME)
    project.enable_module!(:issue_tracking)
    Member.create!(project: project, user: User.find(2), roles: [Role.find(1)])
    issue = Issue.create!(project: project, tracker: project.trackers.first, author: User.find(2), subject: 'dpc Q04 Ticket')
    as 2
    get :show, params: { id: issue.id }
    assert_response :success
    assert_private_notes_checkbox true
  end

  test 'F11 project_based=1 mit Projektmodul: Haken angehakt' do
    dpc_settings(enabled: '1', project_based: '1')
    dpc_enable_module
    as 2
    get :show, params: { id: 1 }
    assert_private_notes_checkbox true
    get :edit, params: { id: 1 }
    assert_private_notes_checkbox true
  end

  test 'F11 project_based=1 mit Modul, aber enabled=0: kein Haken' do
    dpc_settings(enabled: '0', project_based: '1')
    dpc_enable_module
    as 2
    get :show, params: { id: 1 }
    assert_private_notes_checkbox false
  end

  test 'F11 project_based=1: Modul gilt je Projekt, Ticket in Projekt 5 ohne Modul bekommt keinen Haken' do
    # jsmith ist laut members.yml auch in Projekt 5 Mitglied (Rolle Manager laut member_roles.yml)
    dpc_settings(enabled: '1', project_based: '1')
    dpc_enable_module(dpc_project)
    other = Issue.where(project_id: 5).first
    assert_not_nil other
    assert User.find(2).allowed_to?(:set_notes_private, other.project)
    as 2
    get :show, params: { id: 1 }
    assert_private_notes_checkbox true
    get :show, params: { id: other.id }
    assert_response :success
    assert_private_notes_checkbox false
    dpc_enable_module(other.project)
    get :show, params: { id: other.id }
    assert_private_notes_checkbox true
  end

  test 'F11 Plugin aus: angehakt nur, wenn ein Journal mit private_notes=true gerendert wird (Fehlerfall F10)' do
    dpc_settings(enabled: '0')
    as 2
    patch :update, params: { id: 1, issue: { subject: '', notes: 'x', private_notes: '1' } }
    assert_private_notes_checkbox true
  end

  # ---------------------------------------------------------------- F12 ohne Recht

  test 'F12 Developer (dlopper, ohne set_notes_private): Notizfeld ja, Haken nein' do
    as 3
    get :show, params: { id: 1 }
    assert_response :success
    assert_select 'textarea#issue_notes', 1
    assert_no_private_notes_checkbox
    assert_select 'input[name=?]', 'issue[private_notes]', 0
    get :edit, params: { id: 1 }
    assert_response :success
    assert_no_private_notes_checkbox
  end

  test 'F12 Manager, dem das Recht set_notes_private entzogen wird: Haken fehlt (Plugin an)' do
    Role.find(1).remove_permission!(:set_notes_private)
    as 2
    get :show, params: { id: 1 }
    assert_response :success
    assert_select 'textarea#issue_notes', 1
    assert_no_private_notes_checkbox
  end

  test 'F12 Plugin-Recht use_default_private_comments ändert nichts (F07): ohne das Recht Haken weiterhin angehakt' do
    assert_not Role.find(1).permissions.include?(PERMISSION)
    as 2
    get :show, params: { id: 1 }
    assert_private_notes_checkbox true
    Role.find(1).add_permission!(PERMISSION)
    get :show, params: { id: 1 }
    assert_private_notes_checkbox true
  end

  test 'F12 Manager ohne add_issue_notes: kein Notizfeld, kein Haken' do
    Role.find(1).remove_permission!(:add_issue_notes)
    Role.find(1).remove_permission!(:edit_issues)
    as 2
    get :show, params: { id: 1 }
    assert_response :success
    assert_select 'textarea#issue_notes', 0
    assert_no_private_notes_checkbox
  end

  test 'F12 anonym: Ticketseite ohne Haken' do
    get :show, params: { id: 1 }
    assert_response :success
    assert_no_private_notes_checkbox
  end

  # ---------------------------------------------------------------- F13 Speichern

  test 'F13 Notiz mit Haken und Text: Journal private_notes=true, Redirect, Verlauf mit Klasse private-notes' do
    as 2
    assert_difference 'Journal.count', 1 do
      patch :update, params: { id: 1, issue: { notes: 'Interner Hinweis', private_notes: '1' } }
    end
    assert_redirected_to '/issues/1'
    journal = dpc_last_journal(dpc_issue)
    assert_equal 'Interner Hinweis', journal.notes
    assert_equal true, journal.private_notes
    get :show, params: { id: 1 }
    assert_select "div#change-#{journal.id}.private-notes"
    assert_select "div#change-#{journal.id}", text: /Interner Hinweis/
  end

  test 'F13 Notiz mit abgewähltem Haken (private_notes=0): Journal öffentlich, keine Klasse private-notes' do
    as 2
    patch :update, params: { id: 1, issue: { notes: 'Öffentlicher Hinweis', private_notes: '0' } }
    assert_redirected_to '/issues/1'
    journal = dpc_last_journal(dpc_issue)
    assert_equal false, journal.private_notes
    get :show, params: { id: 1 }
    assert_select "div#change-#{journal.id}"
    assert_select "div#change-#{journal.id}.private-notes", 0
  end

  test 'F13 Q01 beabsichtigte Abweichung: Notiz ganz ohne Parameter private_notes wird privat (nicht ausdrücklich übergeben)' do
    # Vorher öffentlich ("das Plugin ändert nur die Vorbelegung"). Seit Q01 gilt die Vorbelegung serverseitig; das
    # HTML-Formular sendet immer einen Wert (versteckte 0), nur ein Aufruf ohne Parameter fällt unter den Default.
    # Nur mit eingeschalteter Einstellung apply_default_server_side (Standard: aus).
    dpc_settings
    as 2
    patch :update, params: { id: 1, issue: { notes: 'Ohne Feld' } }
    assert_equal true, dpc_last_journal(dpc_issue).private_notes
  end

  test 'F13 Q01 ohne Parameter, aber Nutzer ohne Recht (Developer): öffentlich' do
    dpc_settings
    as 3
    patch :update, params: { id: 1, issue: { notes: 'Ohne Feld, ohne Recht' } }
    assert_equal false, dpc_last_journal(dpc_issue).private_notes
  end

  test 'F13 Q01 ohne Parameter bei Plugin aus oder project_based=1 ohne Modul: öffentlich' do
    as 2
    dpc_settings(enabled: '0')
    patch :update, params: { id: 1, issue: { notes: 'Plugin aus' } }
    assert_equal false, dpc_last_journal(dpc_issue).private_notes
    dpc_settings(enabled: '1', project_based: '1')
    patch :update, params: { id: 1, issue: { notes: 'Ohne Modul' } }
    assert_equal false, dpc_last_journal(dpc_issue).private_notes
    dpc_enable_module
    patch :update, params: { id: 1, issue: { notes: 'Mit Modul' } }
    assert_equal true, dpc_last_journal(dpc_issue).private_notes
  end

  test 'F13 Benachrichtigung zu einer privaten Notiz geht nur an Nutzer mit view_private_notes' do
    ActionMailer::Base.deliveries.clear
    as 2
    patch :update, params: { id: 1, issue: { notes: 'Privat benachrichtigt', private_notes: '1' } }
    recipients = ActionMailer::Base.deliveries.flat_map { |m| m.bcc.to_a + m.to.to_a + m.cc.to_a }
    developer = User.find(3).mail
    assert_not_includes recipients, developer, 'dlopper (Developer, ohne view_private_notes) bekommt nichts'
    ActionMailer::Base.deliveries.clear
    patch :update, params: { id: 1, issue: { notes: 'Öffentlich benachrichtigt', private_notes: '0' } }
    recipients = ActionMailer::Base.deliveries.flat_map { |m| m.bcc.to_a + m.to.to_a + m.cc.to_a }
    assert_includes recipients, developer, 'zu einer öffentlichen Notiz wird dlopper benachrichtigt'
  end

  # ---------------------------------------------------------------- F14 Folgen der Vorbelegung

  test 'F14 nur Statusänderung bei angehaktem Haken (ohne Text): Journal öffentlich' do
    as 2
    assert_difference 'Journal.count', 1 do
      patch :update, params: { id: 1, issue: { status_id: '2', notes: '', private_notes: '1' } }
    end
    journal = dpc_last_journal(dpc_issue)
    assert_equal false, journal.private_notes, 'Kern: leere Notiz kann nicht privat sein'
    assert_nil journal.notes.presence
    assert journal.details.any?
    assert_equal 2, Issue.find(1).status_id
  end

  test 'F14 Notiz mit Text und Statusänderung bei angehaktem Haken: zwei Journale, Notiz privat' do
    as 2
    assert_difference 'Journal.count', 2 do
      patch :update, params: { id: 1, issue: { status_id: '2', notes: 'Notiz zur Änderung', private_notes: '1' } }
    end
    last_two = journals_of(1).last(2)
    detail_journal = last_two.find { |j| j.details.any? }
    note_journal = last_two.find { |j| j.notes.present? }
    assert_not_nil detail_journal
    assert_not_nil note_journal
    assert_not_equal detail_journal.id, note_journal.id
    assert_equal false, detail_journal.private_notes
    assert_nil detail_journal.notes.presence
    assert_equal true, note_journal.private_notes
    assert_equal 'Notiz zur Änderung', note_journal.notes
    assert_equal 0, note_journal.details.count
  end

  test 'F14 Notiz mit Text und Statusänderung bei abgewähltem Haken: ein öffentliches Journal' do
    as 2
    assert_difference 'Journal.count', 1 do
      patch :update, params: { id: 1, issue: { status_id: '2', notes: 'Öffentlich mit Änderung', private_notes: '0' } }
    end
    journal = dpc_last_journal(dpc_issue)
    assert_equal false, journal.private_notes
    assert journal.details.any?
    assert_equal 'Öffentlich mit Änderung', journal.notes
  end
end
