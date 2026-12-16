# frozen_string_literal: true

module Liquid
  class ParseContext
    # A future major version parses only in strict2, so a parse in another mode, the :lax default
    # included, reports a deprecation. :rigid reports its own when a tag parses.
    DEPRECATED_ERROR_MODES = {
      lax: "error_mode: :lax",
      strict: "error_mode: :strict",
      warn: "error_mode: :warn",
    }.freeze
    private_constant :DEPRECATED_ERROR_MODES

    # strict2 rejects bare brackets. This parser does so without the public reject_bare_brackets:
    # option, which is deprecated.
    class BareBracketRejectingParser < Parser
      def initialize(input)
        super
        @reject_bare_brackets = true
      end
    end
    private_constant :BareBracketRejectingParser

    attr_accessor :locale, :line_number, :trim_whitespace, :depth
    attr_reader :partial, :error_mode, :environment

    # The syntax errors that the :warn error mode recovered from. Liquid's own code reads them
    # here, so it reports no deprecation.
    # @api private
    attr_reader :syntax_warnings

    def initialize(options = Const::EMPTY_HASH)
      @environment = options.fetch(:environment, Environment.default)
      @template_options = options ? options.dup : {}

      @locale          = @template_options[:locale] ||= I18n.new
      @syntax_warnings = []

      # constructing new StringScanner in Lexer, Tokenizer, etc is expensive
      # This StringScanner will be shared by all of them
      @string_scanner = StringScanner.new("")

      @expression_cache = if options[:expression_cache].nil?
        {}
      elsif options[:expression_cache].respond_to?(:[]) && options[:expression_cache].respond_to?(:[]=)
        options[:expression_cache]
      elsif options[:expression_cache]
        {}
      end

      self.depth   = 0
      self.partial = false

      # Called here, not in a helper, so the warning names the code that builds the ParseContext.
      if (deprecated_mode = DEPRECATED_ERROR_MODES[@error_mode])
        Deprecations.warn(deprecated_mode, "error_mode: :strict2")
      end
    end

    # A future major version has only the strict2 parser, which raises each syntax error.
    def warnings
      Deprecations.warn("ParseContext#warnings", "error_mode: :strict2")
      @syntax_warnings
    end

    def [](option_key)
      @options[option_key]
    end

    def new_block_body
      Liquid::BlockBody.new
    end

    def new_parser(input)
      @string_scanner.string = input
      if @error_mode == :strict2 || @error_mode == :rigid
        BareBracketRejectingParser.new(@string_scanner)
      else
        Parser.new(@string_scanner)
      end
    end

    def new_tokenizer(source, start_line_number: nil, for_liquid_tag: false)
      Tokenizer.new(
        source: source,
        string_scanner: @string_scanner,
        line_number: start_line_number,
        for_liquid_tag: for_liquid_tag,
      )
    end

    def safe_parse_expression(parser)
      Expression.safe_parse(parser, nil, @expression_cache)
    end

    def parse_expression(markup, safe: false)
      if !safe && @error_mode == :strict2
        # parse_expression is a widely used API. To maintain backward
        # compatibility while raising awareness about strict2 parser standards,
        # the safe flag supports API users make a deliberate decision.
        #
        # In strict2 mode, markup MUST come from a string returned by the parser
        # (e.g., parser.expression). We're not calling the parser here to
        # prevent redundant parser overhead.
        raise Liquid::InternalError, "unsafe parse_expression cannot be used in strict2 mode"
      end

      Expression.parse(markup, nil, @expression_cache)
    end

    def partial=(value)
      @partial = value
      @options = value ? partial_options : @template_options

      @error_mode = @options[:error_mode] || @environment.error_mode
      if value && (deprecated_mode = DEPRECATED_ERROR_MODES[@error_mode])
        Deprecations.warn(deprecated_mode, "error_mode: :strict2")
      end
    end

    def partial_options
      @partial_options ||= begin
        dont_pass = @template_options[:include_options_blacklist]
        if dont_pass == true
          { locale: locale }
        elsif dont_pass.is_a?(Array)
          @template_options.reject { |k, _v| dont_pass.include?(k) }
        else
          @template_options
        end
      end
    end
  end
end
