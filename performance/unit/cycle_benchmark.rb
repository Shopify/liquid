# frozen_string_literal: true

require "benchmark/ips"
require "liquid"

RubyVM::YJIT.enable

Benchmark.ips do |x|
  x.config(time: 10, warmup: 5)

  [:lax, :strict, :strict2].each do |mode|
    context = Liquid::ParseContext.new(error_mode: mode)

    x.report("simple cycle (#{mode})") do
      Liquid::Cycle.parse("cycle", "'odd', 'even'", nil, context)
    end

    x.report("quoted comma (#{mode})") do
      Liquid::Cycle.parse("cycle", "'name': 'a,b', 'c'", nil, context)
    end

    next if mode == :strict2

    x.report("leading dots (#{mode})") do
      Liquid::Cycle.parse("cycle", ".5, .4", nil, context)
    end
  end
end
