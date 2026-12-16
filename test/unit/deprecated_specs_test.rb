# frozen_string_literal: true

require 'test_helper'
require 'tmpdir'
require 'fileutils'
require_relative '../../spec/support/deprecated_specs'

class DeprecatedSpecsTest < Minitest::Test
  FakeSpec = Struct.new(:name, :source, :expected, :expected_pattern, :errors, keyword_init: true)
  SOURCE = 'liquid_ruby/bare_bracket_self.yml'
  PARSER_ERRORS = 'parser_errors/assign.yml'

  def test_repository_lists_are_valid
    DeprecatedSpecs.load
  end

  def test_load_reads_entries_with_their_corpus_file
    with_files(SOURCE => "- a\n- b\n") do |dir|
      entries = DeprecatedSpecs.load(deprecated: dir, reworded: nil)

      assert_equal(['a', 'b'], entries.map(&:name))
      assert_equal([SOURCE], entries.map(&:source).uniq)
      assert_equal([:deprecated], entries.map(&:kind).uniq)
    end
  end

  def test_load_reads_both_lists_with_their_kind
    with_files("deprecated/#{SOURCE}" => "- a\n", "reworded/#{PARSER_ERRORS}" => "- b\n") do |dir|
      entries = DeprecatedSpecs.load(deprecated: File.join(dir, 'deprecated'), reworded: File.join(dir, 'reworded'))

      assert_equal([['a', :deprecated], ['b', :reworded]], entries.map { |entry| [entry.name, entry.kind] })
      assert_equal(["spec/deprecated/#{SOURCE}", "spec/reworded/#{PARSER_ERRORS}"], entries.map(&:path))
    end
  end

  def test_known_failure_names_cover_each_parse_mode_run
    entry = DeprecatedSpecs::Entry.new('a', SOURCE, "/x/#{SOURCE}")

    assert_equal(
      ['a', 'a [error_mode=strict2]', 'a [error_mode=strict]', 'a [error_mode=lax]'],
      entry.known_failure_names,
    )
  end

  def test_load_rejects_a_file_that_is_not_a_list_of_names
    with_files('basics/a.yml' => "name: a\n", 'basics/b.yml' => "[]\n", 'basics/c.yml' => "- ''\n") do |dir|
      error = assert_raises(DeprecatedSpecs::Error) { DeprecatedSpecs.load(deprecated: nil, reworded: dir) }

      ['a', 'b', 'c'].each do |file|
        assert_includes(error.message, "spec/reworded/basics/#{file}.yml: expected a non-empty list of spec names")
      end
    end
  end

  def test_load_rejects_a_spec_listed_twice
    with_files(SOURCE => "- a\n", 'basics/other.yml' => "- a\n") do |dir|
      error = assert_raises(DeprecatedSpecs::Error) { DeprecatedSpecs.load(deprecated: dir, reworded: nil) }

      assert_includes(
        error.message,
        'a is listed more than once (spec/deprecated/basics/other.yml, spec/deprecated/liquid_ruby/bare_bracket_self.yml)',
      )
    end
  end

  def test_load_rejects_a_spec_listed_as_deprecated_and_reworded
    with_files("deprecated/#{SOURCE}" => "- a\n", "reworded/#{SOURCE}" => "- a\n") do |dir|
      error = assert_raises(DeprecatedSpecs::Error) do
        DeprecatedSpecs.load(deprecated: File.join(dir, 'deprecated'), reworded: File.join(dir, 'reworded'))
      end

      assert_includes(error.message, "a is listed more than once (spec/deprecated/#{SOURCE}, spec/reworded/#{SOURCE})")
    end
  end

  def test_parse_error_that_now_renders_is_valid
    assert_empty(problems_for(parse_error_spec('a')))
  end

  def test_parse_error_that_still_fails_is_rejected
    problems = problems_for(parse_error_spec('a'), renders: ->(_) { 'Liquid::SyntaxError: nope' })

    assert_includes(problems.first, "a (spec/deprecated/#{SOURCE}): the template still fails (Liquid::SyntaxError: nope)")
  end

  def test_spec_expecting_output_is_rejected
    spec = FakeSpec.new(name: 'a', source: SOURCE, expected: 'x', errors: {})

    assert_match(/does not expect a parse error/, problems_for(spec).first)
  end

  def test_spec_expecting_render_error_is_rejected
    spec = FakeSpec.new(name: 'a', source: SOURCE, errors: { 'render_error' => ['boom'] })

    assert_match(/does not expect a parse error/, problems_for(spec).first)
  end

  def test_unknown_spec_is_rejected
    problems = problems_for(parse_error_spec('a'), corpus: [])

    assert_match(/has no spec with this name. Remove the entry/, problems.first)
  end

  def test_spec_listed_under_another_corpus_file_is_rejected
    problems = problems_for(parse_error_spec('a', source: 'basics/other.yml'))

    assert_includes(problems.first, 'has this spec in basics/other.yml. Move it to spec/deprecated/basics/other.yml.')
  end

  def test_name_shared_with_another_corpus_file_is_rejected
    problems = problems_for(parse_error_spec('a'), corpus: [parse_error_spec('a'), parse_error_spec('a', source: 'x.yml')])

    assert_match(/has 2 specs with this name/, problems.first)
  end

  def test_proposed_spec_is_rejected
    problems = problems_for(parse_error_spec('a'), proposed: [parse_error_spec('a')])

    assert_match(%r{a spec in spec/proposed/ has this name}, problems.first)
  end

  def test_skipped_spec_is_rejected
    problems = problems_for(parse_error_spec('a'), skipped: ->(_) { true })

    assert_match(/the adapter skips this spec/, problems.first)
  end

  def test_reworded_parse_error_that_still_fails_to_parse_is_valid
    problems = problems_for(parse_error_spec('a'), kind: :reworded, compiles: ->(_) { Liquid::SyntaxError.new('new words') })

    assert_empty(problems)
  end

  def test_reworded_spec_whose_template_now_parses_is_rejected
    problems = problems_for(parse_error_spec('a'), kind: :reworded, compiles: ->(_) {})

    assert_includes(problems.first, "a (spec/reworded/#{SOURCE}): the template now parses.")
    assert_includes(problems.first, 'belongs in spec/deprecated/')
  end

  def test_reworded_spec_that_fails_with_another_kind_of_error_is_rejected
    problems = problems_for(parse_error_spec('a'), kind: :reworded, compiles: ->(_) { ::ArgumentError.new("boom") })

    assert_match(/now fails with ArgumentError, which is not a parse error/, problems.first)
  end

  def test_reworded_spec_expecting_output_or_render_error_is_rejected
    compiles = ->(_) { Liquid::SyntaxError.new('x') }
    output = FakeSpec.new(name: 'a', source: SOURCE, expected: 'x', errors: {})
    render = FakeSpec.new(name: 'a', source: SOURCE, errors: { 'render_error' => ['boom'] })

    [output, render].each do |spec|
      assert_match(/Only a parse error may change its message/, problems_for(spec, kind: :reworded, compiles: compiles).first)
    end
  end

  # A spec that declares strict and lax runs twice. When strict parses the
  # template and lax still raises a parse error, the template now parses.
  def test_compile_result_reports_a_run_that_parses_before_a_later_parse_error
    assert_nil(DeprecatedSpecs.compile_result([nil, Liquid::SyntaxError.new('lax')]))
  end

  def test_compile_result_reports_a_run_that_raises_another_error
    error = ::ArgumentError.new('boom')

    assert_same(error, DeprecatedSpecs.compile_result([Liquid::SyntaxError.new('strict'), error]))
  end

  def test_compile_result_keeps_a_parse_error_when_every_run_raises_one
    last = Liquid::SyntaxError.new('lax')

    assert_same(last, DeprecatedSpecs.compile_result([Liquid::SyntaxError.new('strict'), last]))
  end

  def test_reworded_spec_that_parses_in_one_of_two_runs_is_rejected
    compiles = ->(_) { DeprecatedSpecs.compile_result([nil, Liquid::SyntaxError.new('lax')]) }
    problems = problems_for(parse_error_spec('a'), kind: :reworded, compiles: compiles)

    assert_includes(problems.first, "a (spec/reworded/#{SOURCE}): the template now parses.")
  end

  def test_reworded_skipped_spec_is_rejected
    problems = problems_for(parse_error_spec('a'), kind: :reworded, skipped: ->(_) { true })

    assert_match(/the adapter skips this spec/, problems.first)
  end

  def test_reworded_spec_listed_under_another_corpus_file_names_the_reworded_path
    problems = problems_for(parse_error_spec('a', source: 'basics/other.yml'), kind: :reworded)

    assert_includes(problems.first, 'Move it to spec/reworded/basics/other.yml.')
  end

  private

  def parse_error_spec(name, source: SOURCE)
    FakeSpec.new(name: name, source: source, errors: { 'parse_error' => ['bad'] })
  end

  def problems_for(spec, corpus: [spec], proposed: [], skipped: ->(_) { false }, renders: ->(_) {}, compiles: ->(_) {}, kind: :deprecated)
    entries = [DeprecatedSpecs::Entry.new('a', SOURCE, "/x/#{SOURCE}", kind)]
    DeprecatedSpecs.problems(
      entries,
      corpus: corpus,
      source: :source.to_proc,
      proposed: proposed,
      skipped: skipped,
      renders: renders,
      compiles: compiles,
    )
  end

  def with_files(files)
    Dir.mktmpdir do |dir|
      files.each do |name, content|
        path = File.join(dir, name)
        FileUtils.mkdir_p(File.dirname(path))
        File.write(path, content)
      end
      yield dir
    end
  end
end
