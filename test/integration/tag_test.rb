# frozen_string_literal: true

require 'test_helper'

class TagTest < Minitest::Test
  include Liquid

  def test_legacy_render_results_are_appended_as_text
    tag = Class.new(Tag) do
      def render(context)
        context.registers[:value]
      end
    end
    string_like = Object.new
    def string_like.to_str
      "text"
    end

    with_custom_tag("value", tag) do
      template = Template.parse("total={% value %}")
      assert_equal("total=65", template.render!({}, registers: { value: 65 }))
      assert_equal("total=-1", template.render!({}, registers: { value: -1 }))
      assert_equal("total=1.5", template.render!({}, registers: { value: 1.5 }))
      assert_equal("total=items", template.render!({}, registers: { value: :items }))
      assert_equal("total=12", template.render!({}, registers: { value: [1, [2]] }))
      assert_equal("total=text", template.render!({}, registers: { value: string_like }))
    end
  end

  def test_custom_tags_have_a_default_render_to_output_buffer_method_for_backwards_compatibility
    klass1 = Class.new(Tag) do
      def render(*)
        'hello'
      end
    end

    with_custom_tag('blabla', klass1) do
      template = Liquid::Template.parse("{% blabla %}")

      assert_equal('hello', template.render)

      buf    = +''
      output = template.render({}, output: buf)
      assert_equal('hello', output)
      assert_equal('hello', buf)
      assert_equal(buf.object_id, output.object_id)
    end

    klass2 = Class.new(klass1) do
      def render(*)
        'foo' + super + 'bar'
      end
    end

    with_custom_tag('blabla', klass2) do
      template = Liquid::Template.parse("{% blabla %}")

      assert_equal('foohellobar', template.render)

      buf    = +''
      output = template.render({}, output: buf)
      assert_equal('foohellobar', output)
      assert_equal('foohellobar', buf)
      assert_equal(buf.object_id, output.object_id)
    end
  end
end
