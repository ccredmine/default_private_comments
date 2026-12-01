# frozen_string_literal: true

require File.expand_path('../test_helper', __dir__)

# Die Patches an Kernklassen bleiben auch bei "Plugin aus" (enabled=0) eingehängt, reichen dann aber überall
# an den Kern durch: keine Vorbelegung, kein Modul in neuen Projekten, Kern-Markup. Alle anderen Einstellungen
# stehen dabei auf "an" (dpc_settings: serverseitig an, Modul für neue Projekte an, project_based=1), damit nur
# "Plugin aus" die Wirkung verhindert (Verhalten des Altstands 0.3.0).
class PluginOffTest < ActiveSupport::TestCase
  include DefaultPrivateCommentsTestHelper

  def setup
    User.current = nil
    ActionMailer::Base.deliveries.clear
    dpc_settings(enabled: '0', project_based: '1')
    dpc_enable_module
  end

  test 'Plugin aus: die Patches sind eingehängt, die Vorbelegung gilt nirgends' do
    assert_not RedmineDefaultPrivateComments.enabled_for_project?(dpc_project)
    assert_includes Changeset.ancestors, RedmineDefaultPrivateComments::Patches::ChangesetPatch
    assert_includes Project.ancestors, RedmineDefaultPrivateComments::Patches::ProjectPatch
    assert_includes IssuesHelper.ancestors, RedmineDefaultPrivateComments::Patches::IssuesHelperPatch
  end

  test 'Plugin aus: neue Notiz am Ticket bleibt öffentlich, auch mit Recht und eingeschalteter serverseitiger Vorbelegung' do
    issue = Issue.find(1)
    issue.init_journal(dpc_manager, 'Plugin aus')
    issue.save!
    assert_equal false, dpc_last_journal(issue).private_notes
  end

  test 'Plugin aus: Commit-Referenznotiz (fix_issue) läuft wie im Kern, öffentlich, Marker zurückgesetzt' do
    Setting.commit_ref_keywords = '*'
    Setting.commit_update_keywords = [{ 'keywords' => 'fixes', 'status_id' => '5' }]
    changeset = Changeset.new(repository: Project.find(1).repository, committed_on: Time.zone.now,
                              comments: 'Synthetischer Commit. Fixes #1', revision: '98770', user: dpc_manager)
    assert_difference 'Journal.count', 1 do
      changeset.scan_comment_for_issue_ids
    end
    assert Issue.find(1).closed?
    assert_equal false, dpc_last_journal(Issue.find(1)).private_notes
    assert_not RedmineDefaultPrivateComments::Patches::ChangesetPatch.active?
  end

  test 'Plugin aus: Duplikate schließen mit Notiz bleibt öffentlich' do
    issue = Issue.find(1)
    duplicate = Issue.find(2)
    IssueRelation.create!(issue_from: duplicate, issue_to: issue, relation_type: IssueRelation::TYPE_DUPLICATES)
    issue.reload.init_journal(dpc_manager, 'Plugin aus, Duplikat')
    issue.status = IssueStatus.find(5)
    issue.save!
    assert_equal false, dpc_last_journal(issue.reload).private_notes
    assert_equal false, dpc_last_journal(duplicate.reload).private_notes
  end

  test 'Plugin aus: neue Projekte erhalten nur die Standardmodule des Kerns, Argumente werden durchgereicht' do
    project = Project.new(name: 'dpc aus', identifier: 'dpc-aus')
    assert_equal 'dpc aus', project.name
    assert_equal Setting.default_projects_modules.sort, project.enabled_module_names.sort
    assert_not_includes project.enabled_module_names, 'default_private_comments'
  end

  test 'Plugin aus: check_box_tag liefert für das Sammelbearbeitungsfeld dasselbe wie der Kern' do
    view = ActionView::Base.empty
    view.extend(IssuesHelper)
    # Ohne Controller gäbe controller_name einen Fehler; im Sammelbearbeitungsformular steht er.
    view.define_singleton_method(:controller_name) { 'issues' }
    view.define_singleton_method(:action_name) { 'bulk_edit' }
    view.instance_variable_set(:@projects, [dpc_project])
    expected = ActionView::Helpers::FormTagHelper.instance_method(:check_box_tag)
                                                 .bind_call(view, 'issue[private_notes]', '1', false, class: 'x')
    assert_equal expected, view.check_box_tag('issue[private_notes]', '1', false, class: 'x')
  end
end
