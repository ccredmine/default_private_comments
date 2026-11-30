# frozen_string_literal: true

require File.expand_path('../test_helper', __dir__)

# F15 (Zitieren/Antworten) und F20 (Kommentar nachträglich bearbeiten), JournalsController.
#
# Rechte in den Kern-Fixtures: jsmith (Id 2) = Manager in Projekt 1 (add_issue_notes, set_notes_private,
# view_private_notes, edit_issue_notes über Rolle Manager bzw. eigene Notizen). Journal 1 (Ticket 1) stammt
# von Nutzer 1 (admin) und ist öffentlich.
# Das Plugin ändert weder die JS-Antwort des Zitierens noch das Journal-Bearbeitungsformular; der Zustand
# des Hakens im Ticketformular kommt aus dem gerenderten HTML der Seite (F08).
class JournalQuoteTest < Redmine::ControllerTest
  include DefaultPrivateCommentsTestHelper
  include DefaultPrivateCommentsControllerAssertions

  tests JournalsController

  def as(user_id)
    @request.session[:user_id] = user_id
  end

  # Die Kern-Fixtures geben weder Manager noch Developer das Recht edit_issue_notes (Journal#editable_by?);
  # für die Tests zu F20 wird es (nur innerhalb des Tests, Transaktion) vergeben.
  def grant_edit_notes(role_id)
    role = Role.find(role_id)
    role.add_permission!(:edit_issue_notes)
    role.add_permission!(:edit_own_issue_notes)
  end

  def private_journal(user = dpc_manager)
    Journal.create!(journalized: dpc_issue, user: user, notes: 'Vertraulicher Text', private_notes: true)
  end

  def public_journal(user = dpc_manager)
    Journal.create!(journalized: dpc_issue, user: user, notes: 'Offener Text', private_notes: false)
  end

  def unescaped_body
    response.body.gsub('\\"', '"').gsub('\\/', '/').gsub('\\n', "\n")
  end

  # ---------------------------------------------------------------- F15 Zitieren

  test 'F15 Zitieren der Beschreibung (POST /issues/1/quoted, JS): Notizfeld wird gefüllt, kein Zugriff auf den Haken' do
    as 2
    post :new, params: { id: 1 }, xhr: true
    assert_response :success
    assert_equal 'text/javascript', response.media_type
    assert_includes response.body, 'showAndScrollTo("update")'
    assert_includes response.body, "$('#issue_notes')"
    assert_not_includes response.body, 'issue_private_notes'
    assert_not_includes response.body, 'default_private'
  end

  test 'F15 Zitieren eines öffentlichen Kommentars: die JS-Antwort setzt den Haken nicht' do
    as 2
    post :new, params: { id: 1, journal_id: 1 }, xhr: true
    assert_response :success
    assert_includes response.body, 'showAndScrollTo("update")'
    assert_not_includes response.body, 'issue_private_notes'
  end

  test 'F15 Zitieren eines privaten Kommentars: die Kern-JS-Antwort hakt den Haken zusätzlich an' do
    journal = private_journal
    as 2
    post :new, params: { id: 1, journal_id: journal.id }, xhr: true
    assert_response :success
    assert_includes response.body, "$('#issue_private_notes').prop('checked', true);"
    assert_includes unescaped_body, 'Vertraulicher Text'
  end

  test 'F15 die JS-Antwort ist mit Plugin an und aus identisch (das Plugin ändert sie nicht)' do
    as 2
    post :new, params: { id: 1, journal_id: 1 }, xhr: true
    on_public = response.body
    journal = private_journal
    post :new, params: { id: 1, journal_id: journal.id }, xhr: true
    on_private = response.body
    dpc_settings(enabled: '0')
    post :new, params: { id: 1, journal_id: 1 }, xhr: true
    assert_equal on_public, response.body
    post :new, params: { id: 1, journal_id: journal.id }, xhr: true
    assert_equal on_private, response.body
    dpc_settings(enabled: '1', project_based: '1')
    post :new, params: { id: 1, journal_id: 1 }, xhr: true
    assert_equal on_public, response.body
  end

  test 'F15 Haken-Zustand beim Zitieren stammt aus der Seite: Ticketseite angehakt (Plugin an), nicht angehakt (Plugin aus)' do
    # die Ticketseite selbst ist IssuesController; hier nur der Vergleich der Vorbelegung vor dem Klick auf "Zitieren"
    @controller = IssuesController.new
    as 2
    get :show, params: { id: 1 }
    assert_private_notes_checkbox true
    dpc_settings(enabled: '0')
    get :show, params: { id: 1 }
    assert_private_notes_checkbox false
  end

  # ---------------------------------------------------------------- F20 Kommentar bearbeiten

  test 'F20 Bearbeitungsformular eines privaten Kommentars: Checkbox mit gespeichertem Wert angehakt' do
    grant_edit_notes(1)
    journal = private_journal
    as 2
    get :edit, params: { id: journal.id }, xhr: true
    assert_response :success
    body = unescaped_body
    assert_match(/<input[^>]*type="checkbox"[^>]*id="journal_#{journal.id}_private_notes"[^>]*checked/, body)
    assert_includes body, 'name="journal[private_notes]"'
    assert_includes body, 'Vertraulicher Text'
  end

  test 'F20 Bearbeitungsformular eines öffentlichen Kommentars: Checkbox nicht angehakt, keine Vorbelegung (Plugin an)' do
    grant_edit_notes(1)
    journal = public_journal
    as 2
    get :edit, params: { id: journal.id }, xhr: true
    assert_response :success
    body = unescaped_body
    assert_match(/<input[^>]*id="journal_#{journal.id}_private_notes"/, body)
    assert_no_match(/<input[^>]*id="journal_#{journal.id}_private_notes"[^>]*checked/, body)
    assert_includes body, 'Offener Text'
  end

  test 'F20 Bearbeitungsformular ist mit Plugin an und aus gleich (JournalPatch greift hier nicht)' do
    grant_edit_notes(1)
    journal = public_journal
    as 2
    get :edit, params: { id: journal.id }, xhr: true
    normalize = ->(body) { body.gsub(/journal-\d+-form-[0-9a-f]+/, 'journal-form-X') }
    with_plugin = normalize.call(response.body)
    dpc_settings(enabled: '0')
    get :edit, params: { id: journal.id }, xhr: true
    assert_equal with_plugin, normalize.call(response.body)
  end

  test 'F20 Speichern über PUT /journals/:id ändert private_notes nach dem Formularwert' do
    grant_edit_notes(1)
    journal = public_journal
    as 2
    put :update, params: { id: journal.id, journal: { notes: 'Offener Text', private_notes: '1' } }, xhr: true
    assert_response :success
    assert_equal true, journal.reload.private_notes
    put :update, params: { id: journal.id, journal: { notes: 'Offener Text', private_notes: '0' } }, xhr: true
    assert_equal false, journal.reload.private_notes
  end

  test 'F20 ohne Recht set_notes_private (Developer) fehlt die Checkbox im Bearbeitungsformular' do
    grant_edit_notes(2)
    journal = public_journal(User.find(3))
    as 3
    get :edit, params: { id: journal.id }, xhr: true
    assert_response :success
    assert_not_includes unescaped_body, "journal_#{journal.id}_private_notes"
    assert_includes unescaped_body, 'Offener Text'
  end
end
