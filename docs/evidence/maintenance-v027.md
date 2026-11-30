# MoonFGA v0.2.7 acceptance ledger
Base: public 5f56b52eb566762c93f1c9d3948c780984176820 plus already delivered one-round 55acdb1676b1dd34d32757e73ff6aea2f4b7391a (not counted).
Goal: 15 independently observable safe maintenance outcomes. No private CEL replay, changes to condition evaluation policy, release side effects or contest edits.

| Round | Acceptance |
| --- | --- |
| 01 | Single exact deletion retains order with no intermediate bucket/global array copies. |
| 02 | Userset reads filter the existing bucket without first cloning unrelated tuples. |
| 03 | Unknown CLI flags report usage error rather than producing misleading successful output. |
| 04 | A following long switch is not swallowed as a missing option's value. |
| 05 | Repeated valued options are rejected, rather than silently overriding file/relationship choices. |
| 06 | Accept conventional --option=value, including values beginning with a dash. |
| 07 | Support end-of-options marker and literal flag-looking paths thereafter. |
| 08 | Make -h equivalent to --help even after a command. |
| 09 | Mutually exclusive context sources fail explicitly, and the selected source is named on malformed JSON. |
| 10 | Malformed JSON tuple-array rows report their 1-based index. |
| 11 | JSON and text reject empty condition names consistently. |
| 12 | Text tuple documents report original physical line for an invalid row. |
| 13 | Accept UTF-8 BOM in model/tuple documents before format sniffing, but preserve interior code points. |
| 14 | Tuple-file loader refuses extra YAML documents rather than silently dropping data. |
| 15 | Upstream DSL/JSON fixture runner parses inputs at most once and names the failing input parser. |

## Focused regression evidence

- 01–02: `store/memory_test.mbt` verifies stable ordering, prior snapshots, projections, additional writes and empty buckets; results measured below.
- 03–09, 14: `cmd/main/args_wbtest.mbt` checks each parser and file format contract. `python3 scripts/test-cli.py` additionally exercises the real executable, temporary paths, JSON and exit codes.
- 10–13: `fga/tuple_json_test.mbt` and `model/load_test.mbt` verify index, conditional-name validation, CRLF and comments, BOM and preserved text. The CLI process also covers file imports.
- 15: `language/transform_runner_wbtest.mbt` checks separate parser stages; locally run the pinned official language-transformer harness.

## Bounded Linux Native release measurement

These samples compare only the two new storage operations on the same machine
against the preceding bulk-delete candidate (`55acdb1`). Synthetic 4,096
direct/userset relations for one object, retaining 127 userset edges after a
single deletion. Median of ten measured runs per variant, after two warmups.
Use these numbers for this fixture, not as broad claims about throughput or
speed on other backends.

| Operation | Before | After |
| --- | ---: | ---: |
| One deletion | 0.864 ms | 0.543 ms |
| 100 userset reads | 17.755 ms | 16.364 ms |

The previous bulk-delete change is carried forward, not counted among these 15.
