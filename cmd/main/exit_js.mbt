///|
#cfg(target="js")
extern "js" fn cli_exit_failure(code : Int32) -> Unit =
  #| function(code) {
  #|   if (typeof process !== "undefined" && typeof process.exit === "function") {
  #|     process.exit(code);
  #|   }
  #|   throw new Error("CLI process exit is unavailable");
  #| }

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
