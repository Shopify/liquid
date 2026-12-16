# frozen_string_literal: true

require "benchmark/ips"

# benchmark liquid lexing

require 'liquid'

RubyVM::YJIT.enable

EXPRESSIONS = [
  "foo[1..2].baz",
  "12.0",
  "foo.bar.based",
  "21 - 62",
  "foo.bar.baz",
  "foo > 12",
  "foo < 12",
  "foo <= 12",
  "foo >= 12",
  "foo <> 12",
  "foo == 12",
  "foo != 12",
  "foo contains 12",
  "foo contains 'bar'",
  "foo != 'bar'",
  "'foo' contains 'bar'",
  '234089',
  "foo | default: -1",
]

parse_context = Liquid::ParseContext.new

Benchmark.ips do |x|
  x.config(time: 10, warmup: 5)

  # Tags lex their markup through ParseContext#new_parser.
  x.report("Liquid::ParseContext#new_parser") do
    EXPRESSIONS.each do |expr|
      parse_context.new_parser(expr)
    end
  end

  x.compare!
end
