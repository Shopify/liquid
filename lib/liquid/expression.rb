# frozen_string_literal: true

module Liquid
  class Expression
    SELF = 'self'

    LITERALS = {
      nil => nil,
      'nil' => nil,
      'null' => nil,
      '' => nil,
      'true' => true,
      'false' => false,
      'blank' => '',
      'empty' => '',
      # in lax mode, minus sign can be a VariableLookup
      # For simplicity and performace, we treat it like a literal
      '-' => VariableLookup.parse("-").freeze,
    }.freeze

    DOT_BYTE = ".".ord
    ZERO_BYTE = "0".ord
    NINE_BYTE = "9".ord
    DASH_BYTE = "-".ord

    # Use an atomic group (?>...) to avoid pathological backtracing from
    # malicious input as described in https://github.com/Shopify/liquid/issues/1357
    RANGES_SYNTAX = /\A\(\s*(?>(\S+)\s*\.\.)\s*(\S+)\s*\)\z/
    INTEGER_REGEX = /\A(-?\d+)\z/
    FLOAT_REGEX = /\A(-?\d+)\.\d+\z/

    extend Deprecations::Constants
    private_constant :DOT_BYTE, :ZERO_BYTE, :NINE_BYTE, :DASH_BYTE, :RANGES_SYNTAX
    deprecate_constants({ RANGES_REGEX: RANGES_SYNTAX }, alternative: REGEX_CONSTANT_ALTERNATIVE)
    deprecate_constants(
      { DOT: DOT_BYTE, ZERO: ZERO_BYTE, NINE: NINE_BYTE, DASH: DASH_BYTE },
      alternative: "Liquid::Parser or a constant of your own",
    )

    class << self
      def safe_parse(parser, _ss = nil, cache = nil)
        parse(parser.expression, nil, cache)
      end

      def parse(markup, _ss = nil, cache = nil)
        return unless markup

        markup = markup.strip # markup can be a frozen string

        if (markup.start_with?('"') && markup.end_with?('"')) ||
          (markup.start_with?("'") && markup.end_with?("'"))
          return markup[1..-2]
        elsif LITERALS.key?(markup)
          return LITERALS[markup]
        end

        # Cache only exists during parsing
        if cache
          return cache[markup] if cache.key?(markup)

          cache[markup] = inner_parse(markup, cache).freeze
        else
          inner_parse(markup, nil).freeze
        end
      end

      def inner_parse(markup, cache)
        if markup.start_with?("(") && markup.end_with?(")") && markup =~ RANGES_SYNTAX
          return RangeLookup.parse(
            Regexp.last_match(1),
            Regexp.last_match(2),
            nil,
            cache,
          )
        end

        if (num = parse_number(markup))
          num
        else
          VariableLookup.parse(markup, nil, cache)
        end
      end

      def parse_number(markup)
        # check if the markup is simple integer or float
        case markup
        when INTEGER_REGEX
          return Integer(markup, 10)
        when FLOAT_REGEX
          return markup.to_f
        end

        # the first byte must be a digit or  a dash
        byte = markup.getbyte(0)

        return false if byte != DASH_BYTE && (byte < ZERO_BYTE || byte > NINE_BYTE)

        if byte == DASH_BYTE
          peek_byte = markup.getbyte(1)

          # if it starts with a dash, the next byte must be a digit
          return false if peek_byte.nil? || !(peek_byte >= ZERO_BYTE && peek_byte <= NINE_BYTE)
        end

        # The markup could be a float with multiple dots
        first_dot_pos = nil
        num_end_pos = nil
        pos = 1

        while (byte = markup.getbyte(pos))
          pos += 1
          return false if byte != DOT_BYTE && (byte < ZERO_BYTE || byte > NINE_BYTE)

          # we found our number and now we are just scanning the rest of the string
          next if num_end_pos

          if byte == DOT_BYTE
            if first_dot_pos.nil?
              first_dot_pos = pos
            else
              # we found another dot, so we know that the number ends here
              num_end_pos = pos - 1
            end
          end
        end

        num_end_pos = markup.length

        if num_end_pos
          # number ends with a number "123.123"
          markup.byteslice(0, num_end_pos).to_f
        else
          # number ends with a dot "123."
          markup.byteslice(0, first_dot_pos).to_f
        end
      end
    end
  end
end
