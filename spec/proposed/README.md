# Proposed specs

Spec files for liquid-spec that this repository already implements, before
the pinned liquid-spec has them. CI runs them with `--add-specs` next to the
pinned liquid-spec, so a Liquid change and its specs can be reviewed as a
pair before liquid-spec takes the specs.

Each file is a byte-for-byte copy of the file that the change's liquid-spec
pull request adds. List each file below with that pull request.

| File | liquid-spec pull request |
| --- | --- |

## Lifecycle

- The Liquid pull request of a change adds its spec file here.
- A liquid-spec pull request adds the same file to the suite.
- The release pull request that moves the liquid-spec pin removes each file,
  with its row, once the new pin has the file byte for byte.

Pinned specs whose result a change alters are listed in `spec/deprecated/`
(a parse error that now renders) or `spec/reworded/` (a parse error with
another message).
