# frozen_string_literal: true

require 'test_helper'

class LiquidIncluder
  include Liquid

  def self.read
    QuotedFragment
  end
end

class RegexConstantsDeprecationTest < Minitest::Test
  REGEX_ALTERNATIVE = "Liquid::Parser or a regex of your own"
  CONSTANT_ALTERNATIVE = "Liquid::Parser or a constant of your own"

  DEPRECATED_CONSTANTS = {
    "Liquid::FilterSeparator" => REGEX_ALTERNATIVE,
    "Liquid::ArgumentSeparator" => REGEX_ALTERNATIVE,
    "Liquid::FilterArgumentSeparator" => REGEX_ALTERNATIVE,
    "Liquid::VariableAttributeSeparator" => REGEX_ALTERNATIVE,
    "Liquid::VariableSegment" => REGEX_ALTERNATIVE,
    "Liquid::VariableIncompleteEnd" => REGEX_ALTERNATIVE,
    "Liquid::QuotedString" => REGEX_ALTERNATIVE,
    "Liquid::QuotedFragment" => REGEX_ALTERNATIVE,
    "Liquid::TagAttributes" => REGEX_ALTERNATIVE,
    "Liquid::AnyStartingTag" => REGEX_ALTERNATIVE,
    "Liquid::PartialTemplateParser" => REGEX_ALTERNATIVE,
    "Liquid::TemplateParser" => REGEX_ALTERNATIVE,
    "Liquid::VariableParser" => REGEX_ALTERNATIVE,
    "Liquid::Variable::FilterMarkupRegex" => REGEX_ALTERNATIVE,
    "Liquid::Variable::FilterParser" => REGEX_ALTERNATIVE,
    "Liquid::Variable::FilterArgsRegex" => REGEX_ALTERNATIVE,
    "Liquid::Variable::JustTagAttributes" => REGEX_ALTERNATIVE,
    "Liquid::Variable::MarkupWithQuotedFragment" => REGEX_ALTERNATIVE,
    "Liquid::Expression::RANGES_REGEX" => REGEX_ALTERNATIVE,
    "Liquid::Expression::DOT" => CONSTANT_ALTERNATIVE,
    "Liquid::Expression::ZERO" => CONSTANT_ALTERNATIVE,
    "Liquid::Expression::NINE" => CONSTANT_ALTERNATIVE,
    "Liquid::Expression::DASH" => CONSTANT_ALTERNATIVE,
  }.freeze

  # Each constant's value in Liquid 5.14, as `inspect` prints it.
  VALUES = {
    "Liquid::FilterSeparator" => "/\\|/",
    "Liquid::ArgumentSeparator" => "\",\"",
    "Liquid::FilterArgumentSeparator" => "\":\"",
    "Liquid::VariableAttributeSeparator" => "\".\"",
    "Liquid::VariableSegment" => "/[\\w\\-]/",
    "Liquid::VariableIncompleteEnd" => "/\\}\\}?/",
    "Liquid::QuotedString" => "/\"[^\"]*\"|'[^']*'/",
    "Liquid::QuotedFragment" => "/(?-mix:\"[^\"]*\"|'[^']*')|(?:[^\\s,\\|'\"]|(?-mix:\"[^\"]*\"|'[^']*'))+/",
    "Liquid::TagAttributes" => "/(\\w[\\w-]*)\\s*\\:\\s*((?-mix:(?-mix:\"[^\"]*\"|'[^']*')|(?:[^\\s,\\|'\"]|(?-mix:\"[^\"]*\"|'[^']*'))+))/",
    "Liquid::AnyStartingTag" => "/(?-mix:\\{\\%)|(?-mix:\\{\\{)/",
    "Liquid::PartialTemplateParser" => "/(?-mix:\\{\\%).*?(?-mix:\\%\\})|(?-mix:\\{\\{).*?(?-mix:\\}\\}?)/m",
    "Liquid::TemplateParser" => "/((?m-ix:(?-mix:\\{\\%).*?(?-mix:\\%\\})|(?-mix:\\{\\{).*?(?-mix:\\}\\}?))|(?-mix:(?-mix:\\{\\%)|(?-mix:\\{\\{)))/m",
    "Liquid::VariableParser" => "/\\[(?>[^\\[\\]]+|\\g<0>)*\\]|(?-mix:[\\w\\-])+\\??/",
    "Liquid::Variable::FilterMarkupRegex" => "/(?-mix:\\|)\\s*(.*)/m",
    "Liquid::Variable::FilterParser" => "/(?:\\s+|(?-mix:(?-mix:\"[^\"]*\"|'[^']*')|(?:[^\\s,\\|'\"]|(?-mix:\"[^\"]*\"|'[^']*'))+)|,)+/",
    "Liquid::Variable::FilterArgsRegex" => "/(?::|,)\\s*((?:\\w+\\s*\\:\\s*)?(?-mix:(?-mix:\"[^\"]*\"|'[^']*')|(?:[^\\s,\\|'\"]|(?-mix:\"[^\"]*\"|'[^']*'))+))/",
    "Liquid::Variable::JustTagAttributes" => "/\\A(?-mix:(\\w[\\w-]*)\\s*\\:\\s*((?-mix:(?-mix:\"[^\"]*\"|'[^']*')|(?:[^\\s,\\|'\"]|(?-mix:\"[^\"]*\"|'[^']*'))+)))\\z/",
    "Liquid::Variable::MarkupWithQuotedFragment" => "/((?-mix:(?-mix:\"[^\"]*\"|'[^']*')|(?:[^\\s,\\|'\"]|(?-mix:\"[^\"]*\"|'[^']*'))+))(.*)/m",
    "Liquid::Expression::RANGES_REGEX" => "/\\A\\(\\s*(?>(\\S+)\\s*\\.\\.)\\s*(\\S+)\\s*\\)\\z/",
    "Liquid::Expression::DOT" => "46",
    "Liquid::Expression::ZERO" => "48",
    "Liquid::Expression::NINE" => "57",
    "Liquid::Expression::DASH" => "45",
  }.freeze

  TEMPLATES = [
    "{{ product.title | upcase | append: '!' }}",
    "{{ 'a,b' | split: ',' | join: ', ' }}",
    "{{ list[0] }}{{ list.first }}{{ hash['key'] }}",
    "{{ -1 | abs }}{{ 1.5 | plus: 2 }}",
    "{% assign x = product.title | downcase %}{{ x }}",
    "{% capture c %}{{ x }}{% endcapture %}{{ c }}",
    "{% if a == 1 and b != 2 or c contains 'x' %}y{% elsif d %}z{% else %}w{% endif %}",
    "{% unless a %}u{% endunless %}",
    "{% case a %}{% when 1, 2 %}one{% when 'x' or 'y' %}x{% else %}other{% endcase %}",
    "{% for i in (1..3) reversed limit: 2 offset: 1 %}{{ i }}{% cycle 'a', 'b' %}{% endfor %}",
    "{% for item in list %}{% cycle 'group': 'a', 'b' %}{% break %}{% endfor %}",
    "{% tablerow i in list cols: 2 limit: 2 %}{{ i }}{% endtablerow %}",
    "{% increment n %}{% decrement n %}",
    "{% include 'snippet' with product as p %}{% include 'snippet', a: 1 %}",
    "{% render 'snippet', a: 1 %}{% render 'snippet' for list as p %}",
    "{% liquid\n  assign y = 2\n  echo y | plus: 1\n%}",
    "{% comment %}x{% endcomment %}{% raw %}{{ x }}{% endraw %}",
  ].freeze

  def setup
    @warned = Liquid::Deprecations.warned
    @warn_on_every_call = Liquid::Deprecations.warn_on_every_call
    Liquid::Deprecations.warned = Set.new
    Liquid::Deprecations.warn_on_every_call = true
  end

  def teardown
    Liquid::Deprecations.warned = @warned
    Liquid::Deprecations.warn_on_every_call = @warn_on_every_call
  end

  def test_reading_each_constant_by_its_full_name_warns
    DEPRECATED_CONSTANTS.each do |name, alternative|
      lines = deprecation_lines { read_constant(name) }

      assert_equal(["[DEPRECATION] #{name} is deprecated. Use #{alternative} instead."], lines, name)
    end
  end

  def test_reading_each_constant_returns_its_value
    VALUES.each do |name, inspected|
      value = nil
      capture_io { value = read_constant(name) }

      assert_equal(inspected, value.inspect, name)
      assert_predicate(value, :frozen?, name) if value.is_a?(String)
    end
  end

  def test_constants_keep_their_values
    capture_io do
      assert_equal('"arg 1"', '"arg 1" x'[Liquid::QuotedFragment])
      assert_equal([["cols", "2"]], 'cols: 2'.scan(Liquid::TagAttributes))
      assert_equal(["var", "[0]"], 'var[0]'.scan(Liquid::VariableParser))
      assert_equal(",", Liquid::ArgumentSeparator)
      assert_equal(".".ord, Liquid::Expression::DOT)
    end
  end

  def test_warning_names_the_line_that_reads_the_constant
    line = __LINE__ + 1
    lines = deprecation_lines(keep_location: true) { Liquid::QuotedFragment }

    assert_equal(1, lines.size)
    assert_match(/ Called from #{Regexp.escape(__FILE__)}:#{line}:/, lines.first)
  end

  def test_const_get_warns
    lines = deprecation_lines { Liquid.const_get(:QuotedFragment) }

    assert_equal(["[DEPRECATION] Liquid::QuotedFragment is deprecated. Use #{REGEX_ALTERNATIVE} instead."], lines)
  end

  def test_bare_read_after_including_liquid_warns
    value = nil
    lines = deprecation_lines { value = LiquidIncluder.read }

    assert_equal(VALUES["Liquid::QuotedFragment"], value.inspect)
    assert_equal(["[DEPRECATION] Liquid::QuotedFragment is deprecated. Use #{REGEX_ALTERNATIVE} instead."], lines)
  end

  def test_reading_through_a_subclass_warns_with_the_owner
    subclass = Class.new(Liquid::Variable)

    lines = deprecation_lines { subclass::FilterParser }

    assert_equal(["[DEPRECATION] Liquid::Variable::FilterParser is deprecated. Use #{REGEX_ALTERNATIVE} instead."], lines)
  end

  def test_constants_warn_once_for_each_name_by_default
    Liquid::Deprecations.warn_on_every_call = false

    lines = deprecation_lines do
      read_constant("Liquid::QuotedFragment")
      read_constant("Liquid::QuotedFragment")
      read_constant("Liquid::TagAttributes")
    end

    assert_equal(2, lines.size)
  end

  def test_unknown_constant_still_raises_name_error
    error = assert_raises(NameError) { Liquid::NoSuchConstant }

    assert_match(/uninitialized constant Liquid::NoSuchConstant/, error.message)
  end

  def test_parsing_and_rendering_reads_no_deprecated_constant
    file_system = StubFileSystem.new('snippet' => "{{ p.title | default: a }}")
    assigns = {
      'product' => { 'title' => 'Shoe' },
      'list' => [1, 2, 3],
      'hash' => { 'key' => 'v' },
      'a' => 1,
      'b' => 3,
      'c' => 'xyz',
    }

    [:lax, :warn, :strict, :strict2].each do |mode|
      environment = Liquid::Environment.build(error_mode: mode, file_system: file_system)

      lines = deprecation_lines do
        TEMPLATES.each do |source|
          Liquid::Template.parse(source, environment: environment).render!(assigns)
        end
      end

      assert_empty(lines.grep(/#{DEPRECATED_CONSTANTS.keys.map { |name| Regexp.escape(name) }.join("|")} is deprecated/), "error_mode #{mode.inspect}")
    end
  end

  private

  def read_constant(name)
    owner_name, _, constant = name.rpartition("::")
    # rubocop:disable Security/Eval
    eval("#{owner_name}::#{constant}", binding, __FILE__, __LINE__)
    # rubocop:enable Security/Eval
  end

  def deprecation_lines(keep_location: false, &block)
    _out, err = capture_io(&block)
    lines = err.lines.select { |line| line.start_with?('[DEPRECATION]') }
    return lines if keep_location

    lines.map { |line| line.sub(/ Called from .*\z/m, '') }
  end
end
