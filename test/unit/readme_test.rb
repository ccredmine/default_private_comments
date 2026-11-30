# frozen_string_literal: true

require File.expand_path('../test_helper', __dir__)

# code.md Abschnitt 14: README.md, init.rb und Locale-Schlüssel passen zusammen.
class ReadmeTest < ActiveSupport::TestCase
  include DefaultPrivateCommentsTestHelper

  def readme
    File.read(File.join(dpc_plugin_dir, 'README.md'))
  end

  test 'README.md heißt genau so (nicht readme.md)' do
    assert_includes Dir.children(dpc_plugin_dir), 'README.md'
    assert_not_includes Dir.children(dpc_plugin_dir), 'readme.md'
  end

  test 'README nennt Plugin-ID, Verzeichnis und Klon-URL aus init.rb' do
    assert_includes readme, PLUGIN_ID.to_s
    assert_includes readme, "plugins/#{PLUGIN_ID}/"
    assert_includes readme, dpc_plugin.url
    assert_not_includes readme, 'leanderkretschmer/redmine_default_private_comments'
  end

  test 'README nennt die Einstellungsschlüssel und das Recht' do
    RedmineDefaultPrivateComments::Settings::DEFAULTS.each_key { |key| assert_includes readme, "`#{key}`" }
    assert_includes readme, "`#{PERMISSION}`"
    assert_includes readme, MODULE_NAME.to_s
  end

  test 'README behauptet nichts Falsches: kein Redmine 5.x, keine "Keine Änderungen am Rechtesystem"' do
    assert_no_match(/Redmine 5/, readme)
    assert_no_match(/Keine Änderungen am Rechtesystem/, readme)
    assert_match(/Redmine 6\.0\.0 oder höher/, readme)
  end
end
