# Reworded specs

Specs of the pinned liquid-spec that expect a parse error, whose template
still fails to parse with a change, but with another message. liquid-spec
matches the message text, so until the pin moves to a liquid-spec that
expects the new message, the spec is listed here and CI treats it as a known
failure.

The directory works like `spec/deprecated/`: it mirrors liquid-spec's
`specs/` tree, and each file lists, by name, the specs of the corpus file at
the same path, in any suite CI runs (`bin/deprecated-specs suites`). A spec
is listed in one of the two directories, never both.

```yaml
# spec/reworded/parser_errors/assign.yml
# lists specs of specs/parser_errors/assign.yml
- assign-mut-pregate-001-2
- assign-mut-lhs_eos-trail-comparison
```

## The rule: a parse error stays a parse error

`bin/deprecated-specs check` runs before liquid-spec in CI
(`bin/liquid-spec-all-adapters`), once for each adapter, and fails when a
listed spec:

- is not in the corpus file its path names, or its name matches several
  specs of the pinned liquid-spec;
- has the name of a spec in `spec/proposed/`;
- expects anything other than a parse error: an output, a pattern, or a
  render error;
- is skipped by the adapter;
- now parses, or fails to compile with an error that is not a parse error.
  A template that now renders belongs in `spec/deprecated/`.

liquid-spec then runs each suite with the list as `--known-failures`, so it
also fails when a listed spec passes, that is, when its message did not
change.

## Lifecycle

- The Liquid pull request that changes the message lists the spec here.
- A liquid-spec pull request updates the spec's expected message.
- The release pull request that moves the liquid-spec pin removes each entry
  whose expected parse error the new pin changed or dropped, and each file
  once it is empty.
