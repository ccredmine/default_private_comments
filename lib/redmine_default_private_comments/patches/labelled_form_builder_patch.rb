# frozen_string_literal: true

module RedmineDefaultPrivateComments
  module Patches
    module LabelledFormBuilderPatch
      def check_box(field, options = {}, checked_value = "1", unchecked_value = "0")
        if @object_name.to_s == "issue" && field.to_s == "private_notes"
          options = options.symbolize_keys
          issue = @template.instance_variable_get(:@issue) rescue nil
          if issue && issue.respond_to?(:private_notes_or_default)
            options[:checked] = issue.private_notes_or_default
          end
        end
        # Alle anderen Checkboxen bleiben unverändert (Befund Q03: :label wird nicht mehr entfernt;
        # der Kern entfernt :label vor dem Aufruf von Rails selbst).
        super(field, options, checked_value, unchecked_value)
      end
    end
  end
end
