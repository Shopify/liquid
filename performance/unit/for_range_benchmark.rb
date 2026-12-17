# frozen_string_literal: true

require "benchmark/ips"
require "liquid"

Liquid::Environment.default.error_mode = :strict2

ARRAY_LOOP = "{% for item in items %}{{ item }}{% endfor %}"
RANGE_LOOP = "{% for item in (1..30) %}{{ item }}{% endfor %}"
DOTTED_RANGE_LOOP = "{% for item in (paths['..']..paths['...']) %}{{ item }}{% endfor %}"

Benchmark.ips do |x|
  x.config(time: 5, warmup: 5)

  x.report("strict2 for array parse") do
    Liquid::Template.parse(ARRAY_LOOP, error_mode: :strict2)
  end

  x.report("strict2 for range parse") do
    Liquid::Template.parse(RANGE_LOOP, error_mode: :strict2)
  end

  x.report("strict2 for dotted range parse") do
    Liquid::Template.parse(DOTTED_RANGE_LOOP, error_mode: :strict2)
  end
end
