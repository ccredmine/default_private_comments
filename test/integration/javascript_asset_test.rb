# frozen_string_literal: true

require File.expand_path('../test_helper', __dir__)

# F23: Das Skript assets/javascripts/default_private_comment.js wurde von keiner Seite eingebunden und ist entfernt
# (Befund Q11 behoben). Die Tests sichern als Regression, dass es weder die Datei noch einen Verweis darauf gibt und
# dass der Haken ausschließlich aus dem Server-HTML kommt (siehe F08). Ein Browser- oder Node-Test ist nicht nötig:
# das Verhalten ist vollständig im HTML prüfbar.
class JavascriptAssetTest < Redmine::IntegrationTest
  include DefaultPrivateCommentsTestHelper

  JS_NAME = 'default_private_comment.js'

  def plugin_files
    Dir.glob(File.join(dpc_plugin_dir, '{init.rb,lib/**/*,app/**/*,config/**/*}')).select { |f| File.file?(f) }
  end

  test 'F23 Q11 behoben: die Datei und das Verzeichnis assets existieren nicht mehr' do
    assert_not File.exist?(File.join(dpc_plugin_dir, 'assets', 'javascripts', JS_NAME))
    assert_not File.exist?(File.join(dpc_plugin_dir, 'assets')), 'leeres assets-Verzeichnis ist entfernt'
  end

  test 'F23 Q11 Regression: kein Plugin-Code verweist auf ein Skript (kein javascript_include_tag, kein View-Hook, keine Asset-Regel)' do
    plugin_files.each do |file|
      content = File.read(file)
      assert_not_includes content, JS_NAME, "#{file} verweist auf das Skript"
      assert_no_match(/javascript_include_tag|stylesheet_link_tag|view_layouts_base_html_head|view_issues_(show|form)/, content,
                      "#{file} enthält einen Einbindungspunkt")
    end
    init = File.read(File.join(dpc_plugin_dir, 'init.rb'))
    assert_no_match(/assets|javascripts|\.js\b/, init)
  end

  test 'F23 Q11 Redmine::Hook: das Plugin registriert keinen Listener (auch keinen View-Hook)' do
    # Q05: der frühere Lebenszyklus-Listener RedmineDefaultPrivateCommentsHook entfällt
    own_listeners = Redmine::Hook.listeners.select { |l| l.class.name.to_s.start_with?('RedmineDefaultPrivateComments') }
    assert_equal [], own_listeners
    view_hooks = [:view_layouts_base_html_head, :view_layouts_base_body_bottom, :view_issues_show_details_bottom,
                  :view_issues_form_details_bottom, :view_issues_edit_notes_bottom]
    view_hooks.each do |hook|
      assert_not_includes Redmine::Hook.hook_listeners(hook).map { |l| l.class.name }, 'RedmineDefaultPrivateCommentsHook'
    end
  end

  test 'F23 Q11 Ticketseite, Bearbeiten-Formular, Sammelbearbeitung und Layout verweisen nicht auf das Skript' do
    log_user('jsmith', 'jsmith')
    paths = ['/issues/1', '/issues/1/edit', '/projects/1/issues/new', '/issues/bulk_edit?ids[]=1&ids[]=2',
             '/projects/1/issues', '/my/page']
    paths.each do |path|
      get path
      assert_response :success, path
      assert_not_includes response.body, JS_NAME, "#{path} bindet das Skript ein"
      assert_select 'script[src*=default_private]', 0
    end
  end

  test 'F23 Q11 auch mit Plugin aus und projektbasiert mit Modul: keine Einbindung, Haken kommt nur aus dem Server-HTML' do
    log_user('jsmith', 'jsmith')
    dpc_settings(enabled: '1', project_based: '1')
    dpc_enable_module
    get '/issues/1'
    assert_not_includes response.body, JS_NAME
    assert_select 'input#issue_private_notes[checked]', 1
    dpc_settings(enabled: '0')
    get '/issues/1'
    assert_not_includes response.body, JS_NAME
    assert_select 'input#issue_private_notes[checked]', 0
  end

  test 'F23 Q11 Redmine bindet Plugin-Assets nicht von selbst ein: keine Plugin-Datei in den Javascript-Heads' do
    log_user('jsmith', 'jsmith')
    get '/issues/1'
    sources = css_select('script[src]').map { |e| e['src'].to_s }
    assert_not(sources.any? { |s| s.include?('plugin_assets/redmine_default_private_comments') })
    assert_not(sources.any? { |s| s.include?(JS_NAME) })
  end
end
