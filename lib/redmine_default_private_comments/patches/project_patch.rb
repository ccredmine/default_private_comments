# frozen_string_literal: true

module RedmineDefaultPrivateComments
  module Patches
    # Befund Q04 (Fail-open bei project_based=1): Neue Projekte bekommen das Projektmodul
    # default_private_comments zusätzlich zu den Standardmodulen, solange das Plugin global an ist und
    # project_based=1 gilt. Die Semantik "Modul an = Vorbelegung an" bleibt unverändert.
    #
    # Wie der Kern bei den Standardmodulen (project.rb, Project#initialize) greift das nur, wenn der Aufrufer
    # keine enabled_module_names übergibt: Wer beim Anlegen Module ausdrücklich wählt (Formular, API) oder ein
    # Projekt kopiert, behält genau seine Auswahl. Bestehende Projekte werden nicht angefasst.
    module ProjectPatch
      def initialize(attributes = nil, *args)
        super
        return unless RedmineDefaultPrivateComments.module_default_for_new_projects?
        return if (attributes || {}).stringify_keys.key?('enabled_module_names')

        enable_module!(:default_private_comments)
      end
    end
  end
end
