///|
#cfg(target="js")
extern "js" fn cli_exit_failure(code : Int32) -> Unit =
  #| function(code) { process.exitCode = code; }

///|
#cfg(target="js")
fn cli_args() -> Array[String] {
  // Node argv includes its runtime before the script. Retain the script as
  // argv[0], matching native and WebAssembly, without guessing from content.
  let args = @env.args()
  if args.length() < 2 {
    []
  } else {
    args[1:].to_owned()
  }
}

///|
#cfg(target="js")
extern "js" fn cli_error_line(line : String) -> Unit =
  #| function(line) { process.stderr.write(line + "\n"); }
