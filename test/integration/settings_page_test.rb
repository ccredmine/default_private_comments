# frozen_string_literal: true

require File.expand_path('../test_helper', __dir__)

# F03/F04: Einstellungsseite des Plugins (GET/POST /settings/plugin/redmine_default_private_comments).
# Rollen der Kern-Fixtures: admin (Id 1, Passwort der Fixtures) ist Administrator; jsmith (Id 2) ist Nutzer
# ohne Administratorrecht (Kern: SettingsController hat `require_admin`).
# Alles IST-Verhalten; Q06 (doppelte IDs, feste deutsche Texte) und Q15 (Hinweistexte) sind vermerkt.
class SettingsPageTest < Redmine::IntegrationTest
  include DefaultPrivateCommentsTestHelper

  PATH = '/settings/plugin/redmine_default_private_comments'

  def setup
    super
    dpc_clear_settings
  end

  def post_raw(body)
    post PATH, params: body, headers: { 'CONTENT_TYPE' => 'application/x-www-form-urlencoded' }
  end

  def stored
    Setting.clear_cache
    Setting.plugin_redmine_default_private_comments
  end

  # ---------------------------------------------------------------- F03 Anzeige

  test 'F03 Administrator sieht zwei Checkboxen mit den Vorgaben (aktiviert angehakt, projektbasiert nicht)' do
    log_user('admin', 'admin')
    get PATH
    assert_response :success
    assert_select 'div#settings.plugin-redmine_default_private_comments form' do
      assert_select 'input[type=checkbox][name=?]', 'settings[enabled]', 1
      assert_select 'input[type=checkbox][name=?]', 'settings[project_based]', 1
      assert_select 'input[type=checkbox][name=?][value=?][checked]', 'settings[enabled]', '1', 1
      assert_select 'input[type=checkbox][name=?][checked]', 'settings[project_based]', 0
      assert_select 'input[type=submit]', 1
    end
  end

  test 'F03 Seitenkopf "Plugins > Redmine Default Private Comments" und Knopf Anwenden' do
    log_user('admin', 'admin')
    get PATH
    assert_select 'h2', /Redmine Default Private Comments/
    assert_select 'input[type=submit][value=?]', 'Apply'
  end

  test 'F03 Q06 feste deutsche Texte, unabhängig von der Sprache des Administrators' do
    # Ist-Verhalten, Befund Q06: kein i18n, die Texte stehen fest im Partial
    User.find(1).update_column(:language, 'en')
    log_user('admin', 'admin')
    get PATH
    assert_select 'label[for=settings_enabled]', text: 'Plugin aktivieren'
    assert_select 'label[for=settings_project_based]', text: 'Projektbasierte Aktivierung'
    assert_includes response.body, 'Wenn aktiviert, ist das Plugin aktiv (in jedem Projekt)'
    assert_includes response.body, 'Projektmodul „Default Private Comments“'
  end

  test 'F03 Q06 Q15 Hinweistexte: der erste wiederholt die Beschriftung, der zweite endet ohne Satzzeichen' do
    # Ist-Verhalten, Befund Q15
    log_user('admin', 'admin')
    get PATH
    smalls = css_select('small').map { |e| e.text.squish }
    assert_equal 2, smalls.size
    assert_equal 'Wenn aktiviert, ist das Plugin aktiv (in jedem Projekt)', smalls[0]
    assert smalls[1].end_with?('Nur aktiv wenn das Plugin aktiviert ist')
    assert_not smalls[1].end_with?('.')
  end

  test 'F03 Q06 doppelte IDs: Hidden-Feld und Checkbox tragen settings_enabled bzw. settings_project_based' do
    # Ist-Verhalten, Befund Q06: hidden_field_tag ohne id: nil
    log_user('admin', 'admin')
    get PATH
    assert_select 'input#settings_enabled', 2
    assert_select 'input#settings_project_based', 2
    assert_select 'input#settings_enabled[type=hidden][value=?]', '0', 1
    assert_select 'input#settings_enabled[type=checkbox]', 1
    assert_select 'input#settings_project_based[type=hidden][value=?]', '0', 1
    assert_select 'input#settings_project_based[type=checkbox]', 1
    # das Label zeigt auf die ID, die zweimal vorkommt
    assert_select 'label[for=settings_enabled]', 1
    assert_select 'label[for=settings_project_based]', 1
  end

  test 'F03 gespeicherte Werte statt der Vorgabe: enabled=0 nicht angehakt, project_based=1 angehakt' do
    dpc_settings(enabled: '0', project_based: '1')
    log_user('admin', 'admin')
    get PATH
    assert_select 'input[type=checkbox][name=?][checked]', 'settings[enabled]', 0
    assert_select 'input[type=checkbox][name=?][checked]', 'settings[project_based]', 1
  end

  test 'F03 fehlender Schlüssel enabled im gespeicherten Hash zählt als angehakt, jeder andere Wert als 0 ebenfalls' do
    dpc_store('project_based' => '0')
    log_user('admin', 'admin')
    get PATH
    assert_select 'input[type=checkbox][name=?][checked]', 'settings[enabled]', 1
    dpc_store('enabled' => 'false', 'project_based' => 'true')
    get PATH
    assert_select 'input[type=checkbox][name=?][checked]', 'settings[enabled]', 1
    # project_based: nur genau "1" hakt an
    assert_select 'input[type=checkbox][name=?][checked]', 'settings[project_based]', 0
  end

  # ---------------------------------------------------------------- F03 Zugriff

  test 'F03 anonym wird auf die Anmeldung umgeleitet' do
    get PATH
    assert_response :redirect
    assert_match %r{/login}, response.location
  end

  test 'F03 Nicht-Administrator (jsmith, Manager in Projekt 1) bekommt 403' do
    log_user('jsmith', 'jsmith')
    get PATH
    assert_response :forbidden
  end

  # ---------------------------------------------------------------- F04 Speichern

  test 'F04 beide Haken gesetzt (wie vom Browser: Hidden 0, dann Checkbox 1): gespeichert wird 1/1' do
    log_user('admin', 'admin')
    post_raw 'settings[enabled]=0&settings[enabled]=1&settings[project_based]=0&settings[project_based]=1'
    assert_redirected_to PATH
    assert_equal({ 'enabled' => '1', 'project_based' => '1' }, stored)
  end

  test 'F04 beide Haken entfernt (nur die Hidden-Felder kommen an): gespeichert wird 0/0' do
    log_user('admin', 'admin')
    post PATH, params: { settings: { enabled: '0', project_based: '0' } }
    assert_redirected_to PATH
    assert_equal({ 'enabled' => '0', 'project_based' => '0' }, stored)
  end

  test 'F04 gemischte Kombinationen' do
    log_user('admin', 'admin')
    post PATH, params: { settings: { enabled: '1', project_based: '0' } }
    assert_equal({ 'enabled' => '1', 'project_based' => '0' }, stored)
    post PATH, params: { settings: { enabled: '0', project_based: '1' } }
    assert_equal({ 'enabled' => '0', 'project_based' => '1' }, stored)
  end

  test 'F04 Flash "Successful update" nach dem Redirect' do
    log_user('admin', 'admin')
    post PATH, params: { settings: { enabled: '1', project_based: '0' } }
    assert_redirected_to PATH
    assert_equal 'Successful update.', flash[:notice]
    follow_redirect!
    assert_response :success
    assert_select 'div#flash_notice', text: /Successful update/
  end

  test 'F04 ohne settings-Parameter wird ein leerer Hash gespeichert, danach gelten die Schlüssel als fehlend (aktiv)' do
    # Ist-Verhalten: leerer Hash überschreibt die Vorgabe; enabled_for_project? behandelt fehlende Schlüssel als aktiv
    log_user('admin', 'admin')
    post PATH
    assert_redirected_to PATH
    assert_equal({}, stored)
    assert RedmineDefaultPrivateComments.enabled_for_project?(dpc_project)
    get PATH
    assert_select 'input[type=checkbox][name=?][checked]', 'settings[enabled]', 1
    assert_select 'input[type=checkbox][name=?][checked]', 'settings[project_based]', 0
  end

  test 'F04 beliebige weitere Schlüssel werden ungeprüft mitgespeichert' do
    # Ist-Verhalten des Kerns (settings_controller: params[:settings].permit!)
    log_user('admin', 'admin')
    post PATH, params: { settings: { enabled: '1', project_based: '0', foo: 'bar' } }
    assert_equal({ 'enabled' => '1', 'project_based' => '0', 'foo' => 'bar' }, stored)
  end

  test 'F04 Nicht-Administrator kann nicht speichern (403), anonym wird umgeleitet; nichts gespeichert' do
    post PATH, params: { settings: { enabled: '0', project_based: '1' } }
    assert_response :redirect
    assert_match %r{/login}, response.location
    log_user('jsmith', 'jsmith')
    post PATH, params: { settings: { enabled: '0', project_based: '1' } }
    assert_response :forbidden
    assert_equal 0, Setting.where(name: SETTING_NAME).count
  end

  test 'F04 gespeicherte Einstellung wirkt sofort auf die Aktivierungsregel' do
    log_user('admin', 'admin')
    post PATH, params: { settings: { enabled: '0', project_based: '0' } }
    assert_not RedmineDefaultPrivateComments.enabled_for_project?(dpc_project)
    post PATH, params: { settings: { enabled: '1', project_based: '1' } }
    assert_not RedmineDefaultPrivateComments.enabled_for_project?(dpc_project)
    dpc_enable_module
    assert RedmineDefaultPrivateComments.enabled_for_project?(dpc_project)
  end
end
