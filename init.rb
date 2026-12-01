# frozen_string_literal: true

# plugins/redmine_default_private_comments/init.rb
# Nur laden, Patches auslösen, registrieren (standards/code.md Abschnitt 4).

require 'redmine'

# Namensraum, VERSION und enabled_for_project?; alles Weitere lädt Zeitwerk aus lib/.
require_relative 'lib/redmine_default_private_comments'

# init.rb läuft bereits innerhalb von to_prepare; Patches.apply ist idempotent.
RedmineDefaultPrivateComments::Patches.apply

Redmine::Plugin.register :redmine_default_private_comments do
  # Erste Zeile im Block: bricht mit PluginRequirementError ab, wenn die Basis fehlt
  # (redmine-src@6.1.6:lib/redmine/plugin.rb:284-292). Setzt voraus, dass ccredmine_base
  # vor diesem Plugin lädt und selbst `version` setzt (plugin.rb:293).
  requires_redmine_plugin :ccredmine_base, version_or_higher: '1.0.0'

  name        'Redmine Default Private Comments'
  author      'Leander Kretschmer'
  author_url  'https://github.com/leanderkretschmer'
  # Der Kern gibt description als feste Zeichenkette aus (admin/plugins.html.erb); eine Lokalisierung ist
  # dort nicht vorgesehen, daher ein kurzer englischer Text (Befund Q06).
  description 'Pre-checks the "Private notes" checkbox by default for users who may set notes as private.'
  version     RedmineDefaultPrivateComments::VERSION
  url         'https://github.com/ccredmine/default_private_comments'
  requires_redmine version_or_higher: '6.0.0'

  # Admin-Einstellungen
  settings default: RedmineDefaultPrivateComments::Settings::DEFAULTS.dup,
           partial: 'settings/redmine_default_private_comments'
end

# Projektmodul zur projektbasierten Aktivierung/Deaktivierung
Redmine::AccessControl.map do |map|
  map.project_module :default_private_comments do
    map.permission :use_default_private_comments, {}
  end
end
