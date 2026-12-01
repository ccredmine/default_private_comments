# frozen_string_literal: true

require File.expand_path('../test_helper', __dir__)

# Befund Q01 (serverseitige Vorbelegung, alle Wege) und Q10 (JournalPatch ersetzt den toten Code):
# Eine NEUE Notiz an einem Ticket wird privat, wenn
#   - RedmineDefaultPrivateComments.enabled_for_project?(Projekt) gilt,
#   - der Journal-Autor set_notes_private im Projekt hat,
#   - die Notiz nicht leer ist und
#   - private_notes NICHT ausdrücklich gesetzt wurde (auch "0"/false ist ausdrücklich).
# Hier am Modell; die Wege (Formular, API, Mail, Sammelbearbeitung) stehen in den Integrations- und
# Functional-Tests. Rechte der Kern-Fixtures: jsmith (Id 2) Manager mit set_notes_private, dlopper (Id 3)
# Developer ohne.
class JournalPatchTest < ActiveSupport::TestCase
  include DefaultPrivateCommentsTestHelper

  # Die Vorbelegung gilt nur mit eingeschalteter Einstellung apply_default_server_side (Q01).
  setup { dpc_settings }

  # Legt eine Notiz wie die Kernwege an (init_journal, optional private_notes, save) und gibt das Journal zurück.
  def add_note(issue_id, user, notes, **opts)
    issue = Issue.find(issue_id)
    issue.init_journal(user, notes)
    issue.private_notes = opts[:private_notes] if opts.key?(:private_notes)
    issue.priority = IssuePriority.find(opts[:priority_id]) if opts[:priority_id]
    issue.save!
    Journal.where(journalized_id: issue_id, journalized_type: 'Issue', user_id: user.id).order(:id).last
  end

  # ---------------------------------------------------------------- Registrierung und Q10

  test 'Q10 behoben: JournalPatch hat kein private_notes_or_default mehr, dafür die Vorbelegung am Journal' do
    journal = Journal.new(journalized: dpc_issue)
    assert_not journal.respond_to?(:private_notes_or_default)
    [:'private_notes=', :private_notes_explicit?, :default_private_notes?, :apply_default_private_notes].each do |name|
      assert_equal RedmineDefaultPrivateComments::Patches::JournalPatch, journal.method(name).owner, name
    end
  end

  test 'Q01 der Callback apply_default_private_notes steht vor dem Kern-Callback split_private_notes' do
    filters = Journal._create_callbacks.select { |c| c.kind == :before }.map(&:filter)
    assert_includes filters, :apply_default_private_notes
    assert_operator filters.index(:apply_default_private_notes), :<, filters.index(:split_private_notes)
  end

  # ---------------------------------------------------------------- Kernfälle am Modell

  test 'Q01 Nutzer mit Recht, Plugin an, Notiz vorhanden, nichts übergeben: privat' do
    assert dpc_manager.allowed_to?(:set_notes_private, dpc_project)
    journal = add_note(1, dpc_manager, 'Interne Notiz')
    assert_equal true, journal.private_notes
  end

  test 'Q01 Nutzer ohne Recht set_notes_private: öffentlich' do
    assert_not dpc_developer.allowed_to?(:set_notes_private, dpc_project)
    journal = add_note(1, dpc_developer, 'Öffentliche Notiz')
    assert_equal false, journal.private_notes
  end

  test 'Q01 Plugin global aus: öffentlich' do
    dpc_settings(enabled: '0')
    assert_equal false, add_note(1, dpc_manager, 'Plugin aus').private_notes
  end

  test 'Q01 project_based=1: Projekt ohne Modul öffentlich, mit Modul privat, danach wieder öffentlich' do
    dpc_settings(enabled: '1', project_based: '1')
    assert_equal false, add_note(1, dpc_manager, 'Ohne Modul').private_notes
    dpc_enable_module
    assert_equal true, add_note(1, dpc_manager, 'Mit Modul').private_notes
    dpc_disable_module
    assert_equal false, add_note(1, dpc_manager, 'Modul wieder aus').private_notes
  end

  test 'Q01 project_based=1: Ticket in anderem Projekt entscheidet nach dessen Modul' do
    dpc_settings(enabled: '1', project_based: '1')
    dpc_enable_module(dpc_project)
    other = Issue.where.not(project_id: 1).joins(:project).merge(Project.where(status: Project::STATUS_ACTIVE)).first
    assert_not_nil other
    assert_not other.project.module_enabled?(MODULE_NAME)
    Member.find_or_create_by!(project: other.project, user: dpc_manager) { |m| m.roles = [Role.find(1)] }
    assert_equal false, add_note(other.id, dpc_manager, 'Anderes Projekt').private_notes
  end

  test 'Q01 ausdrücklich false, "0", true, "1": der übergebene Wert gilt immer' do
    assert_equal false, add_note(1, dpc_manager, 'a', private_notes: false).private_notes
    assert_equal false, add_note(1, dpc_manager, 'b', private_notes: '0').private_notes
    assert_equal true, add_note(1, dpc_manager, 'c', private_notes: true).private_notes
    assert_equal true, add_note(1, dpc_manager, 'd', private_notes: '1').private_notes
  end

  test 'Q01 ausdrücklich true gilt auch bei ausgeschaltetem Plugin (Kern-Verhalten bleibt)' do
    dpc_settings(enabled: '0')
    assert_equal true, add_note(1, dpc_manager, 'e', private_notes: true).private_notes
    assert_equal false, add_note(1, dpc_manager, 'f', private_notes: false).private_notes
  end

  test 'Q01 Zuweisung per Massenzuweisung beim Anlegen zählt als ausdrücklich' do
    issue = dpc_issue
    journal = Journal.new(journalized: issue, user: dpc_manager, notes: 'Massenzuweisung', private_notes: false)
    assert journal.private_notes_explicit?
    journal.save!
    assert_equal false, journal.reload.private_notes
    journal = Journal.new(journalized: issue, user: dpc_manager, notes: 'Ohne Angabe')
    assert_not journal.private_notes_explicit?
    journal.save!
    assert_equal true, journal.reload.private_notes
  end

  test 'Q01 leere oder nur aus Leerraum bestehende Notiz: öffentlich (Kern: leere Notiz kann nicht privat sein)' do
    assert_equal false, add_note(1, dpc_manager, '', priority_id: 8).private_notes
    assert_equal false, add_note(1, dpc_manager, "  \n ", priority_id: 7).private_notes
    assert_nil dpc_last_journal(dpc_issue).notes.presence
  end

  test 'Q01 Notiz mit Änderung: Kern teilt in öffentliches Änderungs-Journal und privates Notiz-Journal' do
    assert_difference 'Journal.count', 2 do
      add_note(1, dpc_manager, 'Notiz zur Änderung', priority_id: 8)
    end
    last_two = Journal.where(journalized_id: 1, journalized_type: 'Issue').order(:id).last(2)
    assert_equal true, last_two.find { |j| j.notes.present? }.private_notes
    assert_equal false, last_two.find { |j| j.details.any? }.private_notes
  end

  # ---------------------------------------------------------------- bestehende Journale (F20) bleiben unverändert

  test 'F20 Q01 Bearbeiten eines bestehenden öffentlichen Journals: bleibt öffentlich (keine Vorbelegung)' do
    dpc_settings(enabled: '0')
    journal = add_note(1, dpc_manager, 'Öffentlich angelegt')
    assert_equal false, journal.private_notes
    dpc_settings(enabled: '1')
    journal = Journal.find(journal.id)
    journal.notes = 'Nachträglich geändert'
    journal.save!
    assert_equal false, journal.reload.private_notes
    assert_equal 'Nachträglich geändert', journal.notes
  end

  test 'F20 Q01 Bearbeiten über safe_attributes= (Controller-Weg) setzt nur den übergebenen Wert' do
    journal = Journal.create!(journalized: dpc_issue, user: dpc_manager, notes: 'Privat angelegt')
    assert_equal true, journal.private_notes
    User.current = dpc_manager
    journal.safe_attributes = { 'notes' => 'Geändert', 'private_notes' => '0' }
    journal.save!
    assert_equal false, journal.reload.private_notes
  end

  # ---------------------------------------------------------------- Duplikate schließen (Kern: before_save, Q01)

  # Ticket 1 ist ein Duplikat von Ticket 2; Ticket 2 zu schließen schließt Ticket 1 mit derselben Notiz.
  def with_duplicate
    Setting.close_duplicate_issues = '1'
    IssueRelation.create!(issue_from: Issue.find(1), issue_to: Issue.find(2), relation_type: IssueRelation::TYPE_DUPLICATES)
    assert_equal [Issue.find(1)], Issue.find(2).duplicates
  end

  def close_original(user, notes, **opts)
    issue = Issue.find(2)
    issue.init_journal(user, notes)
    issue.private_notes = opts[:private_notes] if opts.key?(:private_notes)
    issue.status = IssueStatus.find(5)
    issue.save!
    assert Issue.find(1).closed?, 'das Duplikat muss mit geschlossen sein'
    [Journal.where(journalized_id: 2, journalized_type: 'Issue').order(:id).last,
     Journal.where(journalized_id: 1, journalized_type: 'Issue').order(:id).last]
  end

  test 'Q01 Duplikate schließen: Notiz des berechtigten Nutzers ist am Ticket und am Duplikat privat' do
    with_duplicate
    original, duplicate = close_original(dpc_manager, 'Mit geschlossen')
    assert_equal 'Mit geschlossen', original.notes
    assert_equal true, original.private_notes
    assert_equal 'Mit geschlossen', duplicate.notes
    assert_equal true, duplicate.private_notes
  end

  test 'Q01 Duplikate schließen: ausdrücklich false gilt auch für das Duplikat' do
    with_duplicate
    original, duplicate = close_original(dpc_manager, 'Öffentlich geschlossen', private_notes: false)
    assert_equal false, original.private_notes
    assert_equal false, duplicate.private_notes
  end

  test 'Q01 Duplikate schließen: ausdrücklich true gilt auch für das Duplikat' do
    with_duplicate
    original, duplicate = close_original(dpc_manager, 'Privat geschlossen', private_notes: true)
    assert_equal true, original.private_notes
    assert_equal true, duplicate.private_notes
  end

  test 'Q01 Duplikate schließen: Nutzer ohne Recht (Developer): öffentlich' do
    with_duplicate
    original, duplicate = close_original(dpc_developer, 'Ohne Recht geschlossen')
    assert_equal false, original.private_notes
    assert_equal false, duplicate.private_notes
  end

  test 'Q01 Duplikate schließen: Plugin aus oder Projekt ohne Modul: öffentlich' do
    with_duplicate
    dpc_settings(enabled: '0')
    original, duplicate = close_original(dpc_manager, 'Plugin aus')
    assert_equal [false, false], [original.private_notes, duplicate.private_notes]
  end

  test 'Q01 Duplikate schließen: project_based=1 ohne Modul öffentlich' do
    with_duplicate
    dpc_settings(enabled: '1', project_based: '1')
    original, duplicate = close_original(dpc_manager, 'Ohne Modul')
    assert_equal [false, false], [original.private_notes, duplicate.private_notes]
  end

  test 'Q01 Duplikate schließen: ohne Notiz bleibt alles öffentlich, ohne Notiztext' do
    with_duplicate
    original, duplicate = close_original(dpc_manager, '')
    assert_equal [false, false], [original.private_notes, duplicate.private_notes]
    assert_nil duplicate.notes.presence
  end
end
