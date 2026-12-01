# frozen_string_literal: true

# Lädt Redmines Test-Helfer; die Tests laufen mit
#   bundle exec rake redmine:plugins:test NAME=redmine_default_private_comments
#
# Der Kern-Helfer lädt alle Kern-Fixtures (`fixtures :all`), deshalb braucht dieses Plugin keine eigene
# Fixture-Liste. Alle Daten sind synthetisch (Kern-Fixtures); eigene Adressen nur unter example.test.
require File.expand_path('../../../test/test_helper', __dir__)

# Die Mail-Sperre kommt aus dem Test-Helfer der Basis: beim Laden stellt er die Zustellung auf :test,
# erlaubt perform_deliveries und leert deliveries. Die Tests schicken keine Mail (nur
# ActionMailer::Base.deliveries). RedmineBaseTestHelper wird bewusst nicht in Testklassen eingebunden.
require File.join(Redmine::Plugin.find(:ccredmine_base).directory, 'test/support/redmine_base_test_helper')

# Gemeinsame Hilfen der Bestandstests (Schritt 1: halten das heutige Verhalten fest).
#
# Rollen der Kern-Fixtures (test/fixtures/roles.yml, members.yml):
#   Projekt 1 (eCookbook):  jsmith (Id 2) = Manager   -> hat set_notes_private, view_private_notes
#                           dlopper (Id 3) = Developer -> hat add_issue_notes, aber NICHT set_notes_private
#   Ticket 1 (Status Neu) und Ticket 2 (Status Zugewiesen) liegen in Projekt 1.
module DefaultPrivateCommentsTestHelper
  PLUGIN_ID = :redmine_default_private_comments
  SETTING_NAME = 'plugin_redmine_default_private_comments'
  MODULE_NAME = :default_private_comments
  PERMISSION = :use_default_private_comments

  def self.included(base)
    base.setup { dpc_clear_settings }
    base.teardown do
      dpc_clear_settings
      User.current = nil
      ::I18n.locale = 'en' # rubocop:disable Rails/I18nLocaleAssignment -- Teardown, kein Block möglich
    end
  end

  # Setzt die Sprache eines Benutzers (Kern-Fixtures) über den regulären Speicherweg.
  def dpc_set_language(user_id, lang)
    User.find(user_id).update!(language: lang)
  end

  # Speichert den Einstellungs-Hash genau so, wie er übergeben wird (auch unvollständig).
  def dpc_store(hash)
    Setting.plugin_redmine_default_private_comments = hash
  end

  # Speichert alle vier Schlüssel. server_side ('apply_default_server_side', Befund Q01) und new_project_module
  # ('module_for_new_projects', Befund Q04) sind hier eingeschaltet, weil die meisten Tests diese Wege prüfen; der
  # Auslieferungszustand und "aus" stehen in den Tests mit "Q01 Einstellung aus" bzw. "Q04 Vorgabe aus"
  # (server_side: '0', new_project_module: '0' oder dpc_clear_settings).
  def dpc_settings(enabled: '1', project_based: '0', server_side: '1', new_project_module: '1')
    dpc_store('enabled' => enabled, 'project_based' => project_based, 'apply_default_server_side' => server_side,
              'module_for_new_projects' => new_project_module)
  end

  # Zurück in den Auslieferungszustand: nichts gespeichert, es gilt die Vorgabe aus init.rb
  # ({'enabled'=>'1','project_based'=>'0','apply_default_server_side'=>'0','module_for_new_projects'=>'0'}).
  def dpc_clear_settings
    Setting.where(name: SETTING_NAME).delete_all
    Setting.clear_cache
  end

  def dpc_plugin
    Redmine::Plugin.find(PLUGIN_ID)
  end

  def dpc_plugin_dir
    dpc_plugin.directory
  end

  def dpc_manager
    User.find(2)
  end

  def dpc_developer
    User.find(3)
  end

  def dpc_project
    Project.find(1)
  end

  def dpc_issue
    Issue.find(1)
  end

  def dpc_enable_module(project = dpc_project)
    project.enable_module!(MODULE_NAME)
    project.reload
  end

  def dpc_disable_module(project = dpc_project)
    project.disable_module!(MODULE_NAME)
    project.reload
  end

  def dpc_last_journal(issue)
    Journal.where(journalized_id: issue.id, journalized_type: 'Issue').order(:id).last
  end
end

# Wie Redmine::ControllerTest, mit Einstellungs-Aufräumen und den gemeinsamen Hilfen.
module DefaultPrivateCommentsControllerAssertions
  # Genau ein Haken "Privater Kommentar" im Formular; angehakt oder nicht.
  def assert_private_notes_checkbox(checked)
    assert_select 'input#issue_private_notes[type=checkbox]', 1
    assert_select 'input#issue_private_notes[checked]', (checked ? 1 : 0)
  end

  def assert_no_private_notes_checkbox
    assert_select 'input#issue_private_notes', 0
  end
end
