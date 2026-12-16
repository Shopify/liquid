# frozen_string_literal: true

require 'test_helper'
require 'tmpdir'
require 'fileutils'
require 'open3'
require 'rbconfig'
require 'json'

# Runs bin/deprecated-specs check end to end, on a listed spec of the pinned
# liquid-spec. spec/deprecated/ and spec/reworded/ are empty on main, so
# without this test the check's code that reads real liquid-spec specs and
# compiles or renders them would only run in a PR that lists a spec.
#
# It needs the pinned liquid-spec, so rake spec runs it, not rake test.
class DeprecatedSpecsCheckTest < Minitest::Test
  ROOT = File.expand_path('../..', __dir__)

  # A pinned spec of a default suite that expects a parse error and still
  # fails to parse.
  SOURCE = 'liquid_ruby/bare_bracket_self.yml'
  NAME = 'strict2_rejects_bare_bracket_string_variable'

  # A pinned spec that declares two parse modes, so liquid-spec names its run
  # "<name> [error_mode=strict2]".
  MULTI_MODE_SOURCE = 'basics/error-handling.yml'
  MULTI_MODE_NAME = 'unknown_tag_strict2_parse_error'

  # The same, in the opt-in parser_errors suite.
  PARSER_ERRORS_SOURCE = 'parser_errors/if.yml'
  PARSER_ERRORS_NAME = 'if-mut-boolean_comparison_rhs-close_round-004'
  PARSER_ERRORS_TEMPLATE = '{% if x and x x == ) %}{% endif %}'

  def test_check_renders_a_listed_spec_and_reports_that_it_still_fails
    output, status = check(deprecated: { SOURCE => "- #{NAME}\n" })

    refute(status.success?, output)
    assert_includes(output, "#{NAME} (spec/deprecated/#{SOURCE}): the template still fails (Liquid::SyntaxError:")
    assert_includes(output, 'spec/deprecated/ and spec/reworded/ have 1 problem on spec/ruby_liquid.rb:')
  end

  # The check compiles a spec that declares several parse modes in the modes
  # liquid-spec runs it in.
  def test_check_compiles_a_multi_mode_spec_in_the_mode_liquid_spec_runs
    output, status = check(reworded: { MULTI_MODE_SOURCE => "- #{MULTI_MODE_NAME}\n" })

    assert(status.success?, output)
    assert_includes(output, 'spec/reworded/: 1 specs still fail to parse')
  end

  # liquid-spec names the run of a multi-mode spec with its mode, and
  # bin/deprecated-specs names prints that name for the known failures.
  def test_names_cover_the_run_of_a_multi_mode_spec
    Dir.mktmpdir do |dir|
      adapter = File.join(dir, 'reworded_liquid.rb')
      File.write(adapter, <<~RUBY)
        load #{File.join(ROOT, "spec/ruby_liquid.rb").inspect}
        LiquidSpec.compile do |ctx, source, options|
          raise Liquid::SyntaxError, 'Reworded message' if source.include?('nonexistent_tag')

          ctx[:template] = Liquid::Template.parse(source, **options)
        end
      RUBY

      lists = { reworded: { MULTI_MODE_SOURCE => "- #{MULTI_MODE_NAME}\n" } }
      names, status = with_lists(**lists) { |env| Open3.capture2e(env, RbConfig.ruby, 'bin/deprecated-specs', 'names', chdir: ROOT) }
      assert(status.success?, names)

      known = run_spec(adapter, suite: 'all', name: MULTI_MODE_NAME, known_failures: names.lines.map(&:chomp), dir: dir)
      assert_equal('success', known['status'], known)
      assert_equal(["#{MULTI_MODE_NAME} [error_mode=strict2]"], known['known_failures'].map { |entry| entry['name'] })
    end
  end

  def test_check_finds_a_listed_spec_of_the_parser_errors_suite
    output, status = check(deprecated: { PARSER_ERRORS_SOURCE => "- #{PARSER_ERRORS_NAME}\n" })

    refute(status.success?, output)
    assert_includes(
      output,
      "#{PARSER_ERRORS_NAME} (spec/deprecated/#{PARSER_ERRORS_SOURCE}): the template still fails (Liquid::SyntaxError:",
    )
  end

  # A change that makes a parser_errors spec render, played by an adapter that
  # parses its template as empty: the check accepts the entry, and liquid-spec's
  # parser_errors run counts the spec as a known failure, as CI runs it.
  def test_a_listed_parser_errors_spec_that_now_renders_is_a_known_failure
    Dir.mktmpdir do |dir|
      adapter = renders_empty_adapter(dir)

      output, status = check(deprecated: { PARSER_ERRORS_SOURCE => "- #{PARSER_ERRORS_NAME}\n" }, adapter: adapter)
      assert(status.success?, output)
      assert_includes(output, 'spec/deprecated/: 1 specs now compile and render')

      known = run_parser_errors(adapter, known_failures: [PARSER_ERRORS_NAME], dir: dir)
      assert_equal('success', known['status'], known)
      assert_equal([PARSER_ERRORS_NAME], known['known_failures'].map { |entry| entry['name'] })

      unknown = run_parser_errors(adapter, known_failures: [], dir: dir)
      assert_equal([PARSER_ERRORS_NAME], unknown['failures'].map { |entry| entry['name'] })
    end
  end

  # A change that rewords a parse error, played by an adapter that raises
  # another SyntaxError for the template: the check accepts the reworded
  # entry, and liquid-spec counts the spec as a known failure.
  def test_a_reworded_parse_error_is_accepted_and_is_a_known_failure
    Dir.mktmpdir do |dir|
      adapter = File.join(dir, 'reworded_liquid.rb')
      File.write(adapter, <<~RUBY)
        load #{File.join(ROOT, "spec/ruby_liquid.rb").inspect}
        LiquidSpec.compile do |ctx, source, options|
          raise Liquid::SyntaxError, 'Reworded message' if source == #{PARSER_ERRORS_TEMPLATE.inspect}

          ctx[:template] = Liquid::Template.parse(source, **options)
        end
      RUBY

      output, status = check(reworded: { PARSER_ERRORS_SOURCE => "- #{PARSER_ERRORS_NAME}\n" }, adapter: adapter)
      assert(status.success?, output)
      assert_includes(output, 'spec/reworded/: 1 specs still fail to parse')

      known = run_parser_errors(adapter, known_failures: [PARSER_ERRORS_NAME], dir: dir)
      assert_equal('success', known['status'], known)
      assert_equal([PARSER_ERRORS_NAME], known['known_failures'].map { |entry| entry['name'] })
    end
  end

  # Without a change the spec still passes, so liquid-spec fails the known
  # failure: an entry whose message did not change fails CI.
  def test_a_reworded_entry_whose_message_did_not_change_fails_liquid_spec
    Dir.mktmpdir do |dir|
      adapter = File.join(ROOT, 'spec/ruby_liquid.rb')

      output, status = check(reworded: { PARSER_ERRORS_SOURCE => "- #{PARSER_ERRORS_NAME}\n" })
      assert(status.success?, output)

      known = run_parser_errors(adapter, known_failures: [PARSER_ERRORS_NAME], dir: dir)
      refute_equal('success', known['status'], known)
    end
  end

  def test_a_reworded_entry_whose_template_now_renders_is_rejected
    Dir.mktmpdir do |dir|
      output, status = check(reworded: { PARSER_ERRORS_SOURCE => "- #{PARSER_ERRORS_NAME}\n" }, adapter: renders_empty_adapter(dir))

      refute(status.success?, output)
      assert_includes(output, "#{PARSER_ERRORS_NAME} (spec/reworded/#{PARSER_ERRORS_SOURCE}): the template now parses.")
    end
  end

  def test_ci_runs_the_default_suites_and_parser_errors
    output, err, status = Open3.capture3(RbConfig.ruby, 'bin/deprecated-specs', 'suites', chdir: ROOT)

    assert(status.success?, err)
    assert_equal("all\nparser_errors\n", output)
  end

  private

  # An adapter that parses PARSER_ERRORS_TEMPLATE as empty: a change that
  # makes the spec render.
  def renders_empty_adapter(dir)
    adapter = File.join(dir, 'changed_liquid.rb')
    File.write(adapter, <<~RUBY)
      load #{File.join(ROOT, "spec/ruby_liquid.rb").inspect}
      LiquidSpec.compile do |ctx, source, options|
        source = '' if source == #{PARSER_ERRORS_TEMPLATE.inspect}
        ctx[:template] = Liquid::Template.parse(source, **options)
      end
    RUBY
    adapter
  end

  def check(deprecated: {}, reworded: {}, adapter: nil)
    output, status = with_lists(deprecated: deprecated, reworded: reworded) do |env|
      Open3.capture2e(env, RbConfig.ruby, 'bin/deprecated-specs', 'check', *adapter, chdir: ROOT)
    end
    skip_without_liquid_spec(output)
    [output, status]
  end

  # Writes the lists to a temporary directory, and yields the environment
  # that points bin/deprecated-specs at them.
  def with_lists(deprecated: {}, reworded: {})
    Dir.mktmpdir do |dir|
      { 'deprecated' => deprecated, 'reworded' => reworded }.each do |kind, files|
        FileUtils.mkdir_p(File.join(dir, kind))
        files.each do |name, content|
          path = File.join(dir, kind, name)
          FileUtils.mkdir_p(File.dirname(path))
          File.write(path, content)
        end
      end

      env = {
        'LIQUID_DEPRECATED_SPECS_DIR' => File.join(dir, 'deprecated'),
        'LIQUID_REWORDED_SPECS_DIR' => File.join(dir, 'reworded'),
      }
      yield(env)
    end
  end

  def run_parser_errors(adapter, known_failures:, dir:)
    run_spec(adapter, suite: 'parser_errors', name: PARSER_ERRORS_NAME, known_failures: known_failures, dir: dir)
  end

  # Runs one spec of a suite as bin/liquid-spec-all-adapters does, and returns
  # liquid-spec's JSON report.
  def run_spec(adapter, suite:, name:, known_failures:, dir:)
    list = File.join(dir, 'known_failures.txt')
    File.write(list, known_failures.map { |known| "#{known}\n" }.join)
    output, err, _status = Open3.capture3(
      RbConfig.ruby,
      '-rbundler/setup',
      Gem.bin_path('liquid-spec', 'liquid-spec'),
      'run',
      adapter,
      '-s',
      suite,
      '-n',
      name,
      "--known-failures=#{list}",
      '--json',
      chdir: ROOT,
    )
    JSON.parse(output)
  rescue JSON::ParserError
    flunk("liquid-spec printed no JSON report:\n#{output}\n#{err}")
  end

  # CI's spec job installs liquid-spec and runs this test (rake spec); a local
  # bundle without it skips the test.
  def skip_without_liquid_spec(output)
    return unless output.include?('cannot load such file -- liquid/spec')

    flunk("liquid-spec is not installed:\n#{output}") if ENV['CI']
    skip('liquid-spec is not installed; run bundle install with BUNDLE_WITH=spec')
  end
end
