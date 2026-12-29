# frozen_string_literal: true

require "benchmark/ips"
require "liquid"

RubyVM::YJIT.enable if defined?(RubyVM::YJIT)

Benchmark.ips do |x|
  x.config(time: 10, warmup: 5)

  { "increment" => Liquid::Increment, "decrement" => Liquid::Decrement }.each do |name, tag|
    node = tag.parse(name, "count", nil, Liquid::ParseContext.new(error_mode: :strict2))
    context = Liquid::Context.new
    output = +""

    x.report(name) do
      node.render_to_output_buffer(context, output.clear)
    end
  end
end
