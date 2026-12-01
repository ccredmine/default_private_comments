# frozen_string_literal: true

require File.expand_path('../test_helper', __dir__)

# F03/F04: Einstellungsseite des Plugins (GET/POST /settings/plugin/redmine_default_private_comments).
# Rollen der Kern-Fixtures: admin (Id 1, Passwort der Fixtures) ist Administrator; jsmith (Id 2) ist Nutzer
# ohne Administratorrecht (Kern: SettingsController hat `require_admin`).
# Q06 (doppelte IDs, feste deutsche Texte, Markup) und Q15 (Hinweistexte) sind behoben; die Tests dazu tragen
# 'behoben' im Namen.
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

  test 'F03 Administrator sieht vier Checkboxen mit den Vorgaben (aktiviert angehakt, projektbasiert, Modul für neue Projekte und serverseitig nicht)' do
    log_user('admin', 'admin')
    get PATH
    assert_response :success
    assert_select 'div#settings.plugin-redmine_default_private_comments form' do
      assert_select 'input[type=checkbox][name=?]', 'settings[enabled]', 1
      assert_select 'input[type=checkbox][name=?]', 'settings[project_based]', 1
      assert_select 'input[type=checkbox][name=?]', 'settings[apply_default_server_side]', 1
      assert_select 'input[type=checkbox][name=?]', 'settings[module_for_new_projects]', 1
      assert_select 'input[type=checkbox][name=?][value=?]', 'settings[module_for_new_projects]', '1', 1
      assert_select 'input[type=checkbox][name=?][checked]', 'settings[module_for_new_projects]', 0
      assert_select 'input[type=checkbox][name=?][value=?][checked]', 'settings[enabled]', '1', 1
      assert_select 'input[type=checkbox][name=?][checked]', 'settings[project_based]', 0
      assert_select 'input[type=checkbox][name=?][value=?]', 'settings[apply_default_server_side]', '1', 1
      assert_select 'input[type=checkbox][name=?][checked]', 'settings[apply_default_server_side]', 0
      assert_select 'input[type=submit]', 1
    end
  end

  test 'F03 Seitenkopf "Plugins > Redmine Default Private Comments" und Knopf Anwenden' do
    log_user('admin', 'admin')
    get PATH
    assert_select 'h2', /Redmine Default Private Comments/
    assert_select 'input[type=submit][value=?]', 'Apply'
  end

  GERMAN_WORDS = Regexp.union(
    ['Plugin aktivieren', 'Projektbasierte', 'Projektmodul in neuen', 'Wenn aktiviert', 'Hakt ', 'Notizfeld', 'Projektmodul', 'Sammelbearbeitung',
     'Bearbeiten-Formular', 'Duplikate', 'Recht „', 'angehakt', 'Bestehende Projekte', 'serverseitig', 'Standardmäßig aus',
     'Fristüberwachung', 'Achtung']
  )

  def settings_text
    css_select('div#settings').map(&:text).join(' ').squish
  end

  test 'F03 Q06 behoben: Texte kommen aus der Locale und folgen der Sprache des Administrators (de)' do
    dpc_set_language(1, 'de')
    log_user('admin', 'admin')
    get PATH
    assert_response :success
    assert_select 'label[for=settings_enabled]', text: 'Plugin aktivieren'
    assert_select 'label[for=settings_project_based]', text: 'Projektbasierte Aktivierung'
    assert_select 'label[for=settings_module_for_new_projects]', text: 'Projektmodul in neuen Projekten aktivieren'
    assert_select 'label[for=settings_apply_default_server_side]', text: 'Auch serverseitig vorbelegen'
    assert_select 'input[type=submit][value=?]', 'Anwenden'
    assert_not_includes response.body, 'translation missing'
    assert_not_includes response.body, 'Enable plugin'
    assert_not_includes settings_text, 'Pre-checks'
  end

  test 'F03 Q06 behoben: Texte kommen aus der Locale und folgen der Sprache des Administrators (en), kein deutsches Wort' do
    dpc_set_language(1, 'en')
    log_user('admin', 'admin')
    get PATH
    assert_response :success
    assert_select 'label[for=settings_enabled]', text: 'Enable plugin'
    assert_select 'label[for=settings_project_based]', text: 'Project-based activation'
    assert_select 'label[for=settings_module_for_new_projects]', text: 'Enable the project module in new projects'
    assert_select 'label[for=settings_apply_default_server_side]', text: 'Also apply on the server side'
    assert_not_includes response.body, 'translation missing'
    assert_no_match GERMAN_WORDS, settings_text
  end

  test 'F03 F04 Q06 behoben: auch nach dem Speichern ist die Seite in de und en vollständig lokalisiert' do
    log_user('admin', 'admin')
    { 'de' => 'Erfolgreich aktualisiert', 'en' => 'Successful update' }.each do |lang, flash|
      dpc_set_language(1, lang)
      post PATH, params: { settings: { enabled: '1', project_based: '1', apply_default_server_side: '1' } }
      assert_redirected_to PATH
      follow_redirect!
      assert_response :success
      assert_select 'div#flash_notice', text: /#{flash}/
      assert_not_includes response.body, 'translation missing'
      assert_select 'input[type=checkbox][name=?][checked]', 'settings[project_based]', 1
      assert_select 'input[type=checkbox][name=?][checked]', 'settings[apply_default_server_side]', 1
      assert_no_match GERMAN_WORDS, settings_text if lang == 'en'
      assert_equal 4, css_select('div#settings em.info').size
    end
  end

  test 'F03 Q15 behoben: erster Hinweis erklärt die Wirkung, die weiteren sind vollständige Texte mit Satzzeichen (de)' do
    dpc_set_language(1, 'de')
    log_user('admin', 'admin')
    get PATH
    assert_select 'small', 0
    infos = css_select('div#settings em.info').map { |e| e.text.squish }
    assert_equal 4, infos.size
    assert_includes infos[0], 'Hakt im Notizfeld die Option „Privater Kommentar“ vorab an'
    assert_includes infos[0], 'im Notizfeld der Ticketseite und im Bearbeiten-Formular'
    assert_includes infos[0], 'REST-API, E-Mail-Import, Sammelbearbeitung und automatisch geschlossene Duplikate'
    assert_includes infos[0], 'nur mit der Einstellung „Auch serverseitig vorbelegen“.'
    assert_includes infos[0], 'Recht „Kommentar als privat markieren“'
    assert infos[0].end_with?('.')
    assert_not_equal 'Wenn aktiviert, ist das Plugin aktiv (in jedem Projekt)', infos[0]
    assert infos[1].end_with?('.')
    assert_includes infos[1], 'nur, solange „Plugin aktivieren“ angehakt ist.'
    assert infos[2].end_with?('.')
    assert infos[3].end_with?('.')
  end

  test 'Q01 F03 Hinweis zur serverseitigen Vorbelegung (de): Standard aus, Wege, Recht, Wirkung auf andere Plugins' do
    dpc_set_language(1, 'de')
    log_user('admin', 'admin')
    get PATH
    info = css_select('div#settings em.info')[3].text.squish
    assert info.start_with?('Standardmäßig aus.')
    assert_includes info, 'REST-API, E-Mail-Import, Sammelbearbeitung ohne Angabe und beim Schließen von Duplikaten privat gespeichert'
    assert_includes info, 'Recht „Kommentar als privat markieren“'
    assert_includes info, 'im Sammelbearbeitungsformular ist der Haken dann vorbelegt'
    assert_includes info, 'Andere Plugins sehen solche Notizen dann als privat, z. B. Fristüberwachung und Benachrichtigungen'
    assert_includes info, 'Kunden-Benachrichtigungen entfallen'
    assert_includes info, '„Plugin aktivieren“'
  end

  test 'Q01 F03 Hinweis zur serverseitigen Vorbelegung (en): Standard aus, Wege, Recht, Wirkung auf andere Plugins' do
    dpc_set_language(1, 'en')
    log_user('admin', 'admin')
    get PATH
    info = css_select('div#settings em.info')[3].text.squish
    assert info.start_with?('Off by default.')
    assert_includes info, 'REST API, mail import, bulk edit without a choice and when closing duplicates'
    assert_includes info, 'permission “Set notes as private”'
    assert_includes info, 'the checkbox is then pre-checked'
    assert_includes info, 'other plugins then see such notes as private, e.g. deadline monitoring and notifications'
    assert_includes info, 'customer notifications are not sent'
    assert_includes info, '“Enable plugin”'
  end

  test 'F03 Q04 Q15: der zweite Hinweis nennt, wo das Modul eingeschaltet wird, und verweist auf die Einstellung für neue Projekte (de und en)' do
    log_user('admin', 'admin')
    de = 'Das Modul wird je Projekt unter Projekt → Einstellungen → Module eingeschaltet; neue Projekte erhalten es nur ' \
         'mit der Einstellung „Projektmodul in neuen Projekten aktivieren“ selbsttätig.'
    en = 'The module is enabled per project under Project → Settings → Modules; new projects get it automatically only ' \
         'with the setting “Enable the project module in new projects”.'
    { 'de' => de, 'en' => en }.each do |lang, sentence|
      dpc_set_language(1, lang)
      get PATH
      assert_includes css_select('div#settings em.info')[1].text.squish, sentence
    end
  end

  test 'Q04 F03 Hinweis zur Einstellung für neue Projekte (de und en): Standard aus, Wirkung, wen es trifft' do
    log_user('admin', 'admin')
    dpc_set_language(1, 'de')
    get PATH
    info = css_select('div#settings em.info')[2].text.squish
    assert info.start_with?('Standardmäßig aus.')
    assert_includes info, 'erhält zusammen mit „Projektbasierte Aktivierung“ jedes neu angelegte Projekt das Projektmodul „Default Private Comments“ automatisch'
    assert_includes info, 'die Vorbelegung gilt dann in jedem neuen Projekt, nicht nur in ausgewählten'
    assert_includes info, 'Bestehende Projekte werden nicht verändert.'
    dpc_set_language(1, 'en')
    get PATH
    info = css_select('div#settings em.info')[2].text.squish
    assert info.start_with?('Off by default.')
    assert_includes info, 'together with “Project-based activation”, every newly created project gets the project module “Default Private Comments” automatically'
    assert_includes info, 'the default applies in every new project, not only in selected ones'
    assert_includes info, 'Existing projects are not changed.'
  end

  test 'Q04 F03 Einstellung für neue Projekte: Bestandsinstallation ohne den Schlüssel nicht angehakt; nur der Wert 1 hakt an' do
    dpc_store('enabled' => '1', 'project_based' => '1', 'apply_default_server_side' => '0')
    log_user('admin', 'admin')
    get PATH
    assert_select 'input[type=checkbox][name=?][checked]', 'settings[module_for_new_projects]', 0
    ['true', 'yes', '', 'on', '2'].each do |value|
      dpc_store('enabled' => '1', 'project_based' => '1', 'module_for_new_projects' => value)
      get PATH
      assert_select 'input[type=checkbox][name=?][checked]', 'settings[module_for_new_projects]', 0, "Wert #{value.inspect}"
    end
    dpc_store('enabled' => '1', 'project_based' => '1', 'module_for_new_projects' => '1')
    get PATH
    assert_select 'input[type=checkbox][name=?][checked]', 'settings[module_for_new_projects]', 1
  end

  test 'Q04 F04 Einstellung für neue Projekte: Haken gesetzt speichert 1, Haken entfernt 0, ohne Schlüssel bleibt aus' do
    log_user('admin', 'admin')
    post_raw 'settings[enabled]=1&settings[project_based]=1&settings[module_for_new_projects]=0&settings[module_for_new_projects]=1'
    assert_equal '1', stored['module_for_new_projects']
    assert RedmineDefaultPrivateComments.module_for_new_projects?
    post PATH, params: { settings: { enabled: '1', project_based: '1', module_for_new_projects: '0' } }
    assert_equal '0', stored['module_for_new_projects']
    assert_not RedmineDefaultPrivateComments.module_for_new_projects?
    post PATH, params: { settings: { enabled: '1', project_based: '1' } }
    assert_equal({ 'enabled' => '1', 'project_based' => '1' }, stored)
    assert_not RedmineDefaultPrivateComments.module_for_new_projects?
  end

  test 'F03 Q15 behoben: englischer Hinweis zur Wirkung nennt die Kern-Bezeichnungen der Option und des Rechts' do
    dpc_set_language(1, 'en')
    log_user('admin', 'admin')
    get PATH
    info = css_select('div#settings em.info').first.text.squish
    assert_includes info, 'Pre-checks the option “Private notes” in the notes field'
    assert_includes info, 'permission “Set notes as private”'
    assert_includes info, 'REST API, mail import, bulk edit and automatically closed duplicates'
    assert_includes info, 'only with the setting “Also apply on the server side”.'
  end

  test 'F03 Q06 behoben: keine doppelten IDs, das Hidden-Feld trägt keine ID, das Label zeigt auf die Checkbox' do
    log_user('admin', 'admin')
    get PATH
    assert_select 'input#settings_enabled', 1
    assert_select 'input#settings_project_based', 1
    assert_select 'input#settings_enabled[type=checkbox]', 1
    assert_select 'input#settings_project_based[type=checkbox]', 1
    assert_select 'input#settings_apply_default_server_side', 1
    assert_select 'input#settings_apply_default_server_side[type=checkbox]', 1
    assert_select 'input#settings_module_for_new_projects', 1
    assert_select 'input#settings_module_for_new_projects[type=checkbox]', 1
    assert_select 'input[type=hidden][name=?][value=?]:not([id])', 'settings[module_for_new_projects]', '0', 1
    assert_select 'label[for=settings_module_for_new_projects]', 1
    assert_select 'input[type=hidden][name=?][value=?]:not([id])', 'settings[enabled]', '0', 1
    assert_select 'input[type=hidden][name=?][value=?]:not([id])', 'settings[project_based]', '0', 1
    assert_select 'input[type=hidden][name=?][value=?]:not([id])', 'settings[apply_default_server_side]', '0', 1
    assert_select 'label[for=settings_enabled]', 1
    assert_select 'label[for=settings_project_based]', 1
    assert_select 'label[for=settings_apply_default_server_side]', 1
    ids = css_select('div#settings [id]').map { |e| e['id'] }
    assert_equal ids.uniq, ids, 'doppelte IDs auf der Einstellungsseite'
  end

  test 'F03 Q06 behoben: Markup nach Kernmuster, ein Rahmen box tabular settings mit je einem p, label, Feld und em.info (vier Einträge)' do
    log_user('admin', 'admin')
    get PATH
    assert_select 'div#settings div.box', 1
    assert_select 'div#settings div.box.tabular.settings > p', 4
    assert_select 'div#settings div.box.tabular.settings > p' do |paragraphs|
      paragraphs.each do |p|
        assert_select p, 'label[for]', 1
        assert_select p, 'input[type=checkbox]', 1
        assert_select p, 'em.info', 1
        assert_select p, 'br', 0
      end
    end
  end

  test 'F03 gespeicherte Werte statt der Vorgabe: enabled=0 nicht angehakt, project_based=1 und serverseitig=1 angehakt' do
    dpc_store('enabled' => '0', 'project_based' => '1', 'apply_default_server_side' => '1')
    log_user('admin', 'admin')
    get PATH
    assert_select 'input[type=checkbox][name=?][checked]', 'settings[enabled]', 0
    assert_select 'input[type=checkbox][name=?][checked]', 'settings[project_based]', 1
    assert_select 'input[type=checkbox][name=?][checked]', 'settings[apply_default_server_side]', 1
    dpc_store('enabled' => '0', 'project_based' => '1', 'apply_default_server_side' => '0')
    get PATH
    assert_select 'input[type=checkbox][name=?][checked]', 'settings[apply_default_server_side]', 0
  end

  test 'Q01 F03 Bestandsinstallation ohne den Schlüssel apply_default_server_side: nicht angehakt; nur der Wert 1 hakt an' do
    dpc_store('enabled' => '1', 'project_based' => '0')
    log_user('admin', 'admin')
    get PATH
    assert_response :success
    assert_select 'input[type=checkbox][name=?][checked]', 'settings[apply_default_server_side]', 0
    assert_select 'input[type=checkbox][name=?][checked]', 'settings[enabled]', 1
    ['true', 'yes', '', 'on', '2'].each do |value|
      dpc_store('enabled' => '1', 'project_based' => '0', 'apply_default_server_side' => value)
      get PATH
      assert_select 'input[type=checkbox][name=?][checked]', 'settings[apply_default_server_side]', 0, "Wert #{value.inspect}"
    end
    dpc_store('enabled' => '1', 'project_based' => '0', 'apply_default_server_side' => 1)
    get PATH
    assert_select 'input[type=checkbox][name=?][checked]', 'settings[apply_default_server_side]', 1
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

  test 'Q01 F04 serverseitige Vorbelegung: Haken gesetzt (Hidden 0, dann Checkbox 1) speichert 1, Haken entfernt speichert 0' do
    log_user('admin', 'admin')
    post_raw 'settings[enabled]=0&settings[enabled]=1&settings[project_based]=0&settings[apply_default_server_side]=0&' \
             'settings[apply_default_server_side]=1'
    assert_redirected_to PATH
    assert_equal({ 'enabled' => '1', 'project_based' => '0', 'apply_default_server_side' => '1' }, stored)
    assert RedmineDefaultPrivateComments.server_side_default?
    post PATH, params: { settings: { enabled: '1', project_based: '0', apply_default_server_side: '0' } }
    assert_redirected_to PATH
    assert_equal({ 'enabled' => '1', 'project_based' => '0', 'apply_default_server_side' => '0' }, stored)
    assert_not RedmineDefaultPrivateComments.server_side_default?
    follow_redirect!
    assert_select 'input[type=checkbox][name=?][checked]', 'settings[apply_default_server_side]', 0
  end

  test 'Q01 F04 Speichern ohne den Schlüssel (alte Formularform) lässt die serverseitige Vorbelegung aus' do
    log_user('admin', 'admin')
    post PATH, params: { settings: { enabled: '1', project_based: '1' } }
    assert_equal({ 'enabled' => '1', 'project_based' => '1' }, stored)
    assert_not RedmineDefaultPrivateComments.server_side_default?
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
    assert_not RedmineDefaultPrivateComments.server_side_default?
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
