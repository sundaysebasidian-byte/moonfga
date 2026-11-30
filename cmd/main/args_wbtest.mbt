///|
fn args_error(args : Array[String]) -> String {
  try {
    ignore(parse_cli_args(args))
    ""
  } catch {
    @fga.FgaError(..) as err => @fga.error_message(err)
  }
}

///|
test "unrecognized long switch is a usage error" {
  assert_eq(
    args_error(["moonfga", "validate", "--jsno"]),
    "usage: unknown option --jsno",
  )
  assert_eq(
    args_error(["moonfga", "validate", "--json=false"]),
    "usage: --json does not take a value",
  )
}

///|
test "missing value does not consume a second switch" {
  assert_eq(
    args_error(["moonfga", "check", "--model", "--json"]),
    "usage: --model requires a value",
  )
  assert_eq(
    args_error(["moonfga", "check", "--store", "--"]),
    "usage: --store requires a value",
  )
}

///|
test "valued flags cannot silently override each other" {
  assert_eq(
    args_error(["moonfga", "check", "--model=a", "--model", "b"]),
    "usage: --model cannot be repeated",
  )
}

///|
test "inline values preserve dash prefixes equals and emptiness" {
  let args = parse_cli_args([
    "moonfga", "check", "--model=--policy", "--context={\"x\":\"a=b\"}", "--filters=",
  ])
  assert_eq(flag_value(args, "--model"), Some("--policy"))
  assert_eq(flag_value(args, "--context"), Some("{\"x\":\"a=b\"}"))
  assert_eq(flag_value(args, "--filters"), Some(""))
}

///|
test "end-of-options makes every later argument literal" {
  let args = parse_cli_args([
    "moonfga", "validate", "--json", "--", "--policy", "-h",
  ])
  assert_eq(args.positionals, ["validate", "--policy", "-h"])
  assert_true(has_flag(args, "--json"))
  assert_false(has_flag(args, "--help"))
}

///|
test "short help after the command is not a positional" {
  let args = parse_cli_args(["moonfga", "validate", "-h"])
  assert_true(has_flag(args, "--help"))
  assert_eq(args.positionals, ["validate"])
}

///|
test "context flags are exclusive and names describe bad values" {
  let args = parse_cli_args([
    "moonfga", "check", "--context=[]", "--context-file=unread",
  ])
  let message = try {
    ignore(load_context(args))
    ""
  } catch {
    @fga.FgaError(..) as err => @fga.error_message(err)
  }
  assert_eq(message, "usage: use only one of --context and --context-file")
  let message = try {
    ignore(parse_context_text("[]", "--context-file xyz"))
    ""
  } catch {
    @fga.FgaError(..) as err => @fga.error_message(err)
  }
  assert_eq(message, "usage: --context-file xyz must contain a JSON object")
}

///|
test "tuple YAML cannot silently ignore a second document" {
  let message = try {
    ignore(
      parse_tuples_document("tuples: []\n---\ntuples: []\n", "relations.yaml"),
    )
    ""
  } catch {
    @fga.FgaError(..) as err => @fga.error_message(err)
  }
  assert_eq(
    message, "usage: expected one YAML tuple document in relations.yaml",
  )
  assert_true(
    parse_tuples_document("tuples: []\n", "relations.yaml").is_empty(),
  )
}
