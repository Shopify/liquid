# frozen_string_literal: true

module Liquid
  module ParserSwitching
    @strict2_parse_overrides = {}

    class << self
      # True when the class defines strict2_parse below its parse_markup, or defines no
      # parse_markup at all. Such a class still parses with its strict2_parse.
      def strict2_parse_overrides_parse_markup?(klass)
        override = @strict2_parse_overrides[klass]
        return override unless override.nil?

        @strict2_parse_overrides[klass] = compute_strict2_parse_override(klass)
      end

      private

      def compute_strict2_parse_override(klass)
        strict2_parse_owner = klass.instance_method(:strict2_parse).owner
        return false if strict2_parse_owner == ParserSwitching
        return true unless klass.method_defined?(:parse_markup) || klass.private_method_defined?(:parse_markup)

        ancestors = klass.ancestors
        ancestors.index(strict2_parse_owner) < ancestors.index(klass.instance_method(:parse_markup).owner)
      end
    end

    # Do not use this.
    #
    # It's basically doing the same thing the {#parse_with_selected_parser},
    # except this will try the strict parser regardless of the error mode,
    # and fall back to the lax parser if the error mode is lax or warn,
    # except when in strict2 mode where it uses the strict2 parser.
    #
    # @deprecated Use {#parse_with_selected_parser} instead.
    def strict_parse_with_error_mode_fallback(markup)
      return strict2_parse_with_error_context(markup) if strict2_mode?

      strict_parse_with_error_context(markup)
    rescue SyntaxError => e
      case parse_context.error_mode
      when :rigid
        rigid_warn
        raise
      when :strict2
        raise
      when :strict
        raise
      when :warn
        parse_context.syntax_warnings << e
      end
      lax_parse(markup)
    end

    def parse_with_selected_parser(markup)
      case parse_context.error_mode
      when :rigid   then rigid_warn && strict2_parse_with_error_context(markup)
      when :strict2 then strict2_parse_with_error_context(markup)
      when :strict  then strict_parse_with_error_context(markup)
      when :lax     then lax_parse(markup)
      when :warn
        begin
          strict2_parse_with_error_context(markup)
        rescue SyntaxError => e
          parse_context.syntax_warnings << e
          lax_parse(markup)
        end
      end
    end

    def strict2_mode?
      parse_context.error_mode == :strict2 || parse_context.error_mode == :rigid
    end

    private

    def rigid_warn
      Deprecations.warn(':rigid', ':strict2')
    end

    # Deprecated: define parse_markup instead. A tag that overrides this method and calls super
    # still reaches its parent's parse_markup.
    def strict2_parse(markup)
      parse_markup(markup)
    end

    def strict2_parse_with_error_context(markup)
      if ParserSwitching.strict2_parse_overrides_parse_markup?(self.class)
        Deprecations.warn("#{self.class}#strict2_parse", "#{self.class}#parse_markup")
        strict2_parse(markup)
      else
        parse_markup(markup)
      end
    rescue SyntaxError => e
      e.line_number    = line_number
      e.markup_context = markup_context(markup)
      raise e
    end

    def strict_parse_with_error_context(markup)
      strict_parse(markup)
    rescue SyntaxError => e
      e.line_number    = line_number
      e.markup_context = markup_context(markup)
      raise e
    end

    def markup_context(markup)
      "in \"#{markup.strip}\""
    end
  end
end
