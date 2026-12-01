# frozen_string_literal: true

require File.expand_path('../test_helper', __dir__)

# Befund Q01 und Einstellung apply_default_server_side: Mit ausgeschalteter Einstellung (Standard; auch fehlender
# Schlüssel und jeder andere Wert als '1') verhalten sich alle Wege wie vor 0.4.0, also wie der Kern:
#   - REST-API (F19), Mailimport (F18), Sammelbearbeitung (F17), Formular ohne Parameter (F13): öffentlich,
#   - Sammelbearbeitung: Haken nicht vorbelegt, kein versteckter Wert,
#   - nur das Notizformular der Ticketansicht bleibt vorbelegt (F08/F09).
# Dieser Test nutzt nur den Test-Helfer und Kern-Mittel; er ist gegen den Stand 0.3.0/master lauffähig und dort grün
# (Vergleich "Altstand"). Die Gegenstücke mit eingeschalteter Einstellung stehen in other_paths_test.rb.
#
# Jeweils jsmith (Id 2, Manager in Projekt 1, hat set_notes_private); Passwörter sind die der Kern-Fixtures
# (synthetisch). Mail nur über ActionMailer::Base.deliveries (:test).
module ServerSideSettingOffHelper
  # Alle Zustände, in denen die serverseitige Vorbelegung AUS ist: Auslieferung (nichts gespeichert), Bestandsinstallation
  # (Schlüssel fehlt), ausdrücklich '0' und Werte, die nicht '1' sind.
  OFF_STATES = {
    'nichts gespeichert' => ->(t) { t.dpc_clear_settings },
    'Schlüssel fehlt'    => ->(t) { t.dpc_store('enabled' => '1', 'project_based' => '0') },
    'ausdrücklich 0'     => ->(t) { t.dpc_settings(server_side: '0') },
    'leere Zeichenkette' => ->(t) { t.dpc_settings(server_side: '') },
    'true statt "1"'     => ->(t) { t.dpc_settings(server_side: true) }
  }.freeze

  def each_off_state
    OFF_STATES.each do |name, prepare|
      prepare.call(self)
      yield name
    end
  end
end

class ServerSideSettingOffTest < Redmine::IntegrationTest
  include DefaultPrivateCommentsTestHelper
  include ServerSideSettingOffHelper

  def journals_of(issue_id)
    Journal.where(journalized_id: issue_id, journalized_type: 'Issue').order(:id)
  end

  def form_headers
    { 'Content-Type' => 'application/x-www-form-urlencoded' }
  end

  # ---------------------------------------------------------------- F17 Sammelbearbeitung

  test 'Q01 Einstellung aus: GET /issues/bulk_edit zeigt den Haken unbelegt und ohne versteckten Wert (Kern-Markup)' do
    log_user('jsmith', 'jsmith')
    each_off_state do |state|
      get '/issues/bulk_edit', params: { ids: [1, 2] }
      assert_response :success, state
      assert_select 'input#issue_private_notes[type=checkbox]', 1
      assert_select 'input#issue_private_notes[checked]', 0
      assert_select 'input[type=hidden][name=?]', 'issue[private_notes]', 0
    end
  end

  test 'Q01 Einstellung aus: POST /issues/bulk_edit ebenso' do
    log_user('jsmith', 'jsmith')
    dpc_clear_settings
    post '/issues/bulk_edit', params: { ids: [1, 2] }
    assert_response :success
    assert_select 'input#issue_private_notes[type=checkbox]', 1
    assert_select 'input#issue_private_notes[checked]', 0
    assert_select 'input[type=hidden][name=?]', 'issue[private_notes]', 0
  end

  test 'Q01 Einstellung aus: bulk_update mit Notiz ohne private_notes: je Ticket öffentlich' do
    log_user('jsmith', 'jsmith')
    each_off_state do |state|
      assert_difference 'Journal.count', 2 do
        post '/issues/bulk_update', params: { ids: [1, 2], issue: { notes: "Sammelnotiz #{state}" } }
      end
      assert_response :redirect, state
      [1, 2].each do |id|
        journal = journals_of(id).last
        assert_equal "Sammelnotiz #{state}", journal.notes
        assert_equal false, journal.private_notes, state
      end
    end
  end

  test 'Q01 Einstellung aus: bulk_update ohne Notiz (nur Änderung) legt nur ein öffentliches Journal an' do
    log_user('jsmith', 'jsmith')
    dpc_clear_settings
    post '/issues/bulk_update', params: { ids: [1, 2], issue: { priority_id: IssuePriority.find_by!(name: 'High').id } }
    assert_response :redirect
    [1, 2].each do |id|
      assert_equal false, journals_of(id).last.private_notes
      assert_nil journals_of(id).last.notes.presence
    end
  end

  test 'Q01 Einstellung aus: bulk_update mit ausdrücklichem private_notes gilt wie im Kern (1 privat, 0 öffentlich)' do
    log_user('jsmith', 'jsmith')
    dpc_clear_settings
    post '/issues/bulk_update', params: { ids: [1, 2], issue: { notes: 'Ausdrücklich privat', private_notes: '1' } }
    [1, 2].each { |id| assert_equal true, journals_of(id).last.private_notes }
    post '/issues/bulk_update', params: { ids: [1, 2], issue: { notes: 'Ausdrücklich öffentlich', private_notes: '0' } }
    [1, 2].each { |id| assert_equal false, journals_of(id).last.private_notes }
  end

  test 'Q01 Einstellung aus: Formular-Ablauf der Sammelbearbeitung: abgewählter Haken sendet nichts und bleibt öffentlich' do
    log_user('jsmith', 'jsmith')
    dpc_clear_settings
    # Der Kern sendet bei abgewähltem Haken nichts (kein versteckter Wert): kein private_notes im Aufruf
    post '/issues/bulk_update', params: 'ids[]=1&ids[]=2&issue[notes]=Abgew%C3%A4hlt', headers: form_headers
    [1, 2].each { |id| assert_equal false, journals_of(id).last.private_notes }
    # angehakter Haken sendet 1
    post '/issues/bulk_update', params: 'ids[]=1&ids[]=2&issue[notes]=Angehakt&issue[private_notes]=1', headers: form_headers
    [1, 2].each { |id| assert_equal true, journals_of(id).last.private_notes }
  end

  # ---------------------------------------------------------------- F13 Formular

  test 'Q01 Einstellung aus: Aufruf des Bearbeiten-Formulars ganz ohne Parameter private_notes: öffentlich' do
    log_user('jsmith', 'jsmith')
    each_off_state do |state|
      assert_difference 'Journal.count', 1 do
        put '/issues/1', params: { issue: { notes: "Ohne Feld #{state}" } }
      end
      assert_equal false, journals_of(1).last.private_notes, state
    end
  end

  test 'Q01 Einstellung aus: Formular mit versteckter 0 öffentlich, mit Haken (1) privat' do
    log_user('jsmith', 'jsmith')
    dpc_clear_settings
    put '/issues/1', params: 'issue[notes]=Abgew%C3%A4hlt&issue[private_notes]=0', headers: form_headers
    assert_equal false, journals_of(1).last.private_notes
    put '/issues/1', params: 'issue[notes]=Angehakt&issue[private_notes]=0&issue[private_notes]=1', headers: form_headers
    assert_equal true, journals_of(1).last.private_notes
  end

  test 'Q01 Einstellung aus: das Notizformular der Ticketansicht ist weiter vorbelegt (F08/F09)' do
    log_user('jsmith', 'jsmith')
    each_off_state do |state|
      get '/issues/1'
      assert_response :success, state
      assert_select 'input#issue_private_notes[type=checkbox][checked]', 1
    end
  end

  test 'Q01 Einstellung aus: Nutzer ohne Recht set_notes_private (Developer) sieht keinen Haken, Notiz öffentlich' do
    log_user('dlopper', 'foo')
    dpc_clear_settings
    get '/issues/1'
    assert_select 'input#issue_private_notes', 0
    put '/issues/1', params: { issue: { notes: 'Ohne Recht' } }
    assert_equal false, journals_of(1).last.private_notes
  end

  # ---------------------------------------------------------------- F18 Mailimport

  MAIL_TEMPLATE = <<~MAIL
    From: Testnutzer <%<from>s>
    To: redmine@example.test
    Subject: Re: Cannot print recipes
    Message-ID: <dpc-off-%<id>s@example.test>
    In-Reply-To: <redmine.%<klass>s-%<oid>d.20060719210421@example.test>
    Date: Sat, 21 Jun 2008 18:41:39 +0200
    MIME-Version: 1.0
    Content-Type: text/plain; charset=utf-8

    %<body>s
  MAIL

  def import_reply(from:, klass: 'issue', oid: 1, body: 'Antwort per Mail')
    raw = format(MAIL_TEMPLATE, from: from, id: SecureRandom.hex(4), klass: klass, oid: oid, body: body)
    MailHandler.receive(raw, {})
  end

  def with_mail_address(user, address)
    EmailAddress.create!(user: user, address: address, is_default: false)
  end

  test 'Q01 Einstellung aus: Antwortmail auf Ticket und öffentlichen Kommentar: öffentlich' do
    with_mail_address(dpc_manager, 'dpc-manager@example.test')
    assert dpc_manager.allowed_to?(:set_notes_private, dpc_project)
    public_journal = Journal.create!(journalized: dpc_issue, user: dpc_manager, notes: 'Öffentlich', private_notes: false)
    each_off_state do |state|
      ActionMailer::Base.deliveries.clear
      assert_difference 'Journal.count', 1 do
        journal = import_reply(from: 'dpc-manager@example.test', body: "Antwort #{state}")
        assert_kind_of Journal, journal
        assert_equal "Antwort #{state}", journal.notes
        assert_equal false, journal.private_notes, state
      end
      assert_equal false, import_reply(from: 'dpc-manager@example.test', klass: 'journal', oid: public_journal.id).private_notes
      assert_equal :test, ActionMailer::Base.delivery_method
    end
  end

  test 'Q01 Einstellung aus: Antwort auf einen privaten Kommentar wird privat (Kern-Verhalten, unabhängig von der Einstellung)' do
    with_mail_address(dpc_manager, 'dpc-manager@example.test')
    private_journal = Journal.create!(journalized: dpc_issue, user: dpc_manager, notes: 'Intern', private_notes: true)
    dpc_clear_settings
    journal = import_reply(from: 'dpc-manager@example.test', klass: 'journal', oid: private_journal.id)
    assert_equal true, journal.private_notes
  end
end

# F19 REST-API
class ServerSideSettingOffApiTest < Redmine::ApiTest::Base
  include DefaultPrivateCommentsTestHelper
  include ServerSideSettingOffHelper

  def journals_of(issue_id)
    Journal.where(journalized_id: issue_id, journalized_type: 'Issue').order(:id)
  end

  def put_json(body)
    put '/issues/1.json', params:  { issue: body }.to_json,
                          headers: { 'CONTENT_TYPE' => 'application/json' }.merge(credentials('jsmith', 'jsmith'))
  end

  def put_xml(inner)
    put '/issues/1.xml', params:  "<issue>#{inner}</issue>",
                         headers: { 'CONTENT_TYPE' => 'application/xml' }.merge(credentials('jsmith', 'jsmith'))
  end

  test 'Q01 Einstellung aus: PUT /issues/1.json mit notes ohne private_notes: öffentlich' do
    each_off_state do |state|
      assert_difference 'Journal.count', 1 do
        put_json(notes: "API-Notiz #{state}")
      end
      assert_response :no_content, state
      journal = journals_of(1).last
      assert_equal "API-Notiz #{state}", journal.notes
      assert_equal false, journal.private_notes, state
    end
  end

  test 'Q01 Einstellung aus: PUT JSON mit ausdrücklichem private_notes gilt wie im Kern (true privat, false öffentlich)' do
    dpc_clear_settings
    put_json(notes: 'Privat per API', private_notes: true)
    assert_equal true, journals_of(1).last.private_notes
    put_json(notes: 'Öffentlich per API', private_notes: false)
    assert_equal false, journals_of(1).last.private_notes
  end

  test 'Q01 Einstellung aus: PUT /issues/1.xml mit notes ohne private_notes: öffentlich' do
    each_off_state do |state|
      put_xml("<notes>XML-Notiz #{state}</notes>")
      assert_response :no_content, state
      assert_equal false, journals_of(1).last.private_notes, state
    end
  end

  test 'Q01 Einstellung aus: PUT XML mit ausdrücklichem private_notes gilt wie im Kern' do
    dpc_clear_settings
    put_xml('<notes>Privat per XML</notes><private_notes>true</private_notes>')
    assert_equal true, journals_of(1).last.private_notes
    put_xml('<notes>Öffentlich per XML</notes><private_notes>false</private_notes>')
    assert_equal false, journals_of(1).last.private_notes
  end

  test 'Q01 Einstellung aus: GET /issues/1.json?include=journals liefert private_notes je Kommentar (Kern)' do
    dpc_clear_settings
    put_json(notes: 'Eine Notiz')
    get '/issues/1.json?include=journals', headers: credentials('jsmith', 'jsmith')
    assert_response :success
    journals = response_data['issue']['journals']
    assert(journals.all? { |j| j.key?('private_notes') })
    assert_equal false, journals.last['private_notes']
  end
end
