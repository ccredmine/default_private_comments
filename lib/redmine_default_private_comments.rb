# frozen_string_literal: true

# Namensraum des Plugins redmine_default_private_comments.
# Alles Weitere (Settings, Patches) lädt Zeitwerk aus lib/redmine_default_private_comments/.
module RedmineDefaultPrivateComments
  VERSION = '0.3.0'

  # Globale/projektbezogene Aktivierungslogik
  def self.enabled_for_project?(project)
    globally_enabled = Settings['enabled'].to_s != '0'
    require_project_module = Settings['project_based'].to_s == '1'
    project_enabled = true
    if require_project_module
      project_enabled = !project.nil? && project.module_enabled?(:default_private_comments)
    end
    globally_enabled && project_enabled
  end
end
