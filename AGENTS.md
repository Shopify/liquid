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
- Every change has tests. Do not change `History.md` or `lib/liquid/version.rb` outside a release
  pull request.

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

A pull request that changes a hot path shows benchmarks of `main` against the branch in its
description. Reviewers ask for them otherwise, and wasted allocations show up late.

- **When.** The change touches the lexer, the tokenizer, the parser, `Context`, or code that runs
  while a template renders: a tag's or a node's `render`, variable lookup, filters. A change to
  docs, tests or tooling only needs none.
- **Which.**
  - `performance/benchmark.rb`, each phase it reports: `tokenize`, `parse`, `render` and
    `parse & render`. Run it with `bundle exec rake benchmark:strict2`, or the parser your change
    touches. `PHASE=parse` runs one phase.
  - A benchmark in `performance/unit/` for the code the change adds or rewrites
    (`bundle exec rake benchmark:unit:all`). Add one when none covers it. Give it a case that
    does not use the new code, so the report shows that existing templates did not get slower.
- **Run `main` from its own copy**, with its own Gemfile:

  ```sh
  dir=$(mktemp -d)
  git archive origin/main | tar -x -C "$dir"
  (cd "$dir" && bundle install && bundle exec ruby performance/benchmark.rb strict2)
  ```

  Do not run `main`'s code with `-I` from the branch's bundle: the gemspec path can load the
  branch's `lib` instead. When unsure, check that `$LOADED_FEATURES.grep(%r{liquid/lexer})` names
  the copy you meant. A benchmark file that the branch adds does not exist on `main`: copy it into
  `main`'s copy, and guard the cases that need the new code.
- **Report.** Run `main` and the branch one after the other, at least twice each, on the same
  machine, with YJIT on as the benchmarks turn it on. The description's `Benchmark` section gives
  the Ruby version and a table of iterations per second, `main` against the branch, for each
  report. Explain a slowdown, and a gap between two things that should cost the same, such as a
  new tag and the tag it mirrors.
