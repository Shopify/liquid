# frozen_string_literal: true

require 'test_helper'

class WarningsDeprecationTest < Minitest::Test
  include Liquid

  WARN_MODE_SOURCE = '{% if ~~~ %}{{%%%}}{% else %}{{ hello. }}{% endif %}'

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

  def test_template_warnings_warns_and_returns_the_syntax_errors
    template = Template.parse(WARN_MODE_SOURCE, error_mode: :warn)

    line = __LINE__ + 1
    lines = warnings_deprecation_lines { @warnings = template.warnings }

    assert_equal(
      ["[DEPRECATION] Template#warnings is deprecated. Use error_mode: :strict2 instead. Called from #{__FILE__}:#{line}"],
      lines.map { |l| l.sub(/:in .*\z/, '') },
    )
    assert_equal(
      [
        'Unexpected character ~ in "~~~"',
        'Unexpected character % in "{{%%%}}"',
        'Expected id but found end_of_string in "{{ hello. }}"',
      ],
      @warnings.map { |e| e.to_s(false) },
    )
  end

  def test_template_warnings_returns_the_same_values_as_before
    assert_nil(silence_deprecations { Template.new.warnings })
    assert_equal([], silence_deprecations { Template.parse('{{ a }}', error_mode: :strict2).warnings })
    assert_equal([], silence_deprecations { Template.parse('{{ a }}', error_mode: :warn).warnings })
  end

  def test_parse_context_warnings_warns_and_returns_the_syntax_errors
    parse_context = ParseContext.new(error_mode: :warn)
    template = Template.parse(WARN_MODE_SOURCE, parse_context)

    line = __LINE__ + 1
    lines = warnings_deprecation_lines { @warnings = parse_context.warnings }

    assert_equal(
      ["[DEPRECATION] ParseContext#warnings is deprecated. Use error_mode: :strict2 instead. Called from #{__FILE__}:#{line}"],
      lines.map { |l| l.sub(/:in .*\z/, '') },
    )
    assert_equal(3, @warnings.size)
    assert_same(@warnings, silence_deprecations { template.warnings })
  end

  def test_parse_context_warnings_is_empty_before_a_parse
    assert_equal([], silence_deprecations { ParseContext.new.warnings })
  end

  def test_parsing_in_warn_mode_does_not_report_the_deprecation
    lines = warnings_deprecation_lines do
      Template.parse(WARN_MODE_SOURCE, error_mode: :warn)
      Template.parse("{% if 1 =! 2 %}ok{% endif %}", error_mode: :warn)
    end

    assert_empty(lines)
  end

  def test_each_method_warns_once_by_default
    template = Template.parse(WARN_MODE_SOURCE, error_mode: :warn)
    parse_context = ParseContext.new

    lines = warnings_deprecation_lines do
      2.times { template.warnings }
      2.times { parse_context.warnings }
    end

    assert_equal(2, lines.size)
    assert_match(/\A\[DEPRECATION\] Template#warnings is deprecated/, lines[0])
    assert_match(/\A\[DEPRECATION\] ParseContext#warnings is deprecated/, lines[1])
  end

  def test_each_call_warns_when_warn_on_every_call_is_on
    Deprecations.warn_on_every_call = true
    template = Template.parse(WARN_MODE_SOURCE, error_mode: :warn)
    parse_context = ParseContext.new

    lines = warnings_deprecation_lines do
      2.times { template.warnings }
      2.times { parse_context.warnings }
    end

    assert_equal(4, lines.size)
  end

  def test_context_warnings_warns_and_returns_the_same_list
    context = Context.new

    line = __LINE__ + 1
    lines = warnings_deprecation_lines { @warnings = context.warnings }

    assert_equal(
      ["[DEPRECATION] Context#warnings is deprecated. Use Context#errors instead. Called from #{__FILE__}:#{line}"],
      lines.map { |l| l.sub(/:in .*\z/, '') },
    )
    assert_equal([], @warnings)
    assert_same(@warnings, silence_deprecations { context.warnings })
  end

  def test_isolated_subcontext_shares_the_list_without_the_deprecation
    context = Context.new

    lines = warnings_deprecation_lines { @subcontext = context.new_isolated_subcontext }

    assert_empty(lines)
    assert_same(silence_deprecations { context.warnings }, silence_deprecations { @subcontext.warnings })
  end

  def test_render_tag_does_not_report_the_deprecation
    environment = Environment.build(file_system: StubFileSystem.new('snippet' => 'in snippet'))
    template = Template.parse("{% render 'snippet' %}", environment: environment)

    lines = warnings_deprecation_lines { assert_equal('in snippet', template.render!) }

    assert_empty(lines)
  end

  private

  # Other deprecations, such as the one for the :warn error mode itself, are left out.
  def warnings_deprecation_lines(&block)
    _out, err = capture_io(&block)
    err.lines.map(&:chomp).select { |line| line.match?(/\A\[DEPRECATION\] \w+#warnings /) }
  end

  def silence_deprecations
    result = nil
    capture_io { result = yield }
    result
  end
end
