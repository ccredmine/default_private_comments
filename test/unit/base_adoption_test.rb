# frozen_string_literal: true

require File.expand_path('../test_helper', __dir__)

# Anbindung an das Basis-Plugin ccredmine_base: Voraussetzung in init.rb, Ladereihenfolge, Einstellungsleser
# der Basis und Mail-Sperre aus dem Test-Helfer der Basis. Alle Daten sind synthetisch; es wird keine Mail gesendet.
class BaseAdoptionTest < ActiveSupport::TestCase
  include DefaultPrivateCommentsTestHelper

  REQUIREMENT = "requires_redmine_plugin :ccredmine_base, version_or_higher: '1.0.0'"

  def init_source
    File.read(File.join(dpc_plugin_dir, 'init.rb'))
  end

  # Zeilen des register-Blocks ohne Leerzeilen und Kommentare
  def register_statements
    body = init_source[/Redmine::Plugin\.register :redmine_default_private_comments do\n(.*?)^end/m, 1]
    assert_not_nil body, 'register-Block nicht gefunden'
    body.lines.map(&:strip).reject { |line| line.empty? || line.start_with?('#') }
  end

  test 'Basis A: init.rb verlangt die Basis als erste Anweisung des register-Blocks, genau einmal' do
    assert_equal REQUIREMENT, register_statements.first
    assert_equal 1, init_source.scan('requires_redmine_plugin :ccredmine_base').size
  end

  test 'Basis B: Basis ist installiert (Version ab 1.0.0) und die Anforderung wird geprüft' do
    assert Redmine::Plugin.installed?(:ccredmine_base)
    assert_operator Gem::Version.new(Redmine::Plugin.find(:ccredmine_base).version.to_s), :>=, Gem::Version.new('1.0.0')
    # requires_redmine_plugin speichert nichts und ist nicht abfragbar: Verhalten an einem Probe-Plugin prüfen
    probe = Redmine::Plugin.send(:new, :redmine_default_private_comments_probe) # new ist privat
    assert_nothing_raised { probe.requires_redmine_plugin(:ccredmine_base, version_or_higher: '1.0.0') }
    assert_raises(Redmine::PluginRequirementError) { probe.requires_redmine_plugin(:ccredmine_base, version_or_higher: '99.0.0') }
    assert_raises(Redmine::PluginRequirementError) { probe.requires_redmine_plugin(:ccredmine_nicht_vorhanden, version_or_higher: '1.0.0') }
  end

  test 'Basis C: Ladereihenfolge, die Basis steht vor diesem Plugin' do
    ids = Redmine::Plugin.registered_plugins.keys
    assert_includes ids, :ccredmine_base
    assert_includes ids, PLUGIN_ID
    assert_operator ids.index(:ccredmine_base), :<, ids.index(PLUGIN_ID)
    assert_operator 'ccredmine_base', :<, 'redmine_default_private_comments'
  end

  test 'Basis D: Settings liefert bei leeren Einstellungen die Vorgaben' do
    dpc_clear_settings
    assert_equal '1', RedmineDefaultPrivateComments::Settings['enabled']
    assert_equal '0', RedmineDefaultPrivateComments::Settings['project_based']
    assert_equal '0', RedmineDefaultPrivateComments::Settings['apply_default_server_side']
  end

  test 'Basis D: Settings liefert bei teilweise gespeicherten Einstellungen den Vorgabewert des fehlenden Schlüssels' do
    dpc_store('project_based' => '1')
    assert_equal '1', RedmineDefaultPrivateComments::Settings['enabled']
    assert_equal '1', RedmineDefaultPrivateComments::Settings['project_based']
    dpc_store('enabled' => '0')
    assert_equal '0', RedmineDefaultPrivateComments::Settings['enabled']
    assert_equal '0', RedmineDefaultPrivateComments::Settings['project_based']
    assert_equal '0', RedmineDefaultPrivateComments::Settings['apply_default_server_side']
  end

  test 'Basis D: Settings liefert gespeicherte Werte, Schlüssel als Symbol oder String, unbekannter Schlüssel nil' do
    dpc_settings(enabled: '0', project_based: '1')
    assert_equal '0', RedmineDefaultPrivateComments::Settings['enabled']
    assert_equal '1', RedmineDefaultPrivateComments::Settings[:project_based]
    assert_equal '1', RedmineDefaultPrivateComments::Settings[:apply_default_server_side]
    assert_nil RedmineDefaultPrivateComments::Settings['gibt_es_nicht']
  end

  test 'Basis E: Mail-Sperre, Zustellung nur über den Testweg' do
    assert_equal :test, ActionMailer::Base.delivery_method
    assert ActionMailer::Base.perform_deliveries
  end
end
