# frozen_string_literal: true

# Namensraum des Plugins redmine_default_private_comments.
# Alles Weitere (Settings, Patches) lädt Zeitwerk aus lib/redmine_default_private_comments/.
module RedmineDefaultPrivateComments
  VERSION = '0.7.0'

  # Plugin global eingeschaltet? Ein fehlender Schlüssel zählt als an, nur '0' schaltet aus.
  def self.globally_enabled?
    Settings['enabled'].to_s != '0'
  end

  # Projektbasierte Aktivierung (Einstellung project_based, nur der Wert '1' zählt).
  def self.project_based?
    Settings['project_based'].to_s == '1'
  end

  # Serverseitige Vorbelegung (REST-API, Mailimport, Sammelbearbeitung, Duplikate; Befund Q01) eingeschaltet?
  # Nur der Wert '1' schaltet ein; ein fehlender Schlüssel (Bestandsinstallation) und jeder andere Wert heißt aus.
  def self.server_side_default?
    Settings['apply_default_server_side'].to_s == '1'
  end

  # Globale/projektbezogene Aktivierungslogik
  def self.enabled_for_project?(project)
    project_enabled = true
    project_enabled = !project.nil? && project.module_enabled?(:default_private_comments) if project_based?
    globally_enabled? && project_enabled
  end

  # Soll jedes neue Projekt das Projektmodul selbsttätig erhalten (Befund Q04)? Nur der Wert '1' schaltet ein;
  # ein fehlender Schlüssel (Bestandsinstallation) und jeder andere Wert heißt aus (Verhalten des Altstands 0.3.0).
  def self.module_for_new_projects?
    Settings['module_for_new_projects'].to_s == '1'
  end

  # Erhalten neue Projekte das Projektmodul von sich aus? Nur wenn die Einstellung module_for_new_projects
  # eingeschaltet ist (Vorgabe aus: wer "nur in ausgewählten Projekten" eingerichtet hat, bekommt die Vorbelegung
  # nicht in jedem neuen Projekt), das Plugin global an ist und project_based=1 gilt. Bestehende Projekte werden
  # nicht verändert.
  def self.module_default_for_new_projects?
    module_for_new_projects? && globally_enabled? && project_based?
  end
end
