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

      def private_notes_or_default
        unless RedmineDefaultPrivateComments.enabled_for_project?(project)
          return @current_journal&.private_notes
        end
        @current_journal&.private_notes || User.current.allowed_to?(:set_notes_private, project)
      end
    end
  end
end
