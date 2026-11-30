// Minimal `--flag value` parser for the CLI.

///|
struct CliArgs {
  positionals : Array[String]
  values : Map[String, String]
  flags : Map[String, Bool]
}

///|
fn flag_takes_value(name : String) -> Bool {
  match name {
    "--to"
    | "--model"
    | "--store"
    | "--object"
    | "--relation"
    | "--user"
    | "--type"
    | "--context"
    | "--context-file"
    | "--contextual"
    | "--filters"
    | "--out" => true
    _ => false
  }
}

///|
fn usage_error(message : String) -> @fga.FgaError {
  @fga.fail(@fga.ERR_VALIDATION, "usage: " + message)
}

///|
fn parse_cli_args(args : Array[String]) -> CliArgs raise @fga.FgaError {
  let positionals : Array[String] = []
  let values : Map[String, String] = Map([])
  let flags : Map[String, Bool] = Map([])
  let mut literal = false
  let mut i = 1
  while i < args.length() {
    let arg = args[i]
    i += 1
    if literal {
      positionals.push(arg)
    } else if arg == "--" {
      literal = true
    } else if arg == "-h" {
      flags["--help"] = true
    } else if arg.has_prefix("--") {
      let (name, inline) = match arg.find("=") {
        Some(eq) => (arg[:eq].to_owned(), Some(arg[eq + 1:].to_owned()))
        None => (arg, None)
      }
      if flag_takes_value(name) {
        if values.contains(name) {
          raise usage_error(name + " cannot be repeated")
        }
        match inline {
          Some(value) => values[name] = value
          None => {
            if i >= args.length() || args[i].has_prefix("--") || args[i] == "-h" {
              raise usage_error(name + " requires a value")
            }
            values[name] = args[i]
            i += 1
          }
        }
      } else if name == "--help" || name == "--json" || name == "--explain" {
        if inline is Some(_) {
          raise usage_error(name + " does not take a value")
        }
        flags[name] = true
      } else {
        raise usage_error("unknown option " + name)
      }
    } else {
      positionals.push(arg)
    }
  }
  CliArgs::{ positionals, values, flags, }
}

///|
fn has_flag(args : CliArgs, name : String) -> Bool {
  match args.flags.get(name) {
    Some(_) => true
    None => false
  }
}

///|
fn flag_value(args : CliArgs, name : String) -> String? {
  args.values.get(name)
}

///|
fn require_value(args : CliArgs, name : String) -> String raise @fga.FgaError {
  match args.values.get(name) {
    Some(value) => value
    None => raise @fga.fail(@fga.ERR_VALIDATION, "usage: missing " + name)
  }
}
