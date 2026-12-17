# frozen_string_literal: true

require "benchmark/ips"

# benchmark building a Liquid::ParseContext, which every Template#parse does

require 'liquid'

RubyVM::YJIT.enable

# Deprecated error modes warn once for each name, so keep the benchmark output clean.
module Warning
  def self.warn(message, *)
    super unless message.start_with?("[DEPRECATION]")
  end
end

Benchmark.ips do |x|
  x.config(time: 10, warmup: 5)

  [:strict2, :strict, :lax].each do |mode|
    options = { error_mode: mode }.freeze
    x.report("Liquid::ParseContext.new (#{mode})") do
      Liquid::ParseContext.new(options)
    end
  end

  x.compare!
end
