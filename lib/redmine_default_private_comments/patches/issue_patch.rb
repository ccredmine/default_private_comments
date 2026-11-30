# frozen_string_literal: true

module RedmineDefaultPrivateComments
  module Patches
    module IssuePatch
      # Merkt sich, dass der Wert ausdrücklich gesetzt wurde (Formularwert, auch "0"/false), damit
      # private_notes_or_default beim Neurendern nach einem Fehler die Abwahl respektiert (Q02).
      def private_notes=(value)
        @private_notes_assigned = true
        super
      end

      def private_notes_or_default
        unless RedmineDefaultPrivateComments.enabled_for_project?(project)
          return @current_journal&.private_notes
        end
        # Ausdrücklich gesetzter Formularwert gilt, auch false; Vorbelegung nur ohne ausdrückliche Eingabe
        return @current_journal.private_notes if @private_notes_assigned && @current_journal

        @current_journal&.private_notes || User.current.allowed_to?(:set_notes_private, project)
      end

      private

      # Der Kern schließt Duplikate in before_save, also bevor das Journal des Tickets angelegt ist, und
      # übernimmt dessen private_notes. Ohne diese Vorabentscheidung stünde dort noch der Spaltenwert false,
      # und die Duplikate bekämen ausdrücklich öffentliche Notizen (Befund Q01).
      def close_duplicates
        @current_journal&.apply_default_private_notes
        super
      end
    end
  end
end
