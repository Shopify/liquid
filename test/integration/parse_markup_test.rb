# frozen_string_literal: true

require 'test_helper'

class ParseMarkupTest < Minitest::Test
  include Liquid

  class ParseMarkupTag < Tag
    def initialize(tag_name, markup, parse_context)
      super
      parse_with_selected_parser(markup)
    end

    def render(context)
      context.evaluate(@expression).to_s
    end

    private

    def parse_markup(markup)
      parser = @parse_context.new_parser(markup)
      @expression = safe_parse_expression(parser)
      parser.consume(:end_of_string)
    end
  end

  class Strict2ParseTag < Tag
    def initialize(tag_name, markup, parse_context)
      super
      parse_with_selected_parser(markup)
    end

    def render(context)
      context.evaluate(@expression).to_s
    end

    private

    def strict2_parse(markup)
      parser = @parse_context.new_parser(markup)
      @expression = safe_parse_expression(parser)
      parser.consume(:end_of_string)
    end
  end

  class BothParsersTag < ParseMarkupTag
    private

    def strict2_parse(_markup)
      raise "strict2_parse must not run when parse_markup is defined below it"
    end

    def parse_markup(markup)
      super
    end
  end

  class Strict2ParseCycle < Cycle
    attr_reader :strict2_parse_ran

    private

    def strict2_parse(markup)
      super
      @strict2_parse_ran = true
    end
  end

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

  def test_built_in_tags_parse_without_deprecation
    Deprecations.warn_on_every_call = true
    source = <<~LIQUID
      {% assign a = 1 | plus: 1 %}
      {% capture c %}{{ a }}{% endcapture %}
      {% case a %}
        {% when 2 %}two
      {% endcase %}
      {% cycle 'x', 'y' %}
      {% increment i %}
      {% decrement d %}
      {% if a > 1 and c %}
        yes
      {% endif %}
      {% for item in (1..2) %}
        {{ item }}
      {% endfor %}
      {% tablerow item in (1..2) %}
        {{ item }}
      {% endtablerow %}
      {% include 'snippet' with a %}
      {% render 'snippet', value: a %}
    LIQUID

    lines = deprecation_lines do
      [:strict2, :warn].each do |mode|
        environment = Environment.build(error_mode: :strict2, file_system: StubFileSystem.new('snippet' => '{{ a }}'))
        Template.parse(source, error_mode: mode, environment: environment).render!
      end
    end

    assert_empty(lines.grep(/strict2_parse/))
  end

  def test_tag_with_parse_markup_parses_without_deprecation
    lines = deprecation_lines do
      assert_equal('ok', render_tag(ParseMarkupTag, "{% custom a %}", 'a' => 'ok'))
    end

    assert_empty(lines)
  end

  def test_tag_with_only_strict2_parse_still_parses_and_warns
    lines = deprecation_lines do
      assert_equal('ok', render_tag(Strict2ParseTag, "{% custom a %}", 'a' => 'ok'))
    end

    assert_equal([expected_line(Strict2ParseTag)], lines)
  end

  def test_parse_markup_wins_over_strict2_parse_above_it
    lines = deprecation_lines do
      assert_equal('ok', render_tag(BothParsersTag, "{% custom a %}", 'a' => 'ok'))
    end

    assert_empty(lines)
  end

  def test_subclass_strict2_parse_overrides_built_in_parse_markup
    environment = Environment.build(error_mode: :strict2) { |env| env.register_tag('custom', Strict2ParseCycle) }
    template = nil

    lines = deprecation_lines do
      template = Template.parse("{% custom 'x', 'y' %}", environment: environment)
    end

    assert(template.root.nodelist.first.strict2_parse_ran)
    assert_equal('x', template.render!)
    assert_equal([expected_line(Strict2ParseCycle)], lines)
  end

  def test_strict2_parse_warns_once_for_each_class_by_default
    lines = deprecation_lines do
      2.times { render_tag(Strict2ParseTag, "{% custom a %}") }
      render_tag(Strict2ParseCycle, "{% custom 'x' %}")
    end

    assert_equal([expected_line(Strict2ParseTag), expected_line(Strict2ParseCycle)], lines)
  end

  def test_strict2_parse_warns_on_every_call_when_enabled
    Deprecations.warn_on_every_call = true

    lines = deprecation_lines do
      render_tag(Strict2ParseTag, "{% custom a %}{% custom b %}")
    end

    assert_equal([expected_line(Strict2ParseTag)] * 2, lines)
  end

  def test_strict2_parse_syntax_error_keeps_its_context
    environment = Environment.build(error_mode: :strict2) { |env| env.register_tag('custom', Strict2ParseTag) }

    error = assert_raises(SyntaxError) do
      capture_io { Template.parse("\n{% custom a b %}", line_numbers: true, environment: environment) }
    end

    assert_equal(2, error.line_number)
    assert_equal('in "a b"', error.markup_context)
  end

  private

  def render_tag(tag_class, source, assigns = {})
    environment = Environment.build(error_mode: :strict2) { |env| env.register_tag('custom', tag_class) }
    Template.parse(source, environment: environment).render!(assigns)
  end

  def expected_line(tag_class)
    "[DEPRECATION] #{tag_class}#strict2_parse is deprecated. Use #{tag_class}#parse_markup instead."
  end

  def deprecation_lines(&block)
    _out, err = capture_io(&block)
    err.lines
      .select { |line| line.start_with?('[DEPRECATION]') }
      .map { |line| line.sub(/ Called from .*\z/m, '') }
  end
end
