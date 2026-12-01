# frozen_string_literal: true

require File.expand_path('../test_helper', __dir__)

# Einstellung apply_default_server_side (Befund Q01): Die serverseitige Vorbelegung "privat" gilt nur, wenn der
# Wert '1' gespeichert ist. Standard ist aus; ein fehlender Schlüssel (Bestandsinstallation) und jeder andere Wert heißt aus.
#
# ServerSideSettingTest prüft die Plugin-Interna (server_side_default?, Settings, DEFAULTS, init.rb, JournalPatch);
# diese Tests gibt es im Altstand nicht. ServerSideSettingOffModelsTest nutzt nur Kern-Mittel und ist dort lauffähig
# (Vergleich "Altstand"): Notizen über init_journal, Duplikate schließen und Commit-Referenz bleiben öffentlich.
class ServerSideSettingTest < ActiveSupport::TestCase
  include DefaultPrivateCommentsTestHelper

  def server_side?
    RedmineDefaultPrivateComments.server_side_default?
  end

  # ---------------------------------------------------------------- Lesen der Einstellung

  test 'Q01 Einstellung aus: nichts gespeichert (Auslieferung): serverseitige Vorbelegung aus' do
    assert_equal 0, Setting.where(name: SETTING_NAME).count
    assert_equal '0', RedmineDefaultPrivateComments::Settings['apply_default_server_side']
    assert_not server_side?
  end

  test 'Q01 Einstellung aus: Bestandsinstallation ohne den Schlüssel (nur enabled und project_based gespeichert)' do
    dpc_store('enabled' => '1', 'project_based' => '0')
    assert_equal({ 'enabled' => '1', 'project_based' => '0' }, Setting.plugin_redmine_default_private_comments)
    assert_equal '0', RedmineDefaultPrivateComments::Settings['apply_default_server_side']
    assert_not server_side?
    assert_equal '0', RedmineDefaultPrivateComments::Settings.all['apply_default_server_side']
  end

  test 'Q01 Einstellung aus: leerer oder fehlender Einstellungs-Hash' do
    dpc_store({})
    assert_not server_side?
    Setting.stubs(:plugin_redmine_default_private_comments).returns(nil)
    assert_not server_side?
  end

  test 'Q01 Einstellung aus: nur der Wert 1 (Zeichenkette) schaltet ein, jeder andere Wert heißt aus' do
    [nil, '', '0', '2', 'true', 'on', ' 1', 0, false, true].each do |value|
      dpc_settings(server_side: value)
      assert_not server_side?, "#{value.inspect} darf nicht einschalten"
    end
    dpc_settings(server_side: '1')
    assert server_side?
  end

  test 'Q01 Einstellung an: Zahl 1 wird wie die Zeichenkette 1 gelesen (to_s)' do
    dpc_settings(server_side: 1)
    assert server_side?
  end

  test 'Q01 Einstellung an hängt nicht von enabled und project_based ab (die Regel enabled_for_project? bleibt davor)' do
    dpc_settings(enabled: '0', server_side: '1')
    assert server_side?
    assert_not RedmineDefaultPrivateComments.enabled_for_project?(dpc_project)
    dpc_settings(enabled: '1', project_based: '1', server_side: '1')
    assert server_side?
    assert_not RedmineDefaultPrivateComments.enabled_for_project?(dpc_project)
  end

  test 'Q01 Einstellung: die Einstellungen sind unabhängig, die anderen Schlüssel behalten ihre Werte' do
    dpc_settings(enabled: '0', project_based: '1', server_side: '0')
    assert_not RedmineDefaultPrivateComments.globally_enabled?
    assert RedmineDefaultPrivateComments.project_based?
    assert_not server_side?
  end

  # ---------------------------------------------------------------- Vorgaben

  test 'Q01 Einstellung: DEFAULTS und init.rb haben den Schlüssel mit dem Wert 0' do
    defaults = RedmineDefaultPrivateComments::Settings::DEFAULTS
    assert defaults.frozen?
    assert_equal '0', defaults['apply_default_server_side']
    assert_equal %w[enabled project_based apply_default_server_side module_for_new_projects], defaults.keys
    assert_equal defaults, dpc_plugin.settings[:default]
    assert_match(/Settings::DEFAULTS/, File.read(File.join(dpc_plugin_dir, 'init.rb')))
  end

  test 'Q01 Einstellung: der Auslieferungszustand von Redmine enthält den Schlüssel mit 0' do
    assert_equal '0', Setting.plugin_redmine_default_private_comments['apply_default_server_side']
  end

  test 'Q01 Einstellung: der Helfer dpc_settings speichert alle vier Schlüssel, server_side ist standardmäßig an' do
    dpc_settings
    assert_equal({ 'enabled' => '1', 'project_based' => '0', 'apply_default_server_side' => '1', 'module_for_new_projects' => '1' },
                 Setting.plugin_redmine_default_private_comments)
    dpc_settings(server_side: '0')
    assert_equal '0', Setting.plugin_redmine_default_private_comments['apply_default_server_side']
  end

  # ---------------------------------------------------------------- JournalPatch

  def new_journal(user = dpc_manager)
    Journal.new(journalized: dpc_issue, user: user, notes: 'Notiz')
  end

  test 'Q01 Einstellung aus: default_private_notes? ist false, auch für berechtigten Nutzer und aktives Plugin' do
    dpc_settings(server_side: '0')
    assert RedmineDefaultPrivateComments.enabled_for_project?(dpc_project)
    assert dpc_manager.allowed_to?(:set_notes_private, dpc_project)
    journal = new_journal
    assert_not journal.default_private_notes?
    journal.apply_default_private_notes
    assert_not journal.private_notes_explicit?
    assert_equal false, journal.private_notes
  end

  test 'Q01 Einstellung an: default_private_notes? ist true, Gegenprobe zu den Tests mit ausgeschalteter Einstellung' do
    dpc_settings(server_side: '1')
    assert new_journal.default_private_notes?
    assert_not new_journal(dpc_developer).default_private_notes?
  end

  test 'Q01 Einstellung aus: Journal.create! ohne private_notes bleibt öffentlich, mit true privat' do
    dpc_clear_settings
    assert_equal false, Journal.create!(journalized: dpc_issue, user: dpc_manager, notes: 'Ohne').private_notes
    assert_equal true, Journal.create!(journalized: dpc_issue, user: dpc_manager, notes: 'Mit', private_notes: true).private_notes
  end
end

# Nur Kern-Mittel: dieselben Aussagen wie im Altstand (ohne serverseitigen Eingriff).
class ServerSideSettingOffModelsTest < ActiveSupport::TestCase
  include DefaultPrivateCommentsTestHelper

  OFF_STATES = {
    'nichts gespeichert' => ->(t) { t.dpc_clear_settings },
    'Schlüssel fehlt'    => ->(t) { t.dpc_store('enabled' => '1', 'project_based' => '0') },
    'ausdrücklich 0'     => ->(t) { t.dpc_settings(server_side: '0') }
  }.freeze

  def each_off_state
    OFF_STATES.each do |name, prepare|
      prepare.call(self)
      yield name
    end
  end

  def journals_of(issue_id)
    Journal.where(journalized_id: issue_id, journalized_type: 'Issue').order(:id)
  end

  # Legt eine Notiz wie die Kernwege an (init_journal, optional private_notes, save).
  def add_note(issue_id, user, notes, **opts)
    issue = Issue.find(issue_id)
    issue.init_journal(user, notes)
    issue.private_notes = opts[:private_notes] if opts.key?(:private_notes)
    issue.save!
    journals_of(issue_id).last
  end

  test 'Q01 Einstellung aus: Notiz über init_journal ohne private_notes: öffentlich, Nutzer mit Recht, Plugin an' do
    assert dpc_manager.allowed_to?(:set_notes_private, dpc_project)
    each_off_state do |state|
      journal = add_note(1, dpc_manager, "Notiz #{state}")
      assert_equal false, journal.private_notes, state
    end
  end

  test 'Q01 Einstellung aus: ausdrücklich true privat, ausdrücklich false öffentlich (Kern)' do
    dpc_clear_settings
    assert_equal true, add_note(1, dpc_manager, 'Privat', private_notes: true).private_notes
    assert_equal false, add_note(1, dpc_manager, 'Öffentlich', private_notes: false).private_notes
  end

  test 'Q01 Einstellung aus: Notiz mit Änderung ohne private_notes: ein öffentliches Journal' do
    dpc_clear_settings
    issue = Issue.find(1)
    issue.init_journal(dpc_manager, 'Notiz und Änderung')
    issue.priority = IssuePriority.find_by!(name: 'High')
    assert_difference 'Journal.count', 1 do
      issue.save!
    end
    assert_equal false, journals_of(1).last.private_notes
  end

  # ---------------------------------------------------------------- Duplikate schließen (F13)

  def with_duplicate
    Setting.close_duplicate_issues = '1'
    IssueRelation.create!(issue_from: Issue.find(1), issue_to: Issue.find(2), relation_type: IssueRelation::TYPE_DUPLICATES)
    assert_equal [Issue.find(1)], Issue.find(2).duplicates
  end

  def close_original(user, notes, **opts)
    issue = Issue.find(2)
    issue.init_journal(user, notes)
    issue.private_notes = opts[:private_notes] if opts.key?(:private_notes)
    issue.status = IssueStatus.find(5)
    issue.save!
    assert Issue.find(1).closed?, 'das Duplikat muss mit geschlossen sein'
    [journals_of(2).last, journals_of(1).last]
  end

  test 'Q01 Einstellung aus: Duplikate schließen: Notiz am Ticket und am Duplikat öffentlich' do
    with_duplicate
    dpc_clear_settings
    original, duplicate = close_original(dpc_manager, 'Mit geschlossen')
    assert_equal 'Mit geschlossen', original.notes
    assert_equal 'Mit geschlossen', duplicate.notes
    assert_equal [false, false], [original.private_notes, duplicate.private_notes]
  end

  test 'Q01 Einstellung aus: Duplikate schließen: ausdrücklich true gilt für Ticket und Duplikat (Kern)' do
    with_duplicate
    dpc_clear_settings
    original, duplicate = close_original(dpc_manager, 'Privat geschlossen', private_notes: true)
    assert_equal [true, true], [original.private_notes, duplicate.private_notes]
  end

  # ---------------------------------------------------------------- Commit-Referenz

  test 'Q01 Einstellung aus: Commit-Referenznotiz bleibt öffentlich, Gegenprobe zu Einstellung an in changeset_patch_test' do
    dpc_clear_settings
    Setting.commit_ref_keywords = '*'
    Setting.commit_update_keywords = [{ 'keywords' => 'fixes', 'status_id' => '5' }]
    changeset = Changeset.new(repository:   Project.find(1).repository,
                              committed_on: Time.zone.now,
                              comments:     'Synthetischer Commit. Fixes #1',
                              revision:     '98765',
                              user:         dpc_manager)
    assert_difference 'Journal.count', 1 do
      changeset.scan_comment_for_issue_ids
    end
    assert_equal false, journals_of(1).last.private_notes
  end
end
