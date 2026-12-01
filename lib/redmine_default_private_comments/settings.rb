# frozen_string_literal: true

module RedmineDefaultPrivateComments
  # Zugriff auf die Plugin-Einstellungen. Redmine setzt die Vorgaben nur, wenn keine Zeile in der
  # Datenbank steht; fehlende Schlüssel einer teilweise gespeicherten Einstellung ergänzt der Leser der
  # Basis (::RedmineBase::Settings.read) mit dem Vorgabewert aus DEFAULTS.
  module Settings
    PLUGIN_ID = :redmine_default_private_comments
    # apply_default_server_side: serverseitige Vorbelegung (REST-API, Mailimport, Sammelbearbeitung, Duplikate,
    # Befund Q01); standardmäßig aus, nur der Wert '1' schaltet ein. Ein fehlender Schlüssel (Bestandsinstallation)
    # heißt aus.
    DEFAULTS = {
      'enabled'                   => '1',
      'project_based'             => '0',
      'apply_default_server_side' => '0'
    }.freeze

    # Voll qualifiziert, weil dieses Modul selbst Settings heißt.
    def self.[](key)
      ::RedmineBase::Settings.read(PLUGIN_ID, key, DEFAULTS[key.to_s])
    end

    def self.all
      DEFAULTS.merge(Setting.plugin_redmine_default_private_comments || {})
    end
  end
end
