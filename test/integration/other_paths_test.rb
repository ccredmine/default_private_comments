# frozen_string_literal: true

require File.expand_path('../test_helper', __dir__)

# F17 (Sammelbearbeitung), F18 (Mailimport), F19 (REST-API): Wege, auf denen die Vorbelegung NICHT greift.
# Ist-Verhalten, Befund Q01: seit Commit c78593a ist die Vorbelegung reine Formular-Kosmetik; alle diese Wege
# erzeugen weiter öffentliche Notizen, obwohl das Plugin aktiv ist und der Nutzer das Recht set_notes_private hat.
#
# Rechte in den Kern-Fixtures: jsmith (Id 2, Manager in Projekt 1) hat set_notes_private; dlopper (Id 3, Developer)
# nicht. Passwörter sind die der Kern-Fixtures (synthetisch). Mail nur über ActionMailer::Base.deliveries (:test).
class OtherPathsTest < Redmine::IntegrationTest
  include DefaultPrivateCommentsTestHelper

  def journals_of(issue_id)
    Journal.where(journalized_id: issue_id, journalized_type: 'Issue').order(:id)
  end

  # ---------------------------------------------------------------- F17 Sammelbearbeitung

  test 'F17 Q01 GET /issues/bulk_edit: Haken "Private notes" vorhanden, aber nie angehakt (Plugin an)' do
    log_user('jsmith', 'jsmith')
    get '/issues/bulk_edit', params: { ids: [1, 2] }
    assert_response :success
    assert_select 'input#issue_private_notes[type=checkbox][name=?]', 'issue[private_notes]', 1
    assert_select 'input#issue_private_notes[checked]', 0
    assert_select 'textarea#notes', 1
  end

  test 'F17 Q01 POST /issues/bulk_edit: ebenfalls nie angehakt' do
    log_user('jsmith', 'jsmith')
    post '/issues/bulk_edit', params: { ids: [1, 2] }
    assert_response :success
    assert_select 'input#issue_private_notes', 1
    assert_select 'input#issue_private_notes[checked]', 0
  end

  test 'F17 Sammelbearbeitung mit Plugin aus: gleiches Ergebnis (Haken vorhanden, nicht angehakt)' do
    dpc_settings(enabled: '0')
    log_user('jsmith', 'jsmith')
    get '/issues/bulk_edit', params: { ids: [1, 2] }
    assert_select 'input#issue_private_notes', 1
    assert_select 'input#issue_private_notes[checked]', 0
  end

  test 'F17 Sammelbearbeitung ohne Recht set_notes_private (Developer): kein Haken' do
    log_user('dlopper', 'foo')
    get '/issues/bulk_edit', params: { ids: [1, 2] }
    assert_response :success
    assert_select 'input#issue_private_notes', 0
  end

  test 'F17 Q01 bulk_update mit Notiz ohne private_notes: je Ticket ein öffentliches Journal' do
    log_user('jsmith', 'jsmith')
    assert_difference 'Journal.count', 2 do
      post '/issues/bulk_update', params: { ids: [1, 2], issue: { notes: 'Sammelnotiz öffentlich' } }
    end
    assert_response :redirect
    [1, 2].each do |id|
      journal = journals_of(id).last
      assert_equal 'Sammelnotiz öffentlich', journal.notes
      assert_equal false, journal.private_notes
    end
  end

  test 'F17 Q01 bulk_update mit issue[private_notes]=1: Journale privat (nur wenn der Haken ausdrücklich gesetzt wird)' do
    log_user('jsmith', 'jsmith')
    assert_difference 'Journal.count', 2 do
      post '/issues/bulk_update', params: { ids: [1, 2], issue: { notes: 'Sammelnotiz privat', private_notes: '1' } }
    end
    [1, 2].each do |id|
      journal = journals_of(id).last
      assert_equal 'Sammelnotiz privat', journal.notes
      assert_equal true, journal.private_notes
    end
  end

  test 'F17 bulk_update mit private_notes=1 ohne Recht (Developer) wird still ignoriert: öffentlich' do
    log_user('dlopper', 'foo')
    assert_difference 'Journal.count', 2 do
      post '/issues/bulk_update', params: { ids: [1, 2], issue: { notes: 'Ohne Recht', private_notes: '1' } }
    end
    [1, 2].each { |id| assert_equal false, journals_of(id).last.private_notes }
  end

  # ---------------------------------------------------------------- F18 Mailimport

  MAIL_TEMPLATE = <<~MAIL
    From: Testnutzer <%<from>s>
    To: redmine@example.test
    Subject: Re: Cannot print recipes
    Message-ID: <dpc-test-%<id>s@example.test>
    In-Reply-To: <redmine.%<klass>s-%<oid>d.20060719210421@example.test>
    Date: Sat, 21 Jun 2008 18:41:39 +0200
    MIME-Version: 1.0
    Content-Type: text/plain; charset=utf-8

    %<body>s
  MAIL

  def import_reply(from:, klass: 'issue', oid: 1, body: 'Antwort per Mail')
    raw = format(MAIL_TEMPLATE, from: from, id: SecureRandom.hex(4), klass: klass, oid: oid, body: body)
    MailHandler.receive(raw)
  end

  def with_mail_address(user, address)
    EmailAddress.create!(user: user, address: address, is_default: false)
  end

  test 'F18 Q01 Antwortmail eines berechtigten Nutzers (Plugin an): Journal öffentlich' do
    with_mail_address(dpc_manager, 'dpc-manager@example.test')
    assert dpc_manager.allowed_to?(:set_notes_private, dpc_project)
    ActionMailer::Base.deliveries.clear
    journal = nil
    assert_difference 'Journal.count', 1 do
      journal = import_reply(from: 'dpc-manager@example.test', body: 'Antwort per Mail')
    end
    assert_kind_of Journal, journal
    assert_equal dpc_manager, journal.user
    assert_equal 'Antwort per Mail', journal.notes
    assert_equal false, journal.private_notes
    assert_equal :test, ActionMailer::Base.delivery_method
  end

  test 'F18 Q01 dasselbe mit Plugin aus: ebenfalls öffentlich (das Plugin spielt beim Mailimport keine Rolle)' do
    dpc_settings(enabled: '0')
    with_mail_address(dpc_manager, 'dpc-manager@example.test')
    journal = import_reply(from: 'dpc-manager@example.test')
    assert_equal false, journal.private_notes
  end

  test 'F18 Antwort auf einen privaten Kommentar wird privat (Kern-Verhalten, nicht Plugin)' do
    with_mail_address(dpc_manager, 'dpc-manager@example.test')
    private_journal = Journal.create!(journalized: dpc_issue, user: dpc_manager, notes: 'Intern', private_notes: true)
    journal = import_reply(from: 'dpc-manager@example.test', klass: 'journal', oid: private_journal.id)
    assert_kind_of Journal, journal
    assert_equal true, journal.private_notes
  end

  test 'F18 Antwort auf einen öffentlichen Kommentar bleibt öffentlich' do
    with_mail_address(dpc_manager, 'dpc-manager@example.test')
    public_journal = Journal.create!(journalized: dpc_issue, user: dpc_manager, notes: 'Offen', private_notes: false)
    journal = import_reply(from: 'dpc-manager@example.test', klass: 'journal', oid: public_journal.id)
    assert_equal false, journal.private_notes
  end

  test 'F18 Benachrichtigungen zur importierten Antwort gehen nur in den :test-Versand (keine echte Zustellung)' do
    with_mail_address(dpc_manager, 'dpc-manager@example.test')
    ActionMailer::Base.deliveries.clear
    import_reply(from: 'dpc-manager@example.test')
    assert_equal :test, ActionMailer::Base.delivery_method
    assert_kind_of Array, ActionMailer::Base.deliveries
  end
end

# F19 REST-API
class OtherPathsApiTest < Redmine::ApiTest::Base
  include DefaultPrivateCommentsTestHelper

  def journals_of(issue_id)
    Journal.where(journalized_id: issue_id, journalized_type: 'Issue').order(:id)
  end

  def put_issue(body, user = ['jsmith', 'jsmith'])
    put '/issues/1.json', params: { issue: body }.to_json,
                          headers: { 'CONTENT_TYPE' => 'application/json' }.merge(credentials(*user))
  end

  test 'F19 Q01 PUT /issues/1.json mit notes ohne private_notes: Journal öffentlich (Plugin an, Nutzer mit Recht)' do
    assert dpc_manager.allowed_to?(:set_notes_private, dpc_project)
    assert_difference 'Journal.count', 1 do
      put_issue(notes: 'API-Notiz')
    end
    assert_response :no_content
    journal = journals_of(1).last
    assert_equal 'API-Notiz', journal.notes
    assert_equal false, journal.private_notes
  end

  test 'F19 PUT mit private_notes=true: Journal privat (Nutzer mit Recht)' do
    assert_difference 'Journal.count', 1 do
      put_issue(notes: 'Privat per API', private_notes: true)
    end
    assert_response :no_content
    assert_equal true, journals_of(1).last.private_notes
  end

  test 'F19 PUT mit private_notes=false: öffentlich' do
    put_issue(notes: 'Öffentlich per API', private_notes: false)
    assert_equal false, journals_of(1).last.private_notes
  end

  test 'F19 PUT mit private_notes=true ohne Recht set_notes_private (Developer): still ignoriert, öffentlich' do
    assert_not dpc_developer.allowed_to?(:set_notes_private, dpc_project)
    put_issue({ notes: 'Ohne Recht', private_notes: true }, ['dlopper', 'foo'])
    assert_response :no_content
    journal = journals_of(1).last
    assert_equal 'Ohne Recht', journal.notes
    assert_equal false, journal.private_notes
  end

  test 'F19 Q01 PUT mit Plugin aus: gleiches Ergebnis (öffentlich)' do
    dpc_settings(enabled: '0')
    put_issue(notes: 'API-Notiz')
    assert_equal false, journals_of(1).last.private_notes
  end

  test 'F19 POST /issues.json ignoriert private_notes (neues Ticket hat kein Journal)' do
    assert_difference 'Issue.count', 1 do
      assert_no_difference 'Journal.count' do
        post '/issues.json',
             params: { issue: { project_id: 1, tracker_id: 1, subject: 'API-Ticket', notes: 'x', private_notes: true } }.to_json,
             headers: { 'CONTENT_TYPE' => 'application/json' }.merge(credentials('jsmith', 'jsmith'))
      end
    end
    assert_response :created
    issue = Issue.order(:id).last
    assert_equal 'API-Ticket', issue.subject
    assert_equal 0, issue.journals.count
  end

  test 'F19 GET /issues/1.json?include=journals liefert private_notes je Kommentar' do
    Journal.create!(journalized: dpc_issue, user: dpc_manager, notes: 'Intern', private_notes: true)
    get '/issues/1.json?include=journals', headers: credentials('jsmith', 'jsmith')
    assert_response :success
    journals = response_data['issue']['journals']
    assert journals.all? { |j| j.key?('private_notes') }
    assert_equal true, journals.last['private_notes']
    assert_equal false, journals.first['private_notes']
  end

  test 'F19 XML: PUT /issues/1.xml mit notes: öffentlich' do
    put '/issues/1.xml', params: '<issue><notes>XML-Notiz</notes></issue>',
                         headers: { 'CONTENT_TYPE' => 'application/xml' }.merge(credentials('jsmith', 'jsmith'))
    assert_response :no_content
    assert_equal false, journals_of(1).last.private_notes
  end
end
