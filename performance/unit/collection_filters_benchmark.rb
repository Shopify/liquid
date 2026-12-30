# frozen_string_literal: true

require 'benchmark/ips'
require 'liquid'

RubyVM::YJIT.enable if defined?(RubyVM::YJIT)

context = Liquid::Context.new
products = Array.new(100) { |i| { "price" => 100 - i, "available" => i.even? } }

Benchmark.ips do |x|
  x.config(time: 5, warmup: 2)

  x.report("find first match") { context.invoke("find", products, "available") }
  x.report("where") { context.invoke("where", products, "available") }
  x.report("sort by price") { context.invoke("sort", products, "price") }
  x.report("sum prices") { context.invoke("sum", products, "price") }
end
