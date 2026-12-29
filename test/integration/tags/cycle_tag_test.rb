# frozen_string_literal: true

require 'test_helper'

class CycleTagTest < Minitest::Test
  def test_simple_cycle_inside_for_loop
    template = <<~LIQUID
      {%- for i in (1..3) -%}
        {%- cycle '1', '2', '3' -%}
      {%- endfor -%}
    LIQUID

    assert_template_result("123", template)
  end

  def test_cycle_keeps_commas_in_quoted_values
    template = "{% for i in (1..4) %}[{% cycle 'a,b', 'c' %}]{% endfor %}"
    assert_template_result("[a,b][c][a,b][c]", template)
  end

  def test_named_cycle_keeps_commas_in_quoted_values
    template = '{% for i in (1..4) %}[{% cycle "group": "1,2", "3" %}]{% endfor %}'
    assert_template_result("[1,2][3][1,2][3]", template)
  end

  def test_cycle_with_spaces_in_a_bracketed_group_name
    with_error_modes(:lax, :strict) do
      template = "{% cycle [ 'n' ]: 'a', 'b' %}{% cycle ['n']: 'a', 'b' %}"
      assert_template_result("ab", template, { "n" => "group" })
    end
  end

  def test_cycle_with_spaces_in_a_variable_lookup
    template = "{% cycle item . label, 'other' %}"
    assert_template_result("first", template, { "item" => { "label" => "first" } })
  end

  def test_cycle_still_skips_nil_values_in_legacy_modes
    with_error_modes(:lax, :strict) do
      template = "{% cycle nil, null, 'a', 'b' %}{% cycle 'a', 'b' %}"
      assert_template_result("ab", template)
    end
  end

  def test_cycle_keeps_quoted_commas_alongside_legacy_lookups
    with_error_modes(:lax, :strict, :warn) do
      template = "{% for i in (1..3) %}[{% cycle .5, 'a,b', .4 %}]{% endfor %}"
      assert_template_result("[five][a,b][four]", template, { "5" => "five", "4" => "four" })
    end
  end

  def test_cycle_with_variables_inside_for_loop
    template = <<~LIQUID
      {%- assign a = 1 -%}
      {%- assign b = 2 -%}
      {%- assign c = 3 -%}
      {%- for i in (1..3) -%}
        {% cycle a, b, c %}
      {%- endfor -%}
    LIQUID

    assert_template_result("123", template)
  end

  def test_cycle_named_groups_string
    template = <<~LIQUID
      {%- for i in (1..3) -%}
        {%- cycle 'placeholder1': 1, 2, 3 -%}
        {%- cycle 'placeholder2': 1, 2, 3 -%}
      {%- endfor -%}
    LIQUID

    assert_template_result("112233", template)
  end

  def test_cycle_named_groups_vlookup
    template = <<~LIQUID
      {%- assign placeholder1 = 'placeholder1' -%}
      {%- assign placeholder2 = 'placeholder2' -%}
      {%- for i in (1..3) -%}
        {%- cycle placeholder1: 1, 2, 3 -%}
        {%- cycle placeholder2: 1, 2, 3 -%}
      {%- endfor -%}
    LIQUID

    assert_template_result("112233", template)
  end

  def test_unnamed_cycle_have_independent_counters_when_used_with_lookups
    template = <<~LIQUID
      {%- assign a = "1" -%}
      {%- for i in (1..3) -%}
        {%- cycle a, "2" -%}
        {%- cycle a, "2" -%}
      {%- endfor -%}
    LIQUID

    assert_template_result("112211", template)
  end

  def test_unnamed_cycle_dependent_counter_when_used_with_literal_values
    template = <<~LIQUID
      {%- cycle "1", "2" -%}
      {%- cycle "1", "2" -%}
      {%- cycle "1", "2" -%}
    LIQUID

    assert_template_result("121", template)
  end

  def test_optional_trailing_comma
    template = <<~LIQUID
      {%- cycle "1", "2", -%}
      {%- cycle "1", "2", -%}
      {%- cycle "1", "2", -%}
      {%- cycle "1", -%}
    LIQUID

    assert_template_result("1211", template)
  end

  def test_cycle_tag_without_arguments
    error = assert_raises(Liquid::SyntaxError) do
      Template.parse("{% cycle %}")
    end

    assert_match(/Syntax Error in 'cycle' - Valid syntax: cycle \[name :\] var/, error.message)
  end

  def test_cycle_tag_with_error_mode
    # QuotedFragment is more permissive than what Parser#expression allows.
    template1 = "{% assign 5 = 'b' %}{% cycle .5, .4 %}"
    template2 = "{% cycle .5: 'a', 'b' %}"

    with_error_modes(:lax, :strict) do
      assert_template_result("b", template1)
      assert_template_result("a", template2)
    end

    with_error_modes(:strict2) do
      error1 = assert_raises(Liquid::SyntaxError) { Template.parse(template1) }
      error2 = assert_raises(Liquid::SyntaxError) { Template.parse(template2) }

      assert_match(/Liquid syntax error:/, error1.message)
      assert_match(/Liquid syntax error: \[:dot, "."\] is not a valid expression/, error2.message)
    end
  end

  def test_cycle_with_trailing_elements
    assignments = "{% assign a = 'A' %}{% assign n = 'N' %}"

    template1 = "#{assignments}{% cycle       'a'  'b', 'c' %}"
    template2 = "#{assignments}{% cycle name: 'a'  'b', 'c' %}"
    template3 = "#{assignments}{% cycle name: 'a', 'b'  'c' %}"
    template4 = "#{assignments}{% cycle n  e: 'a', 'b', 'c' %}"
    template5 = "#{assignments}{% cycle n  e  'a', 'b', 'c' %}"

    with_error_modes(:lax, :strict) do
      assert_template_result("a", template1)
      assert_template_result("a", template2)
      assert_template_result("a", template3)
      assert_template_result("N", template4)
      assert_template_result("N", template5)
    end

    with_error_modes(:strict2) do
      error1 = assert_raises(Liquid::SyntaxError) { Template.parse(template1) }
      error2 = assert_raises(Liquid::SyntaxError) { Template.parse(template2) }
      error3 = assert_raises(Liquid::SyntaxError) { Template.parse(template3) }
      error4 = assert_raises(Liquid::SyntaxError) { Template.parse(template4) }
      error5 = assert_raises(Liquid::SyntaxError) { Template.parse(template5) }

      expected_error = /Expected end_of_string but found/

      assert_match(expected_error, error1.message)
      assert_match(expected_error, error2.message)
      assert_match(expected_error, error3.message)
      assert_match(expected_error, error4.message)
      assert_match(expected_error, error5.message)
    end
  end

  def test_cycle_name_with_invalid_expression
    template = <<~LIQUID
      {% for i in (1..3) %}
        {% cycle foo=>bar: "a", "b" %}
      {% endfor %}
    LIQUID

    with_error_modes(:lax, :strict) do
      refute_nil(Template.parse(template))
    end

    with_error_modes(:strict2) do
      error = assert_raises(Liquid::SyntaxError) { Template.parse(template) }
      assert_match(/Unexpected character =/, error.message)
    end
  end

  def test_cycle_variable_with_invalid_expression
    template = <<~LIQUID
      {% for i in (1..3) %}
        {% cycle foo=>bar, "a", "b" %}
      {% endfor %}
    LIQUID

    with_error_modes(:lax, :strict) do
      refute_nil(Template.parse(template))
    end

    with_error_modes(:strict2) do
      error = assert_raises(Liquid::SyntaxError) { Template.parse(template) }
      assert_match(/Unexpected character =/, error.message)
    end
  end
end
