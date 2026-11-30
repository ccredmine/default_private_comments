# frozen_string_literal: true

require File.expand_path('../test_helper', __dir__)

# F21/F22: Wirkung des Patches am Formular-Builder (LabelledFormBuilderPatch#check_box) auf fremde Checkboxen.
# Früher reichte der Patch beim Aufruf des Originals `options.except(:label)` weiter: die Option :label ging
# verloren und die Beschriftung fiel auf human_attribute_name zurück (alle Checkboxen in
# labelled_form_for/labelled_fields_for-Formularen, auch bei ausgeschaltetem Plugin). Befund Q03 behoben:
# Checkboxen außer issue/private_notes behalten ihr :label wie im Kern.
#
# Rechte der Kern-Fixtures: jsmith (Id 2) ist Manager in Projekt 1 (manage_versions, rename_wiki_pages, manage_wiki,
# manage_repository); admin (Id 1) für Custom Fields.
class LabelSideEffectTest < Redmine::IntegrationTest
  include DefaultPrivateCommentsTestHelper

  def label_text(selector)
    css_select(selector).first&.text.to_s.strip
  end

  def set_language(user_id, lang)
    User.find(user_id).update_column(:language, lang)
  end

  # ---------------------------------------------------------------- F22 Version

  test 'F22 Q03 behoben: Versionsformular (en) zeigt "Default version" wie im Kern' do
    log_user('jsmith', 'jsmith')
    get '/projects/1/versions/new'
    assert_response :success
    assert_select 'input#version_default_project_version[type=checkbox]', 1
    ist = label_text('label[for=version_default_project_version]')
    assert_equal 'Default version', ist
    assert_equal ::I18n.t(:field_default_version, locale: :en), ist
  end

  test 'F22 Q03 behoben: Versionsformular (de) zeigt "Standard-Version" wie im Kern' do
    set_language(2, 'de')
    log_user('jsmith', 'jsmith')
    get '/projects/1/versions/new'
    assert_response :success
    ist = label_text('label[for=version_default_project_version]')
    assert_equal 'Standard-Version', ist
    assert_equal ::I18n.t(:field_default_version, locale: :de), ist
  end

  test 'F22 Q03 behoben: auch mit Plugin aus (enabled=0) zeigt das Versionsformular "Default version"' do
    dpc_settings(enabled: '0')
    log_user('jsmith', 'jsmith')
    get '/projects/1/versions/new'
    assert_equal 'Default version', label_text('label[for=version_default_project_version]')
  end

  # ---------------------------------------------------------------- F22 Wiki umbenennen

  test 'F22 Q03 behoben: Wiki umbenennen (de) zeigt "Hauptseite" wie im Kern' do
    set_language(2, 'de')
    log_user('jsmith', 'jsmith')
    get '/projects/1/wiki/Another_page/rename'
    assert_response :success
    assert_select 'input#wiki_page_is_start_page[type=checkbox]', 1
    ist = label_text('label[for=wiki_page_is_start_page]')
    assert_equal 'Hauptseite', ist
    assert_equal ::I18n.t(:field_start_page, locale: :de), ist
  end

  test 'F22 Q03 behoben: Wiki umbenennen (en) zeigt "Start page" wie im Kern' do
    log_user('jsmith', 'jsmith')
    get '/projects/1/wiki/Another_page/rename'
    assert_equal 'Start page', label_text('label[for=wiki_page_is_start_page]')
    assert_equal 'Start page', ::I18n.t(:field_start_page, locale: :en)
  end

  # ---------------------------------------------------------------- F22 Repository

  test 'F22 Q03 behoben: Repository-Formular (de) zeigt "Haupt-Repository" wie im Kern' do
    set_language(2, 'de')
    log_user('jsmith', 'jsmith')
    get '/projects/1/repositories/new', params: { repository_scm: 'Subversion' }
    assert_response :success
    assert_select 'input#repository_is_default[type=checkbox]', 1
    ist = label_text('label[for=repository_is_default]')
    assert_equal 'Haupt-Repository', ist
    assert_equal ::I18n.t(:field_repository_is_default, locale: :de), ist
  end

  # ---------------------------------------------------------------- F22 Custom Field

  test 'F22 Q03 behoben: Benutzerdefiniertes Feld Text (de) zeigt "Textformatierung" wie im Kern' do
    set_language(1, 'de')
    log_user('admin', 'admin')
    get '/custom_fields/new', params: { type: 'IssueCustomField', custom_field: { field_format: 'text' } }
    assert_response :success
    assert_select 'input#custom_field_text_formatting[type=checkbox]', 1
    ist = label_text('label[for=custom_field_text_formatting]')
    assert_equal 'Textformatierung', ist
    assert_equal ::I18n.t(:setting_text_formatting, locale: :de), ist
  end

  test 'F22 Q03 behoben: Benutzerdefiniertes Feld String (de) zeigt ebenfalls "Textformatierung"' do
    set_language(1, 'de')
    log_user('admin', 'admin')
    get '/custom_fields/new', params: { type: 'IssueCustomField', custom_field: { field_format: 'string' } }
    assert_response :success
    assert_equal 'Textformatierung', label_text('label[for=custom_field_text_formatting]')
  end

  # ---------------------------------------------------------------- F22/F21 nicht betroffen: :no_label und andere Felder

  test 'F22 Checkboxen ohne :label-Option behalten ihre Beschriftung (human_attribute_name wie im Kern)' do
    log_user('jsmith', 'jsmith')
    get '/projects/1/wiki/Another_page/rename'
    assert_equal 'Redirect existing links', label_text('label[for=wiki_page_redirect_existing_links]')
  end

  test 'F22 Haken "Private notes" (:no_label) hat genau ein eigenes Label außerhalb des Builders' do
    log_user('jsmith', 'jsmith')
    get '/issues/1'
    assert_select 'label[for=issue_private_notes]', 1
    assert_select 'label[for=issue_private_notes]', text: 'Private notes'
  end

  # ---------------------------------------------------------------- F21 Zeitbuchung

  test 'F21 Ticketformular: Abschnitt "Zeit buchen" ohne Checkbox, ohne private_notes-Feld' do
    log_user('jsmith', 'jsmith')
    get '/issues/1'
    assert_response :success
    assert_select 'fieldset#log_time input#time_entry_hours', 1
    assert_select 'fieldset#log_time select#time_entry_activity_id', 1
    assert_select 'fieldset#log_time input[type=checkbox]', 0
    assert_select 'fieldset#log_time [name*=private_notes]', 0
    assert_select 'input[name*=private_notes][type=checkbox]', 1
  end

  test 'F21 Zeitbuchungsformular /time_entries/new: keine Checkbox "private_notes"' do
    log_user('jsmith', 'jsmith')
    get '/projects/1/time_entries/new'
    assert_response :success
    assert_select 'input[name*=private_notes]', 0
    assert_select 'input#time_entry_hours', 1
  end
end

# F21/F22 direkt am Builder: Objektname "issue"/Feld "private_notes" wird überstimmt, alles andere nicht.
class LabelledFormBuilderPatchTest < Redmine::HelperTest
  include DefaultPrivateCommentsTestHelper

  def build(object_name, object)
    out = ''.html_safe
    fields_for(object_name, object, builder: Redmine::Views::LabelledFormBuilder) do |f|
      out = yield(f)
    end
    out
  end

  test 'F21 time_entry-Checkbox: kein Eingriff, nicht angehakt, auch wenn @issue gesetzt ist und der Nutzer das Recht hat' do
    User.current = dpc_manager
    @issue = dpc_issue
    html = build(:time_entry, TimeEntry.new) { |f| f.check_box(:comments, no_label: true) }
    assert_select_in html, 'input[type=checkbox]#time_entry_comments', 1
    assert_select_in html, 'input[checked]', 0
  end

  test 'F21 issue-Checkbox anderes Feld (is_private): kein Eingriff durch den Patch' do
    User.current = dpc_manager
    @issue = dpc_issue
    html = build(:issue, dpc_issue) { |f| f.check_box(:is_private, no_label: true) }
    assert_select_in html, 'input[checked]', 0
  end

  test 'F08 Builder: issue/private_notes mit Recht, Plugin an: angehakt (Quelle ist das Objekt des Builders)' do
    User.current = dpc_manager
    html = build(:issue, dpc_issue) { |f| f.check_box(:private_notes, no_label: true) }
    assert_select_in html, 'input#issue_private_notes[checked]', 1
  end

  test 'F08 Q13 behoben: @issue der View spielt keine Rolle, auch ohne @issue wird vorbelegt' do
    User.current = dpc_manager
    @issue = nil
    html = build(:issue, dpc_issue) { |f| f.check_box(:private_notes, no_label: true) }
    assert_select_in html, 'input#issue_private_notes', 1
    assert_select_in html, 'input#issue_private_notes[checked]', 1
  end

  test 'F08 Q13 behoben: maßgeblich ist das Objekt des Builders, nicht ein anderes @issue der View' do
    # Projekt 1 mit Modul, Projekt 5 ohne Modul, project_based=1
    dpc_settings(enabled: '1', project_based: '1')
    dpc_enable_module(dpc_project)
    other = Issue.where(project_id: 5).first
    assert_not_nil other
    User.current = dpc_manager
    assert User.current.allowed_to?(:set_notes_private, other.project)

    @issue = other
    html = build(:issue, dpc_issue) { |f| f.check_box(:private_notes, no_label: true) }
    assert_select_in html, 'input#issue_private_notes[checked]', 1, 'Objekt in Projekt 1 (Modul an) bestimmt'

    @issue = dpc_issue
    html = build(:issue, other) { |f| f.check_box(:private_notes, no_label: true) }
    assert_select_in html, 'input#issue_private_notes[checked]', 0, 'Objekt in Projekt 5 (Modul aus) bestimmt'
  end

  test 'F08 Q13 behoben: Objekt kein Issue (Builder-Name issue): keine Vorbelegung, kein Fehler, Kernverhalten' do
    User.current = dpc_manager
    @issue = dpc_issue
    html = build(:issue, Journal.new) { |f| f.check_box(:private_notes, no_label: true) }
    assert_select_in html, 'input#issue_private_notes', 1
    assert_select_in html, 'input#issue_private_notes[checked]', 0
  end

  test 'F11 Builder: Plugin aus, kein Journal: nicht angehakt (nil)' do
    dpc_settings(enabled: '0')
    User.current = dpc_manager
    html = build(:issue, dpc_issue) { |f| f.check_box(:private_notes, no_label: true) }
    assert_select_in html, 'input#issue_private_notes[checked]', 0
  end

  test 'F12 Builder: ohne Recht (Developer) und Plugin an: nicht angehakt' do
    User.current = dpc_developer
    html = build(:issue, dpc_issue) { |f| f.check_box(:private_notes, no_label: true) }
    assert_select_in html, 'input#issue_private_notes[checked]', 0
  end

  test 'F22 Q03 behoben, Builder: die Option :label (Symbol) bleibt erhalten, Beschriftung wie im Kern' do
    html = build(:version, Version.new) { |f| f.check_box(:default_project_version, label: :field_default_version) }
    assert_select_in html, 'label[for=version_default_project_version]', text: 'Default version'
    assert_no_match(/Default project version/, html)
  end

  test 'F22 Q03 behoben, Builder: ein String als :label bleibt erhalten' do
    html = build(:version, Version.new) { |f| f.check_box(:default_project_version, label: 'Eigener Text') }
    assert_select_in html, 'label[for=version_default_project_version]', text: 'Eigener Text'
  end

  test 'F22 Q03 Builder: ohne :label fällt die Beschriftung wie im Kern auf human_attribute_name zurück' do
    html = build(:version, Version.new) { |f| f.check_box(:default_project_version) }
    assert_select_in html, 'label[for=version_default_project_version]', text: 'Default project version'
  end

  test 'F22 Q03 Builder: Ausgabe mit :label ist gleich der Ausgabe der Original-Methode des Kerns' do
    original = Redmine::Views::LabelledFormBuilder.instance_method(:check_box).super_method
    assert_equal Redmine::Views::LabelledFormBuilder, original.owner
    builder = nil
    fields_for(:version, Version.new, builder: Redmine::Views::LabelledFormBuilder) { |f| builder = f }
    html = original.bind_call(builder, :default_project_version, label: :field_default_version)
    assert_select_in html, 'label[for=version_default_project_version]', text: 'Default version'
    assert_equal html, build(:version, Version.new) { |f| f.check_box(:default_project_version, label: :field_default_version) }
  end

  test 'F22 Q03 Builder: Notizfeld issue/private_notes mit :label wird nicht doppelt beschriftet (Option :label erreicht Rails nicht)' do
    User.current = dpc_manager
    html = build(:issue, dpc_issue) { |f| f.check_box(:private_notes, label: 'Eigener Text') }
    assert_select_in html, 'label[for=issue_private_notes]', text: 'Eigener Text'
    assert_no_match(/label="/, html, 'die Option :label darf nicht als Attribut im input landen')
    assert_select_in html, 'input#issue_private_notes[checked]', 1
  end
end
