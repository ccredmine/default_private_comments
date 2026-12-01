# frozen_string_literal: true

module RedmineDefaultPrivateComments
  module Patches
    # Sammelbearbeitung (GET/POST /issues/bulk_edit, Befund Q01): Der Kern rendert den Haken "Privater Kommentar"
    # mit check_box_tag 'issue[private_notes]' ohne versteckten Wert (bulk_edit.html.erb). Ohne Eingriff
    # gäbe es dort keine Vorbelegung, und ein abgewählter Haken sendete gar nichts: der serverseitige Default
    # (JournalPatch) würde die Notiz dann trotzdem privat machen.
    #
    # Der Eingriff ist auf diesen einen Aufruf begrenzt (Name 'issue[private_notes]', Aktion bulk_edit) und
    # fasst alle anderen check_box_tag-Aufrufe nicht an:
    #   - Einstellung apply_default_server_side aus (Standard): Kern-Markup unverändert.
    #   - Vorbelegung gilt in keinem der gewählten Projekte: Kern-Markup unverändert.
    #   - sonst: versteckter Wert 0 vor dem Haken (Abwahl ist ausdrücklich öffentlich) und der Haken ist
    #     angehakt, wenn die Vorbelegung in ALLEN gewählten Projekten gilt (sonst nicht, damit die Anzeige
    #     zu dem passt, was gespeichert wird).
    module IssuesHelperPatch
      PRIVATE_NOTES_FIELD = 'issue[private_notes]'

      # Signatur wie ActionView::Helpers::FormTagHelper#check_box_tag; ein Schlüsselwort statt checked = false
      # würde den Kern-Aufruf (positionelles checked) brechen.
      def check_box_tag(name, value = '1', checked = false, options = {}) # rubocop:disable Style/OptionalBooleanParameter
        # Ohne die Einstellung apply_default_server_side: Kern-Markup (Haken unbelegt, kein verstecktes Feld)
        return super unless RedmineDefaultPrivateComments.server_side_default? && bulk_edit_private_notes_box?(name)

        projects = Array(@projects)
        enabled = projects.select { |project| RedmineDefaultPrivateComments.enabled_for_project?(project) }
        return super if enabled.empty?

        safe_join([hidden_field_tag(name, '0', id: nil, autocomplete: 'off'),
                   super(name, value, enabled.size == projects.size, options)])
      end

      private

      def bulk_edit_private_notes_box?(name)
        name.to_s == PRIVATE_NOTES_FIELD && controller_name == 'issues' && action_name == 'bulk_edit'
      end
    end
  end
end
