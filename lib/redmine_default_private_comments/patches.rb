# frozen_string_literal: true

module RedmineDefaultPrivateComments
  # Hängt die Patch-Module an die Kernklassen. Wird direkt aus init.rb aufgerufen und ist idempotent
  # (init.rb läuft schon innerhalb von to_prepare, siehe standards/code.md Abschnitt 3.2).
  module Patches
    def self.apply
      prepend_once(Issue, Patches::IssuePatch) if defined?(Issue)
      prepend_once(Journal, Patches::JournalPatch) if defined?(Journal)
      prepend_once(Changeset, Patches::ChangesetPatch) if defined?(Changeset)
      prepend_once(Project, Patches::ProjectPatch) if defined?(Project)
      prepend_once(IssuesHelper, Patches::IssuesHelperPatch) if defined?(IssuesHelper)
      prepend_once(Redmine::Views::LabelledFormBuilder, Patches::LabelledFormBuilderPatch)
    end

    def self.prepend_once(target, patch)
      target.prepend(patch) unless target.ancestors.include?(patch)
    end
  end
end
