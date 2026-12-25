# frozen_string_literal: true

require 'benchmark'
require 'liquid/file_system'

RubyVM::YJIT.enable if defined?(RubyVM::YJIT)

file_system = Liquid::LocalFileSystem.new("/some/path")

Benchmark.bmbm do |x|
  %w[mypartial dir/mypartial].each do |name|
    x.report("LocalFileSystem#full_path(#{name})") do
      100_000.times { file_system.full_path(name) }
    end
  end
end
