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

    # Keeps deprecated constants readable by their old names. Liquid's own code reads private
    # copies, so it warns nothing. A read of an old name, such as `Liquid::QuotedFragment`, finds no
    # constant, so Ruby calls `const_missing`, which warns and returns the copy.
    module Constants
      # `values` maps each old name to the value it keeps.
      def deprecate_constants(values, alternative:)
        @deprecated_constants ||= {}
        values.each { |name, value| @deprecated_constants[name] = [value, alternative] }
      end

      def const_missing(name)
        owner = ancestors.find do |mod|
          mod.instance_variable_defined?(:@deprecated_constants) && mod.instance_variable_get(:@deprecated_constants).key?(name)
        end
        return super unless owner

        value, alternative = owner.instance_variable_get(:@deprecated_constants)[name]
        Deprecations.warn("#{owner}::#{name}", alternative)
        value
      end

      # Code that includes the module reads the old names without a prefix, as before.
      def included(base)
        super
        base.extend(Constants)
      end
    end
  end
end
