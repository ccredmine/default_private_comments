# frozen_string_literal: true

require File.expand_path('../test_helper', __dir__)

# Befund Q04 (F05/F06): Neue Projekte erhalten das Projektmodul default_private_comments nur mit der Einstellung
# module_for_new_projects (Vorgabe aus, wie im Altstand 0.3.0), solange das Plugin global an ist und project_based=1
# gilt. dpc_settings schaltet die Einstellung ein; die Tests mit "Vorgabe aus" speichern sie ausdrücklich aus oder gar
# nicht. Bestehende Projekte bleiben unverändert; ausdrückliche Modulwahl und Projektkopien behalten ihre Auswahl.
class ProjectPatchTest < ActiveSupport::TestCase
  include DefaultPrivateCommentsTestHelper

  def module_names(project)
    project.enabled_module_names
  end

  test 'F02 Q04: ProjectPatch ist per prepend an Project gehängt' do
    assert_includes Project.ancestors, RedmineDefaultPrivateComments::Patches::ProjectPatch
    assert_operator Project.ancestors.index(RedmineDefaultPrivateComments::Patches::ProjectPatch), :<, Project.ancestors.index(Project)
  end

  test 'Q04 Vorgabe aus: project_based=1, aber Einstellung ausgeschaltet oder ohne Schlüssel (Bestandsinstallation): kein Modul wie im Altstand' do
    dpc_settings(enabled: '1', project_based: '1', new_project_module: '0')
    assert_not RedmineDefaultPrivateComments.module_for_new_projects?
    assert_not RedmineDefaultPrivateComments.module_default_for_new_projects?
    assert_not_includes module_names(Project.new), 'default_private_comments'
    project = Project.create!(name: 'dpc Q04 alt', identifier: 'dpc-q04-alt')
    assert_not Project.find(project.id).module_enabled?(MODULE_NAME)
    assert_not RedmineDefaultPrivateComments.enabled_for_project?(Project.find(project.id))
    dpc_store('enabled' => '1', 'project_based' => '1') # Bestandsinstallation: Schlüssel fehlt
    assert_not_includes module_names(Project.new), 'default_private_comments'
    dpc_store('enabled' => '1', 'project_based' => '1', 'apply_default_server_side' => '1')
    assert_not_includes module_names(Project.new), 'default_private_comments'
    ['true', 'yes', '', 'on', '2', 'nil'].each do |value|
      dpc_store('enabled' => '1', 'project_based' => '1', 'module_for_new_projects' => value)
      assert_not_includes module_names(Project.new), 'default_private_comments', "Wert #{value.inspect}"
    end
  end

  test 'Q04 Vorgabe aus: der Auslieferungszustand und die Vorgabewerte enthalten module_for_new_projects mit 0' do
    assert_equal '0', RedmineDefaultPrivateComments::Settings::DEFAULTS['module_for_new_projects']
    assert_equal '0', Setting.plugin_redmine_default_private_comments['module_for_new_projects']
    assert_not RedmineDefaultPrivateComments.module_for_new_projects?
  end

  test 'Q04 Einstellung an: Einstellung allein genügt nicht, project_based und enabled müssen mitgelten' do
    dpc_settings(enabled: '1', project_based: '0', new_project_module: '1')
    assert_not_includes module_names(Project.new), 'default_private_comments'
    dpc_settings(enabled: '0', project_based: '1', new_project_module: '1')
    assert_not_includes module_names(Project.new), 'default_private_comments'
  end

  test 'Q04 project_based=1 und enabled=1 und Einstellung an: Project.new hat das Modul zusätzlich zu den Standardmodulen' do
    dpc_settings(enabled: '1', project_based: '1')
    names = module_names(Project.new)
    assert_includes names, 'default_private_comments'
    Setting.default_projects_modules.each { |name| assert_includes names, name }
  end

  test 'Q04 Einstellung an: das Modul bleibt nach dem Speichern und beim Neuladen erhalten' do
    dpc_settings(enabled: '1', project_based: '1')
    project = Project.create!(name: 'dpc Q04 neu', identifier: 'dpc-q04-neu')
    assert Project.find(project.id).module_enabled?(MODULE_NAME)
    assert RedmineDefaultPrivateComments.enabled_for_project?(Project.find(project.id))
  end

  test 'Q04 project_based=0: neues Projekt ohne Modul (Vorbelegung gilt ohnehin überall)' do
    dpc_settings(enabled: '1', project_based: '0')
    assert_not_includes module_names(Project.new), 'default_private_comments'
  end

  test 'Q04 enabled=0: neues Projekt ohne Modul, auch bei project_based=1' do
    dpc_settings(enabled: '0', project_based: '1')
    assert_not_includes module_names(Project.new), 'default_private_comments'
  end

  test 'Q04 Auslieferungszustand (nichts gespeichert): neues Projekt ohne Modul' do
    assert_not_includes module_names(Project.new), 'default_private_comments'
  end

  test 'Q04 ausdrücklich übergebene Module gelten unverändert (Auswahl ohne das Modul bleibt ohne)' do
    dpc_settings(enabled: '1', project_based: '1')
    project = Project.new(enabled_module_names: %w[issue_tracking wiki])
    assert_equal %w[issue_tracking wiki].sort, module_names(project).sort
    project = Project.new('enabled_module_names' => [])
    assert_equal [], module_names(project)
  end

  test 'Q04 Zuweisung nach dem Anlegen (Formular/API) ersetzt die Vorgabe vollständig' do
    dpc_settings(enabled: '1', project_based: '1')
    project = Project.new
    project.safe_attributes = { 'enabled_module_names' => %w[issue_tracking] }
    assert_equal ['issue_tracking'], module_names(project)
  end

  test 'Q04 Projektkopie behält die Module des Quellprojekts (kein Modul hinzugefügt)' do
    dpc_settings(enabled: '1', project_based: '1')
    assert_not dpc_project.module_enabled?(MODULE_NAME)
    copy = Project.copy_from(dpc_project)
    assert_equal dpc_project.enabled_module_names.sort, module_names(copy).sort
    dpc_enable_module
    copy = Project.copy_from(dpc_project)
    assert_includes module_names(copy), 'default_private_comments'
  end

  test 'Q04 bestehende Projekte werden nicht verändert (keine Migration, auch nicht beim Neuladen)' do
    dpc_settings(enabled: '1', project_based: '1')
    assert_not Project.find(1).module_enabled?(MODULE_NAME)
    assert_not Project.find(2).module_enabled?(MODULE_NAME)
    assert_equal 0, EnabledModule.where(name: 'default_private_comments').count
  end

  test 'Q04 die Einstellung default_projects_modules des Kerns bleibt unangetastet' do
    dpc_settings(enabled: '1', project_based: '1')
    assert_not_includes Setting.default_projects_modules, 'default_private_comments'
  end
end

# Anlegen über den Controller (Administrator): Formular und Speichern
class ProjectPatchControllerTest < Redmine::ControllerTest
  include DefaultPrivateCommentsTestHelper

  tests ProjectsController

  setup { @request.session[:user_id] = 1 }

  test 'Q04 Vorgabe aus: GET /projects/new zeigt das Modul bei project_based=1 nicht vorangekreuzt, POST ohne Angabe legt kein Modul an' do
    dpc_settings(enabled: '1', project_based: '1', new_project_module: '0')
    get :new
    assert_response :success
    assert_select 'input[name=?][value=default_private_comments]', 'project[enabled_module_names][]', 1
    assert_select 'input[name=?][value=default_private_comments][checked=checked]', 'project[enabled_module_names][]', 0
    post :create, params: { project: { name: 'dpc Q04 vorgabe', identifier: 'dpc-q04-v' } }
    assert_not Project.find_by!(identifier: 'dpc-q04-v').module_enabled?(MODULE_NAME)
  end

  test 'Q04 GET /projects/new zeigt das Modul bei project_based=1 und eingeschalteter Einstellung vorangekreuzt' do
    dpc_settings(enabled: '1', project_based: '1')
    get :new
    assert_response :success
    assert_select 'input[name=?][value=default_private_comments][checked=checked]', 'project[enabled_module_names][]', 1
  end

  test 'Q04 GET /projects/new bei project_based=0: Modul nicht vorangekreuzt' do
    dpc_settings(enabled: '1', project_based: '0')
    get :new
    assert_response :success
    assert_select 'input[name=?][value=default_private_comments]', 'project[enabled_module_names][]', 1
    assert_select 'input[name=?][value=default_private_comments][checked=checked]', 'project[enabled_module_names][]', 0
  end

  test 'Q04 POST /projects ohne Modulangabe (project_based=1): Projekt hat das Modul' do
    dpc_settings(enabled: '1', project_based: '1')
    assert_difference 'Project.count', 1 do
      post :create, params: { project: { name: 'dpc Q04 ohne Angabe', identifier: 'dpc-q04-a' } }
    end
    assert Project.find_by!(identifier: 'dpc-q04-a').module_enabled?(MODULE_NAME)
  end

  test 'Q04 POST /projects mit abgewähltem Modul (Admin wählt ausdrücklich): Projekt bleibt ohne Modul' do
    dpc_settings(enabled: '1', project_based: '1')
    post :create, params: { project: { name: 'dpc Q04 abgewählt', identifier: 'dpc-q04-b',
                                       enabled_module_names: %w[issue_tracking] } }
    assert_not Project.find_by!(identifier: 'dpc-q04-b').module_enabled?(MODULE_NAME)
  end

  test 'Q04 POST /projects mit project_based=0: kein Modul' do
    dpc_settings(enabled: '1', project_based: '0')
    post :create, params: { project: { name: 'dpc Q04 nicht projektbasiert', identifier: 'dpc-q04-c' } }
    assert_not Project.find_by!(identifier: 'dpc-q04-c').module_enabled?(MODULE_NAME)
  end
end
