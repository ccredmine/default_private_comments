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
    assert_equal %w[permission_use_default_private_comments project_module_default_private_comments], en_keys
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
