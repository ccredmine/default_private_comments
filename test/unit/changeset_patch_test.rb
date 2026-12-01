# frozen_string_literal: true

require File.expand_path('../test_helper', __dir__)

# Befund Q01: Die Systemnotiz "Applied in changeset ..." (Changeset#fix_issue) gehört nicht zu den Wegen der
# Vorbelegung und bleibt öffentlich, auch wenn der Committer set_notes_private hat und das Plugin an ist.
# Die Gegenprobe zeigt, dass dieselbe Person über den normalen Weg (init_journal mit Text) sehr wohl privat schreibt.
class ChangesetPatchTest < ActiveSupport::TestCase
  include DefaultPrivateCommentsTestHelper

  def setup
    User.current = nil
    ActionMailer::Base.deliveries.clear
    dpc_settings # Vorbelegung an (Q01), sonst wäre die Gegenprobe wirkungslos
  end

  # Schreibt einen Commit, der Ticket 1 über eine Update-Regel auf "Geschlossen" setzt, und gibt das neue Journal zurück.
  def commit_fixing_first_issue(committer)
    Setting.commit_ref_keywords = '*'
    Setting.commit_update_keywords = [{ 'keywords' => 'fixes', 'status_id' => '5' }]
    changeset = Changeset.new(repository:   Project.find(1).repository,
                              committed_on: Time.zone.now,
                              comments:     'Synthetischer Commit. Fixes #1',
                              revision:     '98765',
                              user:         committer)
    assert_difference 'Journal.count', 1 do
      changeset.scan_comment_for_issue_ids
    end
    assert Issue.find(1).closed?
    dpc_last_journal(Issue.find(1))
  end

  test 'Q01 Commit-Referenznotiz bleibt öffentlich, Committer mit set_notes_private, Plugin an' do
    assert dpc_manager.allowed_to?(:set_notes_private, dpc_project)
    assert RedmineDefaultPrivateComments.enabled_for_project?(dpc_project)
    journal = commit_fixing_first_issue(dpc_manager)
    assert_match(/changeset/i, journal.notes)
    assert_equal false, journal.private_notes
    assert_equal dpc_manager.id, journal.user_id
  end

  test 'Q01 Commit-Referenznotiz bleibt öffentlich auch mit project_based=1 und aktivem Modul' do
    dpc_settings(enabled: '1', project_based: '1')
    dpc_enable_module
    assert_equal false, commit_fixing_first_issue(dpc_manager).private_notes
  end

  test 'Q01 Gegenprobe: derselbe Nutzer schreibt über den normalen Weg privat' do
    issue = Issue.find(1)
    issue.init_journal(dpc_manager, 'Normale Notiz')
    issue.status = IssueStatus.find(5)
    issue.save!
    assert_equal true, dpc_last_journal(issue).private_notes
  end

  test 'Q01 der Marker wird nach dem Commit zurückgesetzt, die Vorbelegung gilt danach wieder' do
    commit_fixing_first_issue(dpc_manager)
    assert_not RedmineDefaultPrivateComments::Patches::ChangesetPatch.active?
    issue = Issue.find(2)
    issue.init_journal(dpc_manager, 'Danach wieder privat')
    issue.save!
    assert_equal true, dpc_last_journal(issue).private_notes
  end

  test 'Q01 der Marker wird auch bei einer Ausnahme in fix_issue zurückgesetzt' do
    changeset = Changeset.new(repository: Project.find(1).repository, committed_on: Time.zone.now,
                              comments: 'Fixes #1', revision: '98766', user: dpc_manager)
    issue = Issue.find(1)
    issue.define_singleton_method(:reload) { raise 'synthetischer Fehler' }
    assert_raises(RuntimeError) { changeset.send(:fix_issue, issue, 'fixes') }
    assert_not RedmineDefaultPrivateComments::Patches::ChangesetPatch.active?
  end
end
