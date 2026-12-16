# frozen_string_literal: true

require "benchmark/ips"

# benchmark parsing each built-in tag's markup with the strict2 parser

require 'liquid'

RubyVM::YJIT.enable

TAG_SOURCES = {
  "assign" => "{% assign a = b | plus: 1 %}",
  "capture" => "{% capture a %}{% endcapture %}",
  "case" => "{% case a %}{% when 1 %}{% endcase %}",
  "cycle" => "{% cycle 'x', 'y' %}",
  "decrement" => "{% decrement a %}",
  "for" => "{% for item in items limit: 2 %}{% endfor %}",
  "if" => "{% if a > 1 and b %}{% endif %}",
  "include" => "{% include 'snippet' with a %}",
  "increment" => "{% increment a %}",
  "render" => "{% render 'snippet', value: a %}",
  "tablerow" => "{% tablerow item in items %}{% endtablerow %}",
  "variable" => "{{ a.b | append: 'c' }}",
}.freeze

ENVIRONMENT = Liquid::Environment.build(error_mode: :strict2)

Benchmark.ips do |x|
  x.config(time: 5, warmup: 2)

  TAG_SOURCES.each do |name, source|
    x.report("parse #{name}") do
      Liquid::Template.parse(source, environment: ENVIRONMENT)
    end
  end
end
