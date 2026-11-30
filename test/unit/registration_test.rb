# frozen_string_literal: true

require File.expand_path('../test_helper', __dir__)

# Bestandstests Schritt 1: Registrierung, Patches, Callback, Modul und Recht.
# Das Plugin hat keine Controller, deshalb entfallen die Berechtigungstests je Controller
# (anonym -> 302/403, ohne Recht -> 403, mit Recht -> 200); es hat keine weiche Abhängigkeit, deshalb
# entfällt der Test "Anbieter fehlt".
class RegistrationTest < ActiveSupport::TestCase
  include DefaultPrivateCommentsTestHelper

  # ---------------------------------------------------------------- F01 Registrierung

  test 'F01 Ladetest: Plugin ist registriert, Version 0.3.0 (wird in Schritt 5 angepasst)' do
    assert Redmine::Plugin.installed?(PLUGIN_ID)
    plugin = dpc_plugin
    assert_equal PLUGIN_ID, plugin.id
    assert_equal '0.3.0', plugin.version
  end

  test 'F01 Metadaten: Name, Beschreibung, Autor, URLs' do
    plugin = dpc_plugin
    assert_equal 'Redmine Default Private Comments', plugin.name
    assert_equal 'Aktiviert die Checkbox „Privater Kommentar“ standardmäßig, wenn der Nutzer berechtigt ist.', plugin.description
    assert_equal 'Leander Kretschmer', plugin.author
    assert_equal 'https://github.com/leanderkretschmer', plugin.author_url
    assert_equal 'https://github.com/ccredmine/default_private_comments', plugin.url
  end

  test 'F01 Einstellungsvorgabe und Partial; Plugin ist konfigurierbar' do
    plugin = dpc_plugin
    assert plugin.configurable?
    assert_equal({ 'enabled' => '1', 'project_based' => '0' }, plugin.settings[:default])
    assert_equal 'settings/redmine_default_private_comments', plugin.settings[:partial]
  end

  test 'F01 requires_redmine: init.rb verlangt Redmine 6.0.0 oder höher, die laufende Version erfüllt das' do
    source = File.read(File.join(dpc_plugin_dir, 'init.rb'))
    assert_match(/requires_redmine version_or_higher: '6\.0\.0'/, source)
    assert_operator Redmine::VERSION::MAJOR, :>=, 6
  end

  test 'F01 Vorgabe gilt, solange nichts gespeichert ist' do
    assert_equal 0, Setting.where(name: SETTING_NAME).count
    assert_equal({ 'enabled' => '1', 'project_based' => '0' }, Setting.plugin_redmine_default_private_comments)
  end

  # ---------------------------------------------------------------- F02 Patches und Listener

  test 'F02 Patch-Module sind per prepend an Issue, Journal, Project und LabelledFormBuilder gehängt' do
    assert_includes Project.ancestors, RedmineDefaultPrivateComments::Patches::ProjectPatch
    assert_includes Issue.ancestors, RedmineDefaultPrivateComments::Patches::IssuePatch
    assert_includes Journal.ancestors, RedmineDefaultPrivateComments::Patches::JournalPatch
    assert_includes Redmine::Views::LabelledFormBuilder.ancestors, RedmineDefaultPrivateComments::Patches::LabelledFormBuilderPatch
    # prepend: das Patch-Modul steht vor der Klasse selbst
    assert_operator Issue.ancestors.index(RedmineDefaultPrivateComments::Patches::IssuePatch), :<, Issue.ancestors.index(Issue)
    assert_operator Journal.ancestors.index(RedmineDefaultPrivateComments::Patches::JournalPatch), :<, Journal.ancestors.index(Journal)
    assert_operator Redmine::Views::LabelledFormBuilder.ancestors.index(RedmineDefaultPrivateComments::Patches::LabelledFormBuilderPatch),
                    :<, Redmine::Views::LabelledFormBuilder.ancestors.index(Redmine::Views::LabelledFormBuilder)
  end

  test 'F02 Q05 kein Listener mehr: Patches.apply wird direkt aus init.rb aufgerufen und ist idempotent' do
    # Befund Q05 behoben: der frühere Listener RedmineDefaultPrivateCommentsHook (after_plugins_loaded) entfällt
    assert_not Object.const_defined?(:RedmineDefaultPrivateCommentsHook)
    assert_not_includes Redmine::Hook.listeners.map { |l| l.class.name }, 'RedmineDefaultPrivateCommentsHook'
    assert_respond_to RedmineDefaultPrivateComments::Patches, :apply
    patches = [RedmineDefaultPrivateComments::Patches::IssuePatch, RedmineDefaultPrivateComments::Patches::JournalPatch,
               RedmineDefaultPrivateComments::Patches::LabelledFormBuilderPatch, RedmineDefaultPrivateComments::Patches::ProjectPatch]
    targets = [Issue, Journal, Project, Redmine::Views::LabelledFormBuilder]
    before = targets.map { |k| k.ancestors.dup }
    2.times { RedmineDefaultPrivateComments::Patches.apply }
    assert_equal before, targets.map(&:ancestors)
    patches.each { |patch| assert_equal 1, targets.sum { |k| k.ancestors.count(patch) } }
  end

  test 'F01 Q05 Struktur: VERSION in lib/, init.rb nur Registrierung ohne eigene Module, Patches nur in lib/' do
    assert_equal '0.3.0', RedmineDefaultPrivateComments::VERSION
    assert_equal RedmineDefaultPrivateComments::VERSION, dpc_plugin.version
    init = File.read(File.join(dpc_plugin_dir, 'init.rb'))
    assert_no_match(/^\s*module\s/, init)
    assert_no_match(/^\s*class\s/, init)
    assert_match(/RedmineDefaultPrivateComments::Patches\.apply/, init)
    %w[issue_patch journal_patch labelled_form_builder_patch].each do |name|
      assert File.file?(File.join(dpc_plugin_dir, "lib/redmine_default_private_comments/patches/#{name}.rb")), name
      assert_not File.exist?(File.join(dpc_plugin_dir, "lib/redmine_default_private_comments/#{name}.rb")), name
    end
    assert_equal({ 'enabled' => '1', 'project_based' => '0' }, RedmineDefaultPrivateComments::Settings::DEFAULTS)
    assert RedmineDefaultPrivateComments::Settings::DEFAULTS.frozen?
  end

  test 'F02 F16: IssuePatch.prepended hat den Callback after_initialize :set_private_notes_default an Issue registriert' do
    callbacks = Issue._initialize_callbacks.map(&:filter)
    assert_includes callbacks, :set_private_notes_default
  end

  # ---------------------------------------------------------------- F16 Callback ohne Wirkung

  test 'F16 Q09: Issue hat kein user, Issue.new.private_notes ist nil, der Callback ändert nichts' do
    # IST-Verhalten, soll später geändert werden (Q09: toter Code, wird entfernt)
    assert_not Issue.new.respond_to?(:user), 'Issue besitzt kein #user, die Bedingung im Callback ist nie wahr'
    assert_respond_to Issue.new, :set_private_notes_default

    User.current = dpc_manager
    issue = Issue.new(project: dpc_project)
    assert issue.new_record?
    assert_nil issue.private_notes, 'neues Ticket hat kein Journal, private_notes delegiert ins Leere'
    assert_nil issue.current_journal
    assert_nil issue.set_private_notes_default, 'Rückgabe nil: nichts gesetzt, super ist ein No-op'
    assert_nil issue.private_notes
  end

  test 'F16 Q09: auch ein Ticket mit Journal (Kopie) bekommt über den Callback keinen privaten Standard' do
    # IST-Verhalten, soll später geändert werden
    User.current = dpc_manager
    copy = Issue.new
    copy.init_journal(dpc_manager)
    copy.project = dpc_project
    copy.send(:set_private_notes_default)
    assert_equal false, copy.private_notes, 'Journal-Vorgabe der Spalte, nicht vom Plugin gesetzt'
  end

  # ---------------------------------------------------------------- F24 JournalPatch

  test 'F24 Q10: JournalPatch#private_notes_or_default existiert auf Journal, hat kein @current_journal' do
    # IST-Verhalten, soll später geändert werden (Q10: toter Code)
    journal = Journal.new(journalized: dpc_issue)
    assert_respond_to journal, :private_notes_or_default
    assert_not journal.instance_variable_defined?(:@current_journal)
    assert_equal RedmineDefaultPrivateComments::Patches::JournalPatch, journal.method(:private_notes_or_default).owner
  end

  test 'F24 Q10: bei aktivem Plugin liefert die Methode nur die Rechteprüfung des aktuellen Benutzers' do
    # IST-Verhalten, soll später geändert werden
    journal = Journal.new(journalized: dpc_issue)
    User.current = dpc_manager
    assert_equal true, journal.private_notes_or_default
    User.current = dpc_developer
    assert_equal false, journal.private_notes_or_default
  end

  test 'F24 Q10: bei ausgeschaltetem Plugin liefert die Methode nil (kein @current_journal)' do
    # IST-Verhalten, soll später geändert werden
    dpc_settings(enabled: '0')
    User.current = dpc_manager
    assert_nil Journal.new(journalized: dpc_issue).private_notes_or_default
  end

  # ---------------------------------------------------------------- F10 Q02 IssuePatch#private_notes_or_default

  test 'F10 Q02 behoben: ohne ausdrückliche Eingabe gilt die Vorbelegung (Recht), mit Eingabe der gesetzte Wert' do
    User.current = dpc_manager
    issue = dpc_issue
    issue.init_journal(dpc_manager)
    assert_equal true, issue.private_notes_or_default, 'frisches Journal, nichts gesetzt: Vorbelegung'
    issue.private_notes = false
    assert_equal false, issue.private_notes_or_default, 'ausdrücklich abgewählt: false bleibt false'
    issue.private_notes = true
    assert_equal true, issue.private_notes_or_default
  end

  test 'F10 Q02 behoben: ausdrückliche Abwahl auch bei Nutzer ohne Recht false, ohne Journal nil/Vorbelegung unverändert' do
    User.current = dpc_developer
    issue = dpc_issue
    assert_equal false, issue.private_notes_or_default, 'ohne Journal und ohne Recht: false'
    issue.init_journal(dpc_developer)
    issue.private_notes = false
    assert_equal false, issue.private_notes_or_default
  end

  test 'F10 Q02 Plugin aus: Wert des Journals (Kern-Verhalten), Zuweisung ändert daran nichts' do
    dpc_settings(enabled: '0')
    User.current = dpc_manager
    issue = dpc_issue
    issue.init_journal(dpc_manager)
    assert_equal false, issue.private_notes_or_default
    issue.private_notes = true
    assert_equal true, issue.private_notes_or_default
  end

  # ---------------------------------------------------------------- F06/F07 Modul und Recht in der Zugriffssteuerung

  test 'F06 Q04 Projektmodul default_private_comments ist verfügbar, aber kein Standardmodul des Kerns' do
    # Neue Projekte erhalten es bei project_based=1 trotzdem (ProjectPatch, project_patch_test.rb); die Kern-Einstellung
    # default_projects_modules bleibt unverändert.
    assert_includes Redmine::AccessControl.available_project_modules, MODULE_NAME
    assert_not_includes Setting.default_projects_modules, 'default_private_comments'
    assert_not_includes Project.new.enabled_module_names, 'default_private_comments'
    assert_not dpc_project.module_enabled?(MODULE_NAME)
  end

  test 'F07 Recht use_default_private_comments gehört zum Modul, hat keine Aktionen und kein :require' do
    permission = Redmine::AccessControl.permission(PERMISSION)
    assert_not_nil permission
    assert_equal MODULE_NAME, permission.project_module
    assert_equal [], permission.actions
    assert_not permission.public?
    assert_not permission.read?
    assert_not permission.require_member?
    assert_not permission.require_loggedin?
    assert_includes Redmine::AccessControl.permissions.map(&:name), PERMISSION
  end

  test 'F07 Q12: das Recht wird im Plugin nirgends geprüft (nur die Deklaration in init.rb kommt vor)' do
    # IST-Verhalten, soll später geändert werden (Q12)
    dir = dpc_plugin_dir
    files = Dir.glob(File.join(dir, '{init.rb,lib/**/*.rb,app/**/*,assets/**/*}')).select { |f| File.file?(f) }
    assert_includes files.map { |f| File.basename(f) }, 'init.rb'
    hits = files.select { |f| File.read(f).include?('use_default_private_comments') }
    assert_equal ['init.rb'], hits.map { |f| File.basename(f) }
    init = File.read(File.join(dir, 'init.rb'))
    assert_equal 1, init.scan('use_default_private_comments').size
    assert_match(/map\.permission :use_default_private_comments, \{\}/, init)
    assert_no_match(/allowed_to\?\(:use_default_private_comments/, init)
  end

  test 'F07 das Recht ist auch für Rollen ohne Mitgliedschaft wählbar' do
    assert_includes Role.non_member.setable_permissions.map(&:name), PERMISSION
    assert_includes Role.anonymous.setable_permissions.map(&:name), PERMISSION
  end
end
