# frozen_string_literal: true

module RedmineDefaultPrivateComments
  # Zugriff auf die Plugin-Einstellungen. Redmine setzt die Vorgaben nur, wenn keine Zeile in der
  # Datenbank steht; fehlende Schlüssel einer teilweise gespeicherten Einstellung ergänzt DEFAULTS hier.
  module Settings
    DEFAULTS = { 'enabled' => '1', 'project_based' => '0' }.freeze

    def self.[](key)
      all[key.to_s]
    end

    def self.all
      DEFAULTS.merge(Setting.plugin_redmine_default_private_comments || {})
    end
  end
end
