# Agent guide for Liquid

This file tells coding agents how to work in this repository. `CONTRIBUTING.md` says what the
project merges. Follow both.

## Setup and checks

- Use the Ruby in `.ruby-version`, then run `bundle install`.
- `bundle exec rake` runs the tests under the `lax`, `strict` and `strict2` parsers, then
  RuboCop. Run it before every commit. CI runs it on every supported Ruby.
- Run one test file with `bundle exec ruby -Ilib -Itest test/<path>_test.rb`. Set
  `LIQUID_PARSER_MODE` to `lax`, `strict` or `strict2` to pick the parser.
- `bundle exec rake spec` runs [liquid-spec](https://github.com/Shopify/liquid-spec) against each
  adapter in `spec/`. The Gemfile pins the liquid-spec revision. CI runs this too.
- Every change has tests.
- A change that users notice adds a line under `## Unreleased` at the top of `History.md`.
  Only a release pull request changes `lib/liquid/version.rb`.

## No regex for parsing

A tag never parses its markup with a regex. The lexer turns markup into tokens, and `Parser`
reads them. Regex parsing accepts input it should reject and breaks on input it should accept.

- New parsing code goes in a tag's `strict2_parse`. It reads the markup with
  `@parse_context.new_parser(markup)` and the `Parser` calls (`consume`, `consume?`, `id?`,
  `look`, `expression`), and turns expressions into objects with `safe_parse_expression`, as
  `cycle` does. Do not split, scan or match the markup with a regex or with string methods.
- When the grammar needs a symbol that `Lexer` does not produce, add a token to `Lexer` and read
  it in `Parser`. Do not cut the markup apart around the symbol by hand.
- The `lax` and `strict` parsers, `Assign::Syntax`, the regexes in `Variable` (such as
  `FilterMarkupRegex`) and the regex constants in `lib/liquid.rb` predate this rule. Do not copy
  them, do not add more, and do not use them in new code.

## Benchmarks

A pull request that changes the lexer, the tokenizer, the parser, `Context`, or code that runs
while a template renders shows benchmarks of `main` against the branch in its description:

- `bundle exec rake benchmark:strict2`, which runs `performance/benchmark.rb`.
- A benchmark in `performance/unit/` for the code the change adds or rewrites. Add one when none
  covers it.

Run `main` from its own checkout with its own `bundle install`, not from the branch's bundle.
Give the Ruby version, and explain a slowdown.
