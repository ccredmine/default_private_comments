# frozen_string_literal: true

require File.expand_path('../test_helper', __dir__)

# F05: Entscheidungsregel RedmineDefaultPrivateComments.enabled_for_project?(project)
#   aktiv  <=>  enabled != '0'  UND  (project_based != '1' ODER Projekt hat das Modul)
# Q04 (Fail-open bei project_based): neue Projekte erhalten das Modul nur mit module_for_new_projects (project_patch_test.rb);
# die Regel selbst bleibt.
class EnabledForProjectTest < ActiveSupport::TestCase
  include DefaultPrivateCommentsTestHelper

  def enabled?(project = dpc_project)
    RedmineDefaultPrivateComments.enabled_for_project?(project)
  end

  # ---------------------------------------------------------------- Schlüssel enabled

  test 'F05 nichts gespeichert: Vorgabe enabled=1/project_based=0, in jedem Projekt aktiv (auch Projekt nil)' do
    assert enabled?
    assert enabled?(Project.find(2))
    assert enabled?(nil)
  end

  test 'F05 enabled=0 schaltet immer aus, unabhängig von Projekt und Modul' do
    dpc_settings(enabled: '0', project_based: '0')
    assert_not enabled?
    assert_not enabled?(nil)
    dpc_enable_module
    dpc_settings(enabled: '0', project_based: '1')
    assert_not enabled?
  end

  test 'F05 enabled=1 ist aktiv' do
    dpc_settings(enabled: '1', project_based: '0')
    assert enabled?
  end

  test 'F05 fehlender Schlüssel enabled zählt als aktiv' do
    dpc_store('project_based' => '0')
    assert enabled?
    dpc_store({})
    assert enabled?
  end

  test 'F05 jeder andere Wert als "0" für enabled zählt als aktiv (leer, nil, "false", "no", Zahl 1)' do
    ['', nil, 'false', 'no', 'off', 'foo', 1, true].each do |value|
      dpc_store('enabled' => value, 'project_based' => '0')
      assert enabled?, "enabled=#{value.inspect} müsste aktiv sein"
    end
  end

  test 'F05 die Zahl 0 wird per to_s zu "0" und schaltet aus' do
    dpc_store('enabled' => 0, 'project_based' => '0')
    assert_not enabled?
  end

  # ---------------------------------------------------------------- Schlüssel project_based

  test 'F05 Q04 project_based=1 ohne Projektmodul: aus (bestehende Projekte ohne Modul bleiben bewusst unverändert)' do
    # Befund Q04: NEUE Projekte erhalten das Modul nur mit der Einstellung module_for_new_projects (ProjectPatch,
    # siehe project_patch_test.rb). Bestehende Projekte ohne Modul werden nicht migriert; "Modul an = Vorbelegung an"
    # gilt unverändert.
    dpc_settings(enabled: '1', project_based: '1')
    assert_not dpc_project.module_enabled?(MODULE_NAME)
    assert_not enabled?
  end

  test 'F05 project_based=1 mit Projektmodul: aktiv; andere Projekte ohne Modul bleiben aus' do
    dpc_settings(enabled: '1', project_based: '1')
    dpc_enable_module(dpc_project)
    assert enabled?(dpc_project)
    assert_not enabled?(Project.find(2))
    dpc_disable_module(dpc_project)
    assert_not enabled?(dpc_project)
  end

  test 'F05 project_based=1 mit Projekt nil: aus' do
    dpc_settings(enabled: '1', project_based: '1')
    assert_not enabled?(nil)
  end

  test 'F05 project_based=0 ignoriert das Modul (mit und ohne Modul aktiv)' do
    dpc_settings(enabled: '1', project_based: '0')
    assert enabled?
    dpc_enable_module
    assert enabled?
  end

  test 'F05 project_based zählt nur bei genau "1" (Zahl 1 per to_s auch); "true", "yes", leer und nil sind wie "0"' do
    ['true', 'yes', '', nil, '2', 'on'].each do |value|
      dpc_store('enabled' => '1', 'project_based' => value)
      assert enabled?, "project_based=#{value.inspect} darf nicht projektbasiert wirken"
    end
    dpc_store('enabled' => '1', 'project_based' => 1)
    assert_not enabled?, 'Zahl 1 wird per to_s zu "1" und verlangt das Modul'
  end

  test 'F05 fehlender Schlüssel project_based: nicht projektbasiert, aktiv' do
    dpc_store('enabled' => '1')
    assert enabled?
  end

  # ---------------------------------------------------------------- fehlender Hash

  test 'F05 fehlender Einstellungs-Hash (nil) wird wie {} behandelt: aktiv' do
    Setting.stubs(:plugin_redmine_default_private_comments).returns(nil)
    assert enabled?
    assert enabled?(nil)
  end
end
