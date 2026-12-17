# frozen_string_literal: true

require 'benchmark/ips'
require 'liquid'

RubyVM::YJIT.enable if defined?(RubyVM::YJIT)

context = Liquid::Context.build(
  environments: { 'dynamic' => 'value' },
  static_environments: { 'static' => 'value' },
)
strict_context = Liquid::Context.build(environments: { 'dynamic' => 'value' })
strict_context.strict_variables = true

Benchmark.ips do |x|
  x.config(time: 5, warmup: 5)
  x.report('dynamic variable') { context.find_variable('dynamic') }
  x.report('static variable') { context.find_variable('static') }
  x.report('strict variable') { strict_context.find_variable('dynamic') }
end
