# frozen_string_literal: true

require File.expand_path('../test_helper', __dir__)

# F23: assets/javascripts/default_private_comment.js existiert, wird aber von keiner Seite eingebunden.
# Ein Browser- oder Node-Test ist nicht nötig: node ist im Redmine-Image des Teststapels nicht installiert
# (docker/redmine/Dockerfile enthält kein node), und das Verhalten ist vollständig serverseitig im HTML prüfbar
# (Datei nicht verlinkt, Haken kommt aus dem Server-HTML, siehe F08).
# Ist-Verhalten, Befund Q11.
class JavascriptAssetTest < Redmine::IntegrationTest
  include DefaultPrivateCommentsTestHelper

  JS_NAME = 'default_private_comment.js'

  def js_file
    File.join(dpc_plugin_dir, 'assets', 'javascripts', 'default_private_comment.js')
  end

  def plugin_files
    Dir.glob(File.join(dpc_plugin_dir, '{init.rb,lib/**/*,app/**/*,config/**/*}')).select { |f| File.file?(f) }
  end

  test 'F23 Q11 die Datei existiert und setzt bei DOMContentLoaded #issue_private_notes auf checked' do
    assert File.file?(js_file)
    source = File.read(js_file)
    assert_includes source, 'DOMContentLoaded'
    assert_includes source, 'getElementById("issue_private_notes")'
    assert_match(/checkbox\.checked\s*=\s*true/, source)
    assert_match(/if \(checkbox && !checkbox\.checked\)/, source)
  end

  test 'F23 Q11 das Skript ist bedingungslos: keine Prüfung auf Einstellung, Projekt oder Recht' do
    source = File.read(js_file)
    assert_no_match(/enabled|project_based|allowed|module|permission/i, source)
  end

  test 'F23 Q11 kein Plugin-Code bindet die Datei ein (kein javascript_include_tag, kein View-Hook, keine Asset-Regel)' do
    plugin_files.each do |file|
      content = File.read(file)
      assert_not_includes content, JS_NAME, "#{file} verweist auf das Skript"
      assert_no_match(/javascript_include_tag|stylesheet_link_tag|view_layouts_base_html_head|view_issues_(show|form)/, content,
                      "#{file} enthält einen Einbindungspunkt")
    end
    init = File.read(File.join(dpc_plugin_dir, 'init.rb'))
    assert_no_match(/assets|javascripts|\.js\b/, init)
  end

  test 'F23 Q11 Redmine::Hook: nur der Lebenszyklus-Listener ist registriert, kein View-Hook des Plugins' do
    own = Redmine::Hook.listeners.select { |l| l.class.name == 'RedmineDefaultPrivateCommentsHook' }
    assert_equal 1, own.size
    view_hooks = %i[view_layouts_base_html_head view_layouts_base_body_bottom view_issues_show_details_bottom
                    view_issues_form_details_bottom view_issues_edit_notes_bottom]
    view_hooks.each do |hook|
      assert_not_includes Redmine::Hook.hook_listeners(hook).map { |l| l.class.name }, 'RedmineDefaultPrivateCommentsHook'
    end
    assert_equal [:after_plugins_loaded],
                 RedmineDefaultPrivateCommentsHook.public_instance_methods(false) & [:after_plugins_loaded, :view_layouts_base_html_head]
  end

  test 'F23 Q11 Ticketseite, Bearbeiten-Formular, Sammelbearbeitung und Layout verweisen nicht auf das Skript' do
    log_user('jsmith', 'jsmith')
    ['/issues/1', '/issues/1/edit', '/projects/1/issues/new', '/issues/bulk_edit?ids[]=1&ids[]=2', '/projects/1/issues', '/my/page'].each do |path|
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
    assert_not sources.any? { |s| s.include?('plugin_assets/redmine_default_private_comments') }
    assert_not sources.any? { |s| s.include?(JS_NAME) }
  end
end
