# frozen_string_literal: true

require File.expand_path('../test_helper', __dir__)

# code.md Abschnitt 13: update-change.md trägt im Kopf dieselbe Version wie VERSION in lib/.
class UpdateChangeTest < ActiveSupport::TestCase
  include DefaultPrivateCommentsTestHelper

  def update_change_path
    File.join(dpc_plugin_dir, 'update-change.md')
  end

  # Liest den YAML-Kopf zwischen den beiden ersten ---Zeilen ganz oben (wie RedmineChangeNews::Scanner).
  def update_change_header
    text = File.read(update_change_path)
    match = text.match(/\A---\s*\n(.*?)\n---\s*(?:\n|\z)/m)
    assert_not_nil match, 'update-change.md braucht einen YAML-Kopf zwischen zwei ---Zeilen ganz oben'
    YAML.safe_load(match[1])
  end

  test 'update-change.md existiert und ist nicht leer' do
    assert File.file?(update_change_path)
    assert_operator File.size(update_change_path), :>, 0
    assert_operator File.size(update_change_path), :<=, 256 * 1024
  end

  test 'Kopf version gleich RedmineDefaultPrivateComments::VERSION' do
    header = update_change_header
    assert_equal RedmineDefaultPrivateComments::VERSION, header['version']
    assert_kind_of String, header['version'], 'version muss in Anführungszeichen stehen (String, keine Zahl)'
  end

  test 'Kopf title ist gesetzt und höchstens 255 Zeichen lang' do
    title = update_change_header['title']
    assert title.is_a?(String) && title.present?
    assert_operator title.length, :<=, 255
  end
end
