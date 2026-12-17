# frozen_string_literal: true

require 'yaml'

# Reads the two lists of pinned liquid-spec specs that a change alters, and
# that CI therefore runs as known failures:
#
# - spec/deprecated/: specs that expect a parse error, whose template the
#   change makes compile and render. See spec/deprecated/README.md.
# - spec/reworded/: specs that expect a parse error, whose template still
#   fails to parse with the change, with another message. See
#   spec/reworded/README.md.
#
# Each directory mirrors liquid-spec's specs/ tree: spec/<kind>/<suite>/<file>.yml
# lists names of specs in specs/<suite>/<file>.yml.
module DeprecatedSpecs
  # LIQUID_DEPRECATED_SPECS_DIR and LIQUID_REWORDED_SPECS_DIR point the check
  # at other lists, for tests.
  DIR = ENV.fetch('LIQUID_DEPRECATED_SPECS_DIR') { File.expand_path('../deprecated', __dir__) }
  REWORDED_DIR = ENV.fetch('LIQUID_REWORDED_SPECS_DIR') { File.expand_path('../reworded', __dir__) }

  # The liquid-spec suites CI runs, as `liquid-spec run -s` names them: `all`
  # is every suite with `default: true`, and parser_errors is opt-in. An entry
  # may list a spec of any of them. bin/liquid-spec-all-adapters runs each.
  SUITES = ['all', 'parser_errors'].freeze

  # The parse modes a liquid-spec spec can declare with error_mode.
  PARSE_MODES = ['strict2', 'strict', 'lax'].freeze

  # name:   the spec's name
  # source: the corpus file it comes from, relative to liquid-spec's specs/
  # file:   the file that lists it
  # kind:   :deprecated (spec/deprecated/) or :reworded (spec/reworded/)
  Entry = Struct.new(:name, :source, :file, :kind) do
    def initialize(name, source, file, kind = :deprecated)
      super
    end

    # The list file's path in this repository, such as spec/reworded/parser_errors/if.yml.
    def path
      "spec/#{kind}/#{source}"
    end

    # The names liquid-spec can report for the spec: its own name, and, for a
    # spec that declares several parse modes, the name of each mode's run,
    # such as "unknown_tag_strict2_parse_error [error_mode=strict2]".
    def known_failure_names
      [name] + PARSE_MODES.map { |mode| "#{name} [error_mode=#{mode}]" }
    end
  end

  class Error < StandardError; end

  extend self

  # Every listed spec of both lists, spec/deprecated/ first, each in file
  # order. A nil directory lists nothing. Raises Error naming each problem
  # found.
  def load(deprecated: DIR, reworded: REWORDED_DIR)
    problems = []
    entries = []

    { deprecated: deprecated, reworded: reworded }.each do |kind, dir|
      next if dir.nil?

      Dir[File.join(dir, '**', '*.yml')].sort.each do |path|
        entries.concat(load_file(path, path.delete_prefix("#{dir}/"), kind, problems))
      end
    end

    entries.group_by(&:name).each do |name, same|
      next if same.size == 1

      problems << "#{name} is listed more than once (#{same.map(&:path).uniq.join(", ")})"
    end

    raise Error, problems.join("\n") unless problems.empty?

    entries
  end

  # One result for a spec that liquid-spec compiles once in each of several
  # parse modes. Each result is nil when that run compiled the template, or the
  # exception it raised. The first run that compiled or raised another error
  # than a parse error decides; otherwise every run raised a parse error, and
  # the last one stands for them.
  def compile_result(results)
    deciding = results.index { |result| !parse_error?(result) }
    deciding ? results[deciding] : results.last
  end

  # Checks each entry against the pinned corpus and the adapter.
  #
  # corpus:   every spec of the pinned liquid-spec's SUITES
  # source:   ->(spec) { its file relative to liquid-spec's specs/ }
  # proposed: the specs of spec/proposed/
  # skipped:  ->(spec) { true when the adapter does not run it }
  # renders:  ->(spec) { nil when the template compiles and renders, else the error }
  # compiles: ->(spec) { nil when the template compiles, else the exception it raised }
  #
  # Returns a list of problems, empty when every entry is valid.
  def problems(entries, corpus:, source:, proposed:, skipped:, renders:, compiles: ->(_spec) {})
    by_name = corpus.group_by { |spec| spec.name.to_s }
    proposed_names = proposed.map { |spec| spec.name.to_s }

    entries.filter_map do |entry|
      where = "#{entry.name} (#{entry.path})"
      named = by_name.fetch(entry.name, [])
      matches = named.select { |spec| source.call(spec) == entry.source }

      if proposed_names.include?(entry.name)
        "#{where}: a spec in spec/proposed/ has this name. Only specs of the pinned liquid-spec can be listed."
      elsif matches.empty? && named.empty?
        "#{where}: the pinned liquid-spec has no spec with this name. Remove the entry."
      elsif matches.empty?
        sources = named.map { |spec| source.call(spec) }.uniq
        "#{where}: the pinned liquid-spec has this spec in #{sources.join(", ")}. " \
          "Move it to spec/#{entry.kind}/#{sources.first}."
      elsif named.size > 1
        "#{where}: the pinned liquid-spec has #{named.size} specs with this name, and listing it would hide all of them."
      elsif entry.kind == :reworded
        reworded_problem(where, matches.first, skipped, compiles)
      else
        spec_problem(where, matches.first, skipped, renders)
      end
    end
  end

  private

  def load_file(path, source, kind, problems)
    names = YAML.safe_load_file(path)

    unless names.is_a?(Array) && !names.empty? && names.all? { |n| n.is_a?(String) && !n.strip.empty? }
      problems << "spec/#{kind}/#{source}: expected a non-empty list of spec names"
      return []
    end

    names.map { |name| Entry.new(name.strip, source, path, kind) }
  rescue Psych::Exception => e
    problems << "spec/#{kind}/#{source}: #{e.message}"
    []
  end

  # liquid-spec counts an error as a parse error when its class name contains
  # SyntaxError.
  def parse_error?(error)
    !error.nil? && error.class.name.to_s.include?('SyntaxError')
  end

  def expects_only_a_parse_error?(spec)
    spec.expected.nil? && spec.expected_pattern.nil? && spec.errors.transform_keys(&:to_s).keys == ['parse_error']
  end

  def spec_problem(where, spec, skipped, renders)
    unless expects_only_a_parse_error?(spec)
      return "#{where}: the spec does not expect a parse error. Only a parse error may become a successful render."
    end

    return "#{where}: the adapter skips this spec, so the change cannot be checked." if skipped.call(spec)

    error = renders.call(spec)
    return if error.nil?

    "#{where}: the template still fails (#{error}). List a spec only when the change makes it compile and render."
  end

  # A reworded spec must still fail to parse, as liquid-spec judges it: its
  # compile raises an error whose class name contains SyntaxError. Whether the
  # message changed is liquid-spec's to judge: it fails a known failure that
  # passes.
  def reworded_problem(where, spec, skipped, compiles)
    unless expects_only_a_parse_error?(spec)
      return "#{where}: the spec does not expect a parse error. Only a parse error may change its message."
    end

    return "#{where}: the adapter skips this spec, so the change cannot be checked." if skipped.call(spec)

    error = compiles.call(spec)
    if error.nil?
      "#{where}: the template now parses. A spec whose template now renders belongs in spec/deprecated/."
    elsif !parse_error?(error)
      "#{where}: the template now fails with #{error.class}, which is not a parse error. " \
        'Only a parse error may change its message.'
    end
  end
end
