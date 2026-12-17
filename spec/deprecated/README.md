# Deprecated specs

Specs of the pinned liquid-spec that a change makes obsolete: each one
expects a parse error, and the change gives its template a meaning, so it now
renders. Until the pin moves to a liquid-spec without that spec, it is listed
here and CI treats it as superseded instead of failed.

The directory mirrors liquid-spec's `specs/` tree. Each file lists, by name,
the specs of the corpus file at the same path. A file may list specs of any
suite CI runs: the default suites and the opt-in `parser_errors`
(`bin/deprecated-specs suites`).

```yaml
# spec/deprecated/liquid_ruby/bare_bracket_self.yml
# lists specs of specs/liquid_ruby/bare_bracket_self.yml
- strict2_rejects_bare_bracket_string_variable
- strict2_rejects_bare_bracket_in_assign
```

## The rule: an error may become a success, never the reverse

`bin/deprecated-specs check` runs before liquid-spec in CI
(`bin/liquid-spec-all-adapters`), once for each adapter, and fails when a
listed spec:

- is not in the corpus file its path names, or its name matches several
  specs of the pinned liquid-spec;
- has the name of a spec in `spec/proposed/`;
- expects anything other than a parse error: an output, a pattern, or a
  render error;
- is skipped by the adapter;
- still fails to compile or render with this change.

liquid-spec then runs each suite with the list as `--known-failures`, so it
also fails when a listed spec passes, that is, when the change did not alter
it.

A spec that expects an output can never be listed: a change that alters an
output, or turns a success into an error, fails CI.

A spec whose template still fails to parse, with another message, goes in
`spec/reworded/` instead. See `spec/reworded/README.md`.

## Lifecycle

- The Liquid pull request of a change lists the specs it makes obsolete.
- A liquid-spec pull request deletes those specs.
- The release pull request that moves the liquid-spec pin removes each entry
  the new pin no longer has, and each file once it is empty. The check fails
  on an entry the pinned liquid-spec does not have.
