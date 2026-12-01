# frozen_string_literal: true

require File.expand_path('../test_helper', __dir__)
require 'yaml'

# Locale-Parität de/en (Pflichtinhalt nach standards/code.md) und die Texte von Modul und Recht (F06, F07).
class LocalesTest < ActiveSupport::TestCase
  include DefaultPrivateCommentsTestHelper
  include Redmine::I18n

  def locale_file(lang)
    File.join(dpc_plugin_dir, 'config', 'locales', "#{lang}.yml")
  end

  def flatten_keys(hash, prefix = nil)
    hash.flat_map do |key, value|
      path = [prefix, key].compact.join('.')
      value.is_a?(Hash) ? flatten_keys(value, path) : [path]
    end
  end

  test 'F06 F07: de.yml und en.yml haben dieselbe Schlüsselmenge (ohne Sprachwurzel)' do
    de = YAML.load_file(locale_file('de'))
    en = YAML.load_file(locale_file('en'))
    assert_equal ['de'], de.keys
    assert_equal ['en'], en.keys
    de_keys = flatten_keys(de['de']).sort
    en_keys = flatten_keys(en['en']).sort
    assert_equal en_keys, de_keys
    assert_equal %w[label_default_private_comments_apply_default_server_side label_default_private_comments_enabled
                    label_default_private_comments_module_for_new_projects label_default_private_comments_project_based permission_use_default_private_comments
                    project_module_default_private_comments text_default_private_comments_apply_default_server_side_info
                    text_default_private_comments_enabled_info text_default_private_comments_module_for_new_projects_info
                    text_default_private_comments_project_based_info], en_keys
  end

  test 'Q06 Q15 behoben: Texte der Einstellungsseite in de und en, Platzhalter in beiden Sprachen gleich' do
    de = YAML.load_file(locale_file('de'))['de']
    en = YAML.load_file(locale_file('en'))['en']
    %w[text_default_private_comments_enabled_info text_default_private_comments_project_based_info
       text_default_private_comments_module_for_new_projects_info
       text_default_private_comments_apply_default_server_side_info].each do |key|
      assert_equal de[key].scan(/%\{(\w+)\}/).sort, en[key].scan(/%\{(\w+)\}/).sort, "Platzhalter von #{key} unterschiedlich"
      assert_not_equal de[key], en[key]
    end
    assert_equal 'Plugin aktivieren', de['label_default_private_comments_enabled']
    assert_equal 'Enable plugin', en['label_default_private_comments_enabled']
    assert_equal 'Projektbasierte Aktivierung', de['label_default_private_comments_project_based']
    assert_equal 'Project-based activation', en['label_default_private_comments_project_based']
    assert_equal 'Auch serverseitig vorbelegen', de['label_default_private_comments_apply_default_server_side']
    assert_equal 'Also apply on the server side', en['label_default_private_comments_apply_default_server_side']
    assert_equal 'Projektmodul in neuen Projekten aktivieren', de['label_default_private_comments_module_for_new_projects']
    assert_equal 'Enable the project module in new projects', en['label_default_private_comments_module_for_new_projects']
    assert_equal %w[module project_based], de['text_default_private_comments_module_for_new_projects_info'].scan(/%\{(\w+)\}/).flatten.sort
    assert_equal %w[module project_based], en['text_default_private_comments_module_for_new_projects_info'].scan(/%\{(\w+)\}/).flatten.sort
    assert_equal %w[enabled new_projects], de['text_default_private_comments_project_based_info'].scan(/%\{(\w+)\}/).flatten.sort
    assert_equal %w[enabled new_projects], en['text_default_private_comments_project_based_info'].scan(/%\{(\w+)\}/).flatten.sort
  end

  test 'Q01 Platzhalter: der Hinweis zu „Plugin aktivieren“ verweist per server_side auf das Label der neuen Einstellung' do
    de = YAML.load_file(locale_file('de'))['de']
    en = YAML.load_file(locale_file('en'))['en']
    assert_equal %w[field permission server_side], de['text_default_private_comments_enabled_info'].scan(/%\{(\w+)\}/).flatten.sort
    assert_equal %w[field permission server_side], en['text_default_private_comments_enabled_info'].scan(/%\{(\w+)\}/).flatten.sort
    assert_equal %w[enabled permission], de['text_default_private_comments_apply_default_server_side_info'].scan(/%\{(\w+)\}/).flatten.sort
    assert_equal %w[enabled permission], en['text_default_private_comments_apply_default_server_side_info'].scan(/%\{(\w+)\}/).flatten.sort
  end

  test 'Q06 behoben: Einstellungs-Partial enthält keine festen deutschen Texte und nutzt die Locale-Schlüssel' do
    partial = File.read(File.join(dpc_plugin_dir, 'app', 'views', 'settings', '_redmine_default_private_comments.html.erb'))
    assert_no_match(/Plugin aktivieren|Projektbasierte|Wenn aktiviert|serverseitig|<small>/, partial)
    %w[label_default_private_comments_enabled text_default_private_comments_enabled_info
       label_default_private_comments_project_based text_default_private_comments_project_based_info
       label_default_private_comments_module_for_new_projects text_default_private_comments_module_for_new_projects_info
       label_default_private_comments_apply_default_server_side
       text_default_private_comments_apply_default_server_side_info].each do |key|
      assert_includes partial, ":#{key}"
    end
  end

  test 'F06 F07: keine leeren Übersetzungen' do
    %w[de en].each do |lang|
      YAML.load_file(locale_file(lang))[lang].each do |key, value|
        assert value.to_s.strip.present?, "#{lang}.#{key} ist leer"
      end
    end
  end

  test 'F06 Bezeichnung des Projektmoduls: de und en "Default Private Comments"' do
    assert_equal 'Default Private Comments', ::I18n.t(:project_module_default_private_comments, locale: :de)
    assert_equal 'Default Private Comments', ::I18n.t(:project_module_default_private_comments, locale: :en)
  end

  test 'F07 Bezeichnung des Rechts: de "Default Private Comments verwenden", en "Use Default Private Comments"' do
    assert_equal 'Default Private Comments verwenden', ::I18n.t(:permission_use_default_private_comments, locale: :de)
    assert_equal 'Use Default Private Comments', ::I18n.t(:permission_use_default_private_comments, locale: :en)
  end

  test 'F06 andere Sprachen haben keine Übersetzung: Redmine fällt auf Englisch zurück (nicht auf humanize wie im Inventar angenommen)' do
    # Abweichung vom Inventar: der Redmine-I18n-Backend hat Fallbacks auf :en, deshalb greift der
    # humanisierte Schlüssel ("Default private comments") nicht.
    assert_not File.exist?(locale_file('fr'))
    ::I18n.with_locale(:fr) do
      assert_equal 'Default Private Comments',
                   l_or_humanize(MODULE_NAME, prefix: 'project_module_')
      assert_equal 'Use Default Private Comments', l(:permission_use_default_private_comments)
    end
  end
end
