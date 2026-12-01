# frozen_string_literal: true

require File.expand_path('../test_helper', __dir__)

# F17 (Sammelbearbeitung), F18 (Mailimport), F19 (REST-API): Wege außerhalb des Ticketformulars.
# Befund Q01 behoben: die Vorbelegung gilt serverseitig am Journal (JournalPatch). Eine neue, nicht leere Notiz
# eines Nutzers mit set_notes_private wird privat, wenn das Plugin im Projekt gilt und private_notes nicht
# ausdrücklich übergeben wurde. Ausdrücklich "0"/false oder "1"/true gilt immer. Vor dem Schritt waren diese
# Wege öffentlich (seit Commit c78593a nur Formular-Kosmetik).
#
# Rechte in den Kern-Fixtures: jsmith (Id 2, Manager in Projekt 1) hat set_notes_private; dlopper (Id 3, Developer)
# nicht. Passwörter sind die der Kern-Fixtures (synthetisch). Mail nur über ActionMailer::Base.deliveries (:test).
class OtherPathsTest < Redmine::IntegrationTest
  include DefaultPrivateCommentsTestHelper

  # Die Wege gelten nur mit eingeschalteter Einstellung apply_default_server_side (Q01); "aus" prüft
  # server_side_setting_test.rb.
  setup { dpc_settings }

  def journals_of(issue_id)
    Journal.where(journalized_id: issue_id, journalized_type: 'Issue').order(:id)
  end

  # ---------------------------------------------------------------- F17 Sammelbearbeitung

  # Versteckter Wert 0 vor dem Haken: genau ein Feld mit Wert 0 und der Haken, in dieser Reihenfolge
  def assert_bulk_hidden_zero(present)
    assert_select 'input[type=hidden][name=?][value=?]', 'issue[private_notes]', '0', (present ? 1 : 0)
  end

  test 'F17 Q01 behoben: GET /issues/bulk_edit: Haken "Private notes" angehakt, mit versteckter 0 davor (Plugin an)' do
    log_user('jsmith', 'jsmith')
    get '/issues/bulk_edit', params: { ids: [1, 2] }
    assert_response :success
    assert_select 'input#issue_private_notes[type=checkbox][name=?][checked]', 'issue[private_notes]', 1
    assert_bulk_hidden_zero true
    assert_select 'textarea#notes', 1
    # Reihenfolge: der versteckte Wert steht vor dem Haken, damit der Haken (1) den Wert 0 überstimmt
    html = response.body
    assert_operator html.index('type="hidden" name="issue[private_notes]"') || html.index('name="issue[private_notes]" type="hidden"'),
                    :<, html.index('id="issue_private_notes"')
  end

  test 'F17 Q01 behoben: POST /issues/bulk_edit ebenfalls angehakt' do
    log_user('jsmith', 'jsmith')
    post '/issues/bulk_edit', params: { ids: [1, 2] }
    assert_response :success
    assert_select 'input#issue_private_notes[checked]', 1
    assert_bulk_hidden_zero true
  end

  test 'F17 Sammelbearbeitung mit Plugin aus: Kern-Markup (Haken vorhanden, nicht angehakt, kein versteckter Wert)' do
    dpc_settings(enabled: '0')
    log_user('jsmith', 'jsmith')
    get '/issues/bulk_edit', params: { ids: [1, 2] }
    assert_select 'input#issue_private_notes', 1
    assert_select 'input#issue_private_notes[checked]', 0
    assert_bulk_hidden_zero false
  end

  test 'F17 Sammelbearbeitung bei project_based=1: ohne Projektmodul Kern-Markup, mit Modul angehakt' do
    dpc_settings(enabled: '1', project_based: '1')
    log_user('jsmith', 'jsmith')
    get '/issues/bulk_edit', params: { ids: [1, 2] }
    assert_select 'input#issue_private_notes', 1
    assert_select 'input#issue_private_notes[checked]', 0
    assert_bulk_hidden_zero false
    dpc_enable_module
    get '/issues/bulk_edit', params: { ids: [1, 2] }
    assert_select 'input#issue_private_notes[checked]', 1
    assert_bulk_hidden_zero true
  end

  test 'F17 Sammelbearbeitung über Projekte mit und ohne Vorbelegung: nicht angehakt, aber versteckte 0 (Anzeige = Speicherung)' do
    dpc_settings(enabled: '1', project_based: '1')
    dpc_enable_module(dpc_project)
    other_issue = Issue.where(project_id: 5).first
    assert_not_nil other_issue
    member = Member.find_by!(project_id: 5, user_id: dpc_manager.id)
    member.roles << Role.find(1) unless member.roles.include?(Role.find(1))
    log_user('jsmith', 'jsmith')
    get '/issues/bulk_edit', params: { ids: [1, other_issue.id] }
    assert_response :success
    assert_select 'input#issue_private_notes', 1
    assert_select 'input#issue_private_notes[checked]', 0
    assert_bulk_hidden_zero true
  end

  test 'F17 Q01 Formular-Ablauf: abgewählter Haken sendet nur die 0 und macht die Notiz öffentlich, angehakter bleibt privat' do
    log_user('jsmith', 'jsmith')
    form = { 'Content-Type' => 'application/x-www-form-urlencoded' }
    post '/issues/bulk_update', params: 'ids[]=1&ids[]=2&issue[notes]=Abgew%C3%A4hlt&issue[private_notes]=0', headers: form
    [1, 2].each { |id| assert_equal false, journals_of(id).last.private_notes }
    # wie der Browser bei angehaktem Haken: erst 0 (versteckt), dann 1 (Haken); der letzte Wert gilt
    post '/issues/bulk_update', params: 'ids[]=1&ids[]=2&issue[notes]=Angehakt&issue[private_notes]=0&issue[private_notes]=1', headers: form
    [1, 2].each { |id| assert_equal true, journals_of(id).last.private_notes }
  end

  test 'F17 Sammelbearbeitung ohne Recht set_notes_private (Developer): kein Haken' do
    log_user('dlopper', 'foo')
    get '/issues/bulk_edit', params: { ids: [1, 2] }
    assert_response :success
    assert_select 'input#issue_private_notes', 0
  end

  def bulk_update(user, issue_params, ids: [1, 2])
    log_user(*user) unless @bulk_logged_in # ein Test, ein Nutzer (log_user verlangt eine Sitzung ohne Anmeldung)
    @bulk_logged_in = true
    post '/issues/bulk_update', params: { ids: ids, issue: issue_params }
  end

  test 'F17 Q01 behoben: bulk_update mit Notiz ohne private_notes: Journale privat (Nutzer mit Recht, Plugin an)' do
    assert_difference 'Journal.count', 2 do
      bulk_update(%w[jsmith jsmith], { notes: 'Sammelnotiz vorbelegt' })
    end
    assert_response :redirect
    [1, 2].each do |id|
      journal = journals_of(id).last
      assert_equal 'Sammelnotiz vorbelegt', journal.notes
      assert_equal true, journal.private_notes
    end
  end

  test 'F17 Q01 bulk_update mit private_notes=1: privat' do
    bulk_update(%w[jsmith jsmith], { notes: 'Sammelnotiz privat', private_notes: '1' })
    [1, 2].each { |id| assert_equal true, journals_of(id).last.private_notes }
  end

  test 'F17 Q01 bulk_update mit ausdrücklich private_notes=0: öffentlich' do
    bulk_update(%w[jsmith jsmith], { notes: 'Sammelnotiz öffentlich', private_notes: '0' })
    [1, 2].each { |id| assert_equal false, journals_of(id).last.private_notes }
  end

  test 'F17 Q01 bulk_update ohne Recht set_notes_private (Developer): öffentlich, auch mit private_notes=1' do
    assert_difference 'Journal.count', 2 do
      bulk_update(%w[dlopper foo], { notes: 'Ohne Recht' })
    end
    [1, 2].each { |id| assert_equal false, journals_of(id).last.private_notes }
    bulk_update(%w[dlopper foo], { notes: 'Ohne Recht 1', private_notes: '1' })
    [1, 2].each { |id| assert_equal false, journals_of(id).last.private_notes }
  end

  test 'F17 Q01 bulk_update mit Plugin aus: öffentlich' do
    dpc_settings(enabled: '0')
    bulk_update(%w[jsmith jsmith], { notes: 'Plugin aus' })
    [1, 2].each { |id| assert_equal false, journals_of(id).last.private_notes }
  end

  test 'F17 Q01 bulk_update bei project_based=1: ohne Projektmodul öffentlich, mit Modul privat' do
    dpc_settings(enabled: '1', project_based: '1')
    bulk_update(%w[jsmith jsmith], { notes: 'Ohne Modul' })
    [1, 2].each { |id| assert_equal false, journals_of(id).last.private_notes }
    dpc_enable_module
    bulk_update(%w[jsmith jsmith], { notes: 'Mit Modul' })
    [1, 2].each { |id| assert_equal true, journals_of(id).last.private_notes }
  end

  test 'F17 Q01 bulk_update ohne Notiztext (nur Änderung): Journal öffentlich, ohne Notiz' do
    assert_difference 'Journal.count', 2 do
      bulk_update(%w[jsmith jsmith], { priority_id: '8' })
    end
    [1, 2].each do |id|
      journal = journals_of(id).last
      assert_equal false, journal.private_notes
      assert_nil journal.notes.presence
      assert journal.details.any?
    end
  end

  test 'F17 Q01 bulk_update mit Notiz und Änderung: Änderung öffentlich, Notiz privat (Kern teilt das Journal)' do
    assert_difference 'Journal.count', 4 do
      bulk_update(%w[jsmith jsmith], { notes: 'Notiz zur Änderung', priority_id: '8' })
    end
    [1, 2].each do |id|
      last_two = journals_of(id).last(2)
      assert_equal([false, true], last_two.map(&:private_notes).sort_by { |v| v ? 1 : 0 })
      assert_equal true, last_two.find { |j| j.notes.present? }.private_notes
      assert_equal false, last_two.find { |j| j.details.any? }.private_notes
    end
  end

  test 'F17 Q01 bulk_update: Benachrichtigung zur vorbelegten privaten Notiz geht nicht an Nutzer ohne view_private_notes' do
    ActionMailer::Base.deliveries.clear
    bulk_update(%w[jsmith jsmith], { notes: 'Intern per Sammelbearbeitung' })
    recipients = ActionMailer::Base.deliveries.flat_map { |m| m.bcc.to_a + m.to.to_a + m.cc.to_a }
    assert_not_includes recipients, dpc_developer.mail
    assert_equal :test, ActionMailer::Base.delivery_method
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

  def import_reply(from:, klass: 'issue', oid: 1, body: 'Antwort per Mail', **options)
    raw = format(MAIL_TEMPLATE, from: from, id: SecureRandom.hex(4), klass: klass, oid: oid, body: body)
    MailHandler.receive(raw, options)
  end

  def with_mail_address(user, address)
    EmailAddress.create!(user: user, address: address, is_default: false)
  end

  test 'F18 Q01 behoben: Antwortmail eines berechtigten Nutzers (Plugin an): Journal privat' do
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
    assert_equal true, journal.private_notes
    assert_equal :test, ActionMailer::Base.delivery_method
  end

  test 'F18 Q01 Antwortmail ohne Recht set_notes_private (Developer): öffentlich' do
    with_mail_address(dpc_developer, 'dpc-developer@example.test')
    assert_not dpc_developer.allowed_to?(:set_notes_private, dpc_project)
    journal = import_reply(from: 'dpc-developer@example.test', body: 'Antwort ohne Recht')
    assert_equal dpc_developer, journal.user
    assert_equal false, journal.private_notes
  end

  test 'F18 Q01 Antwortmail mit Plugin aus: öffentlich' do
    dpc_settings(enabled: '0')
    with_mail_address(dpc_manager, 'dpc-manager@example.test')
    journal = import_reply(from: 'dpc-manager@example.test')
    assert_equal false, journal.private_notes
  end

  test 'F18 Q01 Antwortmail bei project_based=1: ohne Projektmodul öffentlich, mit Modul privat' do
    dpc_settings(enabled: '1', project_based: '1')
    with_mail_address(dpc_manager, 'dpc-manager@example.test')
    assert_equal false, import_reply(from: 'dpc-manager@example.test', body: 'Ohne Modul').private_notes
    dpc_enable_module
    assert_equal true, import_reply(from: 'dpc-manager@example.test', body: 'Mit Modul').private_notes
  end

  test 'F18 Q01 Antwortmail ohne Notiztext (nur Schlüsselwort Priority): Journal ohne Notiz, öffentlich' do
    with_mail_address(dpc_manager, 'dpc-manager@example.test')
    journal = import_reply(from: 'dpc-manager@example.test', body: 'Priority: Immediate', allow_override: 'priority')
    assert_kind_of Journal, journal
    assert_nil journal.notes.presence
    assert journal.details.any?
    assert_equal false, journal.private_notes
  end

  test 'F18 Q01 Antwort auf einen öffentlichen Kommentar wird ebenfalls privat (private_notes nicht ausdrücklich gesetzt)' do
    # Über Mail gibt es keinen Weg, ausdrücklich false zu übergeben; "ausdrücklich false" ist am Modell geprüft
    # (journal_patch_test.rb). Antwort auf einen privaten Kommentar bleibt privat (Kern, siehe nächster Test).
    with_mail_address(dpc_manager, 'dpc-manager@example.test')
    public_journal = Journal.create!(journalized: dpc_issue, user: dpc_manager, notes: 'Offen', private_notes: false)
    journal = import_reply(from: 'dpc-manager@example.test', klass: 'journal', oid: public_journal.id)
    assert_equal true, journal.private_notes
  end

  test 'F18 Q01 Mailimport: Benachrichtigung zur privaten Antwort geht nicht an Nutzer ohne view_private_notes' do
    with_mail_address(dpc_manager, 'dpc-manager@example.test')
    ActionMailer::Base.deliveries.clear
    import_reply(from: 'dpc-manager@example.test', body: 'Intern per Mail')
    recipients = ActionMailer::Base.deliveries.flat_map { |m| m.bcc.to_a + m.to.to_a + m.cc.to_a }
    assert_not_includes recipients, dpc_developer.mail
    assert_equal :test, ActionMailer::Base.delivery_method
  end

  test 'F18 Antwort auf einen privaten Kommentar wird privat (Kern-Verhalten, nicht Plugin)' do
    with_mail_address(dpc_manager, 'dpc-manager@example.test')
    private_journal = Journal.create!(journalized: dpc_issue, user: dpc_manager, notes: 'Intern', private_notes: true)
    journal = import_reply(from: 'dpc-manager@example.test', klass: 'journal', oid: private_journal.id)
    assert_kind_of Journal, journal
    assert_equal true, journal.private_notes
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

  setup { dpc_settings }

  def journals_of(issue_id)
    Journal.where(journalized_id: issue_id, journalized_type: 'Issue').order(:id)
  end

  def put_issue(body, user = %w[jsmith jsmith])
    put '/issues/1.json', params:  { issue: body }.to_json,
                          headers: { 'CONTENT_TYPE' => 'application/json' }.merge(credentials(*user))
  end

  test 'F19 Q01 behoben: PUT /issues/1.json mit notes ohne private_notes: Journal privat (Plugin an, Nutzer mit Recht)' do
    assert dpc_manager.allowed_to?(:set_notes_private, dpc_project)
    assert_difference 'Journal.count', 1 do
      put_issue(notes: 'API-Notiz')
    end
    assert_response :no_content
    journal = journals_of(1).last
    assert_equal 'API-Notiz', journal.notes
    assert_equal true, journal.private_notes
  end

  test 'F19 PUT mit private_notes=true: Journal privat (Nutzer mit Recht)' do
    assert_difference 'Journal.count', 1 do
      put_issue(notes: 'Privat per API', private_notes: true)
    end
    assert_response :no_content
    assert_equal true, journals_of(1).last.private_notes
  end

  test 'F19 Q01 PUT mit ausdrücklich private_notes=false: öffentlich' do
    put_issue(notes: 'Öffentlich per API', private_notes: false)
    assert_equal false, journals_of(1).last.private_notes
  end

  test 'F19 Q01 PUT ohne Recht set_notes_private (Developer): öffentlich, auch mit private_notes=true (still ignoriert)' do
    assert_not dpc_developer.allowed_to?(:set_notes_private, dpc_project)
    put_issue({ notes: 'Ohne Recht' }, %w[dlopper foo])
    assert_response :no_content
    assert_equal false, journals_of(1).last.private_notes
    put_issue({ notes: 'Ohne Recht, true', private_notes: true }, %w[dlopper foo])
    journal = journals_of(1).last
    assert_equal 'Ohne Recht, true', journal.notes
    assert_equal false, journal.private_notes
  end

  test 'F19 Q01 PUT mit Plugin aus: öffentlich' do
    dpc_settings(enabled: '0')
    put_issue(notes: 'API-Notiz')
    assert_equal false, journals_of(1).last.private_notes
  end

  test 'F19 Q01 PUT bei project_based=1: ohne Projektmodul öffentlich, mit Modul privat' do
    dpc_settings(enabled: '1', project_based: '1')
    put_issue(notes: 'Ohne Modul')
    assert_equal false, journals_of(1).last.private_notes
    dpc_enable_module
    put_issue(notes: 'Mit Modul')
    assert_equal true, journals_of(1).last.private_notes
  end

  test 'F19 Q01 PUT mit leerer Notiz und Änderung: Journal öffentlich, ohne Notiz (F14)' do
    assert_difference 'Journal.count', 1 do
      put_issue(notes: '', priority_id: 8)
    end
    journal = journals_of(1).last
    assert_equal false, journal.private_notes
    assert_nil journal.notes.presence
    assert journal.details.any?
  end

  test 'F19 Q01 PUT mit Notiz und Änderung: zwei Journale, Notiz privat, Änderung öffentlich' do
    assert_difference 'Journal.count', 2 do
      put_issue(notes: 'Notiz zur Änderung', priority_id: 8)
    end
    last_two = journals_of(1).last(2)
    assert_equal true, last_two.find { |j| j.notes.present? }.private_notes
    assert_equal false, last_two.find { |j| j.details.any? }.private_notes
  end

  test 'F19 Q01 PUT: Benachrichtigung zur vorbelegten privaten Notiz geht nicht an Nutzer ohne view_private_notes' do
    ActionMailer::Base.deliveries.clear
    put_issue(notes: 'Intern per API')
    recipients = ActionMailer::Base.deliveries.flat_map { |m| m.bcc.to_a + m.to.to_a + m.cc.to_a }
    assert_not_includes recipients, dpc_developer.mail
    assert_equal :test, ActionMailer::Base.delivery_method
  end

  test 'F19 POST /issues.json ignoriert private_notes (neues Ticket hat kein Journal)' do
    assert_difference 'Issue.count', 1 do
      assert_no_difference 'Journal.count' do
        post '/issues.json',
             params:  { issue: { project_id: 1, tracker_id: 1, subject: 'API-Ticket', notes: 'x', private_notes: true } }.to_json,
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
    assert(journals.all? { |j| j.key?('private_notes') })
    assert_equal true, journals.last['private_notes']
    assert_equal false, journals.first['private_notes']
  end

  test 'F19 Q01 XML: PUT /issues/1.xml mit notes: privat (wie JSON)' do
    put '/issues/1.xml', params:  '<issue><notes>XML-Notiz</notes></issue>',
                         headers: { 'CONTENT_TYPE' => 'application/xml' }.merge(credentials('jsmith', 'jsmith'))
    assert_response :no_content
    assert_equal true, journals_of(1).last.private_notes
  end
end
