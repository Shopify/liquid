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

    # Deprecates constants that Liquid itself still reads. Each one becomes private: Liquid's own
    # code reads it by its bare name and warns nothing, and a read by its full name, such as
    # `Liquid::QuotedFragment`, warns and returns the same value.
    module Constants
      def deprecate_constants(*names, alternative:)
        private_constant(*names)
        @deprecated_constants ||= {}
        names.each { |name| @deprecated_constants[name] = alternative }
      end

      def const_missing(name)
        owner = ancestors.find do |mod|
          mod.instance_variable_defined?(:@deprecated_constants) && mod.instance_variable_get(:@deprecated_constants).key?(name)
        end
        return super unless owner

        Deprecations.warn("#{owner}::#{name}", owner.instance_variable_get(:@deprecated_constants)[name])
        owner.const_get(name)
      end
    end
  end
end
