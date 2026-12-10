# frozen_string_literal: true

require 'benchmark/ips'
require 'liquid'

class ValueTag < Liquid::Tag
  def render(context)
    context["value"]
  end
end

environment = Liquid::Environment.build { |env| env.register_tag("value", ValueTag) }
template = Liquid::Template.parse("{% value %}", environment: environment)
string = { "value" => "65" }
integer = { "value" => 65 }

Benchmark.ips do |x|
  x.report("custom tag returning a string") { template.render!(string) }
  x.report("custom tag returning an integer") { template.render!(integer) }
end
