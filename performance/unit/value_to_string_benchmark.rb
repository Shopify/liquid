# frozen_string_literal: true

require "benchmark/ips"

# benchmark the tags and operators that turn a value into a string while rendering

require 'liquid'

RubyVM::YJIT.enable

ASSIGNS = {
  "text" => "only 19.99 today",
  "string" => "19.99",
  "integer" => 19,
  "array" => ["a", "b", 1],
}.freeze

TEMPLATES = {
  "contains string" => "{% if text contains string %}yes{% endif %}",
  "contains integer" => "{% if text contains integer %}yes{% endif %}",
  "cycle string" => "{% cycle string, 'b' %}",
  "cycle integer" => "{% cycle integer, 2 %}",
  "cycle array" => "{% cycle array, array %}",
}.transform_values do |source|
  Liquid::Template.parse("{% for i in (1..100) %}#{source}{% endfor %}", error_mode: :strict2)
end

Benchmark.ips do |x|
  x.config(time: 10, warmup: 5)

  TEMPLATES.each do |name, template|
    x.report(name) { template.render!(ASSIGNS) }
  end
end
