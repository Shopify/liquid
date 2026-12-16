# frozen_string_literal: true

require 'test_helper'

class ErrorModeDeprecationTest < Minitest::Test
  include Liquid

  DEPRECATED_MODES = [:lax, :strict, :warn].freeze

  def setup
    @warned = Deprecations.warned
    @warn_on_every_call = Deprecations.warn_on_every_call
    Deprecations.warned = Set.new
    Deprecations.warn_on_every_call = false
  end

  def teardown
    Deprecations.warned = @warned
    Deprecations.warn_on_every_call = @warn_on_every_call
  end

  def test_parse_warns_for_the_error_mode_of_the_environment
    DEPRECATED_MODES.each do |mode|
      environment = Environment.build(error_mode: mode)

      lines = deprecation_lines { Template.parse("{{ a }}", environment: environment) }

      assert_equal([expected_line(mode)], lines, "error_mode #{mode.inspect}")
    end
  end

  def test_parse_warns_for_the_lax_default
    lines = deprecation_lines { Template.parse("{{ a }}", environment: Environment.new) }

    assert_equal([expected_line(:lax)], lines)
  end

  def test_parse_warns_for_the_error_mode_option
    environment = Environment.build(error_mode: :strict2)

    DEPRECATED_MODES.each do |mode|
      lines = deprecation_lines { Template.parse("{{ a }}", error_mode: mode, environment: environment) }

      assert_equal([expected_line(mode)], lines, "error_mode #{mode.inspect}")
    end
  end

  def test_partial_load_warns_for_the_error_mode_of_the_partial
    DEPRECATED_MODES.each do |mode|
      environment = Environment.build(error_mode: mode, file_system: StubFileSystem.new('snippet' => '{{ a }}'))
      parse_lines = deprecation_lines do
        @template = Template.parse(
          "{% include 'snippet' %}",
          error_mode: :strict2,
          include_options_blacklist: [:error_mode],
          environment: environment,
        )
      end
      assert_empty(parse_lines)

      lines = deprecation_lines { @template.render!({ 'a' => 1 }) }

      assert_equal([expected_line(mode)], lines, "error_mode #{mode.inspect}")
    end
  end

  def test_parse_warns_once_for_each_mode_by_default
    environment = Environment.build(error_mode: :lax)

    lines = deprecation_lines do
      Template.parse("{{ a }}", environment: environment)
      Template.parse("{{ b }}", environment: environment)
      Template.parse("{{ c }}", error_mode: :warn, environment: environment)
    end

    assert_equal([expected_line(:lax), expected_line(:warn)], lines)
  end

  def test_parse_warns_on_every_call_when_enabled
    Deprecations.warn_on_every_call = true
    environment = Environment.build(error_mode: :strict, file_system: StubFileSystem.new('snippet' => '{{ a }}'))

    lines = deprecation_lines do
      Template.parse("{{ a }}", environment: environment)
      Template.parse("{% include 'snippet' %}", environment: environment).render!
    end

    assert_equal([expected_line(:strict)] * 3, lines)
  end

  def test_strict2_parse_warns_nothing
    Deprecations.warn_on_every_call = true
    environment = Environment.build(error_mode: :strict2, file_system: StubFileSystem.new('snippet' => '{{ a }}'))

    lines = deprecation_lines do
      Template.parse("{{ a }}", environment: environment)
      Template.parse("{% include 'snippet' %}", environment: environment).render!
      Template.parse("{{ a }}", error_mode: :strict2, environment: Environment.new)
    end

    assert_empty(lines)
  end

  def test_rigid_parse_does_not_warn_about_error_mode
    Deprecations.warn_on_every_call = true

    lines = deprecation_lines do
      Template.parse("{{ a }}", error_mode: :rigid, environment: Environment.build(error_mode: :strict2))
    end

    assert_empty(lines.grep(/error_mode/))
  end

  private

  def expected_line(mode)
    "[DEPRECATION] error_mode: #{mode.inspect} is deprecated. Use error_mode: :strict2 instead."
  end

  def deprecation_lines(&block)
    _out, err = capture_io(&block)
    err.lines
      .select { |line| line.start_with?('[DEPRECATION]') }
      .map { |line| line.sub(/ Called from .*\z/m, '') }
  end
end
