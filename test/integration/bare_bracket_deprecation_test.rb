# frozen_string_literal: true

require 'test_helper'

class BareBracketDeprecationTest < Minitest::Test
  include Liquid

  PARSER_LINE = "[DEPRECATION] Liquid::Parser.new(reject_bare_brackets:) is deprecated. Use self['key'] instead."
  CONTEXT_LINE = "[DEPRECATION] Liquid::Context#[] with a key that starts with [ is deprecated. Use self['key'] instead."

  def setup
    @warned = Deprecations.warned
    @warn_on_every_call = Deprecations.warn_on_every_call
    Deprecations.warned = Set.new
    Deprecations.warn_on_every_call = true
  end

  def teardown
    Deprecations.warned = @warned
    Deprecations.warn_on_every_call = @warn_on_every_call
  end

  def test_parser_option_warns_and_still_rejects_bare_brackets
    lines = deprecation_lines do
      error = assert_raises(SyntaxError) do
        Parser.new('["key"]', reject_bare_brackets: true).expression
      end
      assert_equal("Liquid syntax error: Bare bracket access is not allowed. Use self['...'] instead", error.message)
    end

    assert_equal([PARSER_LINE], lines)
  end

  def test_parser_option_set_to_false_warns_and_still_reads_bare_brackets
    lines = deprecation_lines do
      assert_equal('["key"]', Parser.new('["key"]', reject_bare_brackets: false).expression)
    end

    assert_equal([PARSER_LINE], lines)
  end

  def test_parser_without_the_option_warns_nothing
    lines = deprecation_lines do
      assert_equal('["key"]', Parser.new('["key"]').expression)
    end

    assert_empty(lines)
  end

  def test_parser_warning_names_the_code_that_builds_the_parser
    _out, err = capture_io { Parser.new('a', reject_bare_brackets: true) }

    assert_includes(err, "Called from #{__FILE__}:")
  end

  def test_strict2_parse_still_rejects_bare_brackets_and_warns_nothing
    lines = deprecation_lines do
      error = assert_raises(SyntaxError) do
        Template.parse('{{ ["key"] }}', error_mode: :strict2)
      end
      assert_match("Bare bracket access is not allowed", error.message)

      assert_equal('V', Template.parse("{{ self['key'] }}", error_mode: :strict2).render!('key' => 'V'))
    end

    assert_empty(lines)
  end

  def test_strict_parse_still_reads_bare_brackets_and_warns_nothing_about_them
    lines = deprecation_lines do
      assert_equal('V', Template.parse('{{ ["key"] }}', error_mode: :strict).render!('key' => 'V'))
    end

    assert_empty(lines.grep(/bracket|Context#\[\]/))
  end

  def test_context_lookup_with_a_bare_bracket_key_warns_and_keeps_its_value
    context = Context.new('key' => 'V', 'name' => 'key', 'a' => { 'b' => 'AB' })

    lines = deprecation_lines do
      assert_equal('V', context['["key"]'])
      assert_equal('V', context['[name]'])
      assert_equal('AB', context['["a"].b'])
      assert_equal('V', context[" \t[\"key\"]"])
      assert_nil(context['[]'])
    end

    assert_equal([CONTEXT_LINE] * 5, lines)
  end

  def test_context_lookup_without_a_bare_bracket_key_warns_nothing
    context = Context.new('key' => 'V', 'name' => 'b', 'a' => { 'b' => 'AB' })

    lines = deprecation_lines do
      assert_equal('V', context['key'])
      assert_equal('V', context[" key"])
      assert_equal('V', context["self['key']"])
      assert_equal('AB', context['a["b"]'])
      assert_equal('AB', context['a[name]'])
      assert_equal('[', context["'['"])
      assert_equal(1, context['1'])
      assert_nil(context[''])
      assert_nil(context[nil])
    end

    assert_empty(lines)
  end

  def test_context_warning_names_the_code_that_calls_it
    _out, err = capture_io { Context.new['["key"]'] }

    assert_includes(err, "Called from #{__FILE__}:")
  end

  def test_each_warning_shows_once_by_default
    Deprecations.warn_on_every_call = false
    context = Context.new('key' => 'V')

    lines = deprecation_lines do
      2.times do
        Parser.new('a', reject_bare_brackets: true)
        context['["key"]']
      end
    end

    assert_equal([PARSER_LINE, CONTEXT_LINE], lines)
  end

  private

  def deprecation_lines(&block)
    _out, err = capture_io(&block)
    err.lines
      .select { |line| line.start_with?('[DEPRECATION]') }
      .map { |line| line.sub(/ Called from .*\z/m, '') }
  end
end
