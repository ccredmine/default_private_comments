# frozen_string_literal: true

module RedmineDefaultPrivateComments
  module Patches
    # Hinweis: set_private_notes_default ist toter Code (Issue hat kein #user, Befund Q09);
    # wird in einem späteren Schritt entfernt.
    module IssuePatch
      def self.prepended(base)
        base.class_eval do
          after_initialize :set_private_notes_default
        end
      end

      def set_private_notes_default
        if new_record? && self.respond_to?(:user) && self.respond_to?(:project)
          if RedmineDefaultPrivateComments.enabled_for_project?(project)
            self.private_notes = user.allowed_to?(:set_notes_private, project)
          end
        end
        super if defined?(super)
      end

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
