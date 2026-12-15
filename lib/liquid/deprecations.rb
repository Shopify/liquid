# frozen_string_literal: true

require "set"

module Liquid
  class Deprecations
    class << self
      attr_accessor :warned

      # When true, every call warns, so a test suite finds every caller of a deprecated API.
      # When false (the default), each name warns once per process.
      attr_accessor :warn_on_every_call

      Deprecations.warned = Set.new
      Deprecations.warn_on_every_call = false

      def warn(name, alternative)
        return if !warn_on_every_call && warned.include?(name)

        warned << name

        caller_location = caller_locations(2, 1).first
        Warning.warn("[DEPRECATION] #{name} is deprecated. Use #{alternative} instead. Called from #{caller_location}\n")
      end
    end
  end
end
