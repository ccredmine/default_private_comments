# frozen_string_literal: true

module RedmineDefaultPrivateComments
  module Patches
    # Hinweis: toter Code (Journal hat kein @current_journal, Befund Q10); wird in einem späteren Schritt entfernt.
    module JournalPatch
      def private_notes_or_default
        unless RedmineDefaultPrivateComments.enabled_for_project?(project)
          return @current_journal&.private_notes
        end
        @current_journal&.private_notes || User.current.allowed_to?(:set_notes_private, project)
      end
    end
  end
end
