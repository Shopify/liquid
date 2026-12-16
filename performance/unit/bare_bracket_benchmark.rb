# frozen_string_literal: true

require "benchmark/ips"

# benchmark Liquid::Context#[] and ParseContext#new_parser, the two paths that check for bare brackets

require 'liquid'

RubyVM::YJIT.enable

context = Liquid::Context.new(
  "product" => { "title" => "Snowboard", "tags" => ["winter", "sale"] },
  "name" => "product",
)

KEYS = [
  "product",
  "product.title",
  "product.tags.first",
  "product['title']",
  "self['product']",
  " product",
].freeze

parse_contexts = [:strict2, :strict].to_h do |mode|
  [mode, Liquid::ParseContext.new(error_mode: mode)]
end

Benchmark.ips do |x|
  x.config(time: 10, warmup: 5)

  x.report("Liquid::Context#[]") do
    KEYS.each { |key| context[key] }
  end

  parse_contexts.each do |mode, parse_context|
    x.report("Liquid::ParseContext#new_parser (#{mode})") do
      parse_context.new_parser("product.title | upcase")
    end
  end
end
