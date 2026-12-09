# frozen_string_literal: true

require 'test_helper'

class DeprecationsUnitTest < Minitest::Test
  include Liquid

  def setup
    @warned = Deprecations.warned
    @warn_on_every_call = Deprecations.warn_on_every_call
    Deprecations.warned = Set.new
  end

  def teardown
    Deprecations.warned = @warned
    Deprecations.warn_on_every_call = @warn_on_every_call
  end

  def test_warn_on_every_call_is_off_by_default
    assert_equal(false, Deprecations.warn_on_every_call)
  end

  def test_warns_once_for_each_name_by_default
    lines = deprecation_lines do
      call_deprecated_api('old_api', 'new_api')
      call_deprecated_api('old_api', 'new_api')
      call_deprecated_api('other_api', 'new_api')
    end

    assert_equal(2, lines.size)
    assert_match(/\A\[DEPRECATION\] old_api is deprecated\. Use new_api instead\. Called from #{Regexp.escape(__FILE__)}:\d+/, lines[0])
    assert_match(/\A\[DEPRECATION\] other_api is deprecated\. Use new_api instead\. Called from #{Regexp.escape(__FILE__)}:\d+/, lines[1])
  end

  def test_warns_on_every_call_when_enabled
    Deprecations.warn_on_every_call = true

    first_line = __LINE__ + 2
    lines = deprecation_lines do
      call_deprecated_api('old_api', 'new_api')
      call_deprecated_api('old_api', 'new_api')
    end

    assert_equal(
      [
        "[DEPRECATION] old_api is deprecated. Use new_api instead. Called from #{__FILE__}:#{first_line}",
        "[DEPRECATION] old_api is deprecated. Use new_api instead. Called from #{__FILE__}:#{first_line + 1}",
      ],
      lines.map { |line| line.sub(/:in .*\z/, '') },
    )
  end

  def test_turning_every_call_off_again_warns_once_for_each_name
    Deprecations.warn_on_every_call = true
    deprecation_lines { call_deprecated_api('old_api', 'new_api') }
    Deprecations.warn_on_every_call = false

    lines = deprecation_lines do
      call_deprecated_api('old_api', 'new_api')
      call_deprecated_api('other_api', 'new_api')
      call_deprecated_api('other_api', 'new_api')
    end

    assert_equal(1, lines.size)
    assert_match(/\A\[DEPRECATION\] other_api is deprecated/, lines[0])
  end

  private

  # Stands in for a deprecated Liquid method: Deprecations reports the caller of this method.
  def call_deprecated_api(name, alternative)
    Deprecations.warn(name, alternative)
  end

  def deprecation_lines(&block)
    _out, err = capture_io(&block)
    err.lines.map(&:chomp).select { |line| line.start_with?('[DEPRECATION]') }
  end
end
