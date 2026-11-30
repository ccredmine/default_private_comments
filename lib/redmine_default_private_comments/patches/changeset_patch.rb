# frozen_string_literal: true

module RedmineDefaultPrivateComments
  module Patches
    # Befund Q01: Die Vorbelegung "privat" gilt nur für die genannten Wege (Formular, REST-API, Mailimport,
    # Sammelbearbeitung, Duplikate schließen). Die systemerzeugte Notiz "Applied in changeset ..." aus
    # Changeset#fix_issue gehört nicht dazu und bleibt öffentlich, auch wenn der Committer set_notes_private hat.
    #
    # Der Kern legt das Journal dort über Issue#init_journal an, ohne private_notes zu setzen; vom Formularweg
    # ist das nicht zu unterscheiden. Deshalb setzt dieser Patch während fix_issue einen Marker (Thread-lokal,
    # im ensure zurückgesetzt), den JournalPatch#default_private_notes? beachtet. Das deckt auch alles ab, was
    # fix_issue beim Speichern auslöst (zum Beispiel Duplikate schließen), ohne einen Hook-Listener zu brauchen.
    module ChangesetPatch
      THREAD_KEY = :redmine_default_private_comments_in_changeset

      # Läuft gerade Changeset#fix_issue in diesem Thread?
      def self.active?
        Thread.current[THREAD_KEY] == true
      end

      private

      def fix_issue(issue, action)
        previous = Thread.current[THREAD_KEY]
        Thread.current[THREAD_KEY] = true
        super
      ensure
        Thread.current[THREAD_KEY] = previous
      end
    end
  end
end
