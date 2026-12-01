# frozen_string_literal: true

module RedmineDefaultPrivateComments
  module Patches
    # Befund Q01 (Vorbelegung serverseitig, alle Wege) und Q10: Eine NEUE Notiz an einem Ticket wird privat,
    # wenn die Vorbelegung im Projekt gilt, der Journal-Autor set_notes_private im Projekt hat, die Notiz nicht
    # leer ist und private_notes nicht ausdrücklich gesetzt wurde. Die Entscheidung fällt vor dem Speichern
    # (before_create, vor dem Kern-Callback split_private_notes) und deckt damit jeden Weg ab, der ein Journal
    # über Issue#init_journal anlegt: Formular, REST-API, Mailimport, Sammelbearbeitung, Duplikate schließen.
    # Das gilt nur bei eingeschalteter Einstellung apply_default_server_side (Standard: aus); sonst bleibt es
    # bei der Vorbelegung des Haken im Notizformular der Ticketansicht (LabelledFormBuilderPatch).
    #
    # "Ausdrücklich gesetzt" heißt: private_notes= wurde aufgerufen (auch mit "0"/false). Das Ticketformular
    # sendet immer einen versteckten Wert 0, ein abgewählter Haken ist also ausdrücklich öffentlich.
    # Bestehende Journale (Bearbeiten, F20) und Journale ohne Notiztext (F14) bleiben unberührt.
    module JournalPatch
      def self.prepended(base)
        base.class_eval do
          # Vor split_private_notes des Kerns, damit eine vorbelegte private Notiz mit Änderungen geteilt wird.
          before_create :apply_default_private_notes, prepend: true
        end
      end

      def private_notes=(value)
        @private_notes_explicit = true
        super
      end

      # Wurde private_notes ausdrücklich gesetzt (auch auf false)?
      def private_notes_explicit?
        @private_notes_explicit == true
      end

      # Gilt für dieses neue Journal die serverseitige Vorbelegung "privat"? Nur bei eingeschalteter Einstellung
      # apply_default_server_side; sonst immer false, auf allen Wegen wie im Stand vor 0.4.0.
      def default_private_notes?
        return false unless RedmineDefaultPrivateComments.server_side_default?
        return false unless new_record? && !private_notes_explicit?
        return false unless journalized.is_a?(Issue) && notes.present? && user
        # Systemnotiz aus Changeset#fix_issue: kein Weg der Vorbelegung (ChangesetPatch)
        return false if ChangesetPatch.active?

        issue_project = project
        RedmineDefaultPrivateComments.enabled_for_project?(issue_project) &&
          user.allowed_to?(:set_notes_private, issue_project)
      end

      # Setzt die Vorbelegung, falls sie gilt. Idempotent; wird vor dem Speichern und von
      # IssuePatch#close_duplicates (vor dem Anlegen des Journals) aufgerufen.
      def apply_default_private_notes
        self.private_notes = true if default_private_notes?
      end
    end
  end
end
