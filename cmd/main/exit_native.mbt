///|
#cfg(target="native")
extern "c" fn cli_exit_failure(code : Int32) -> Unit = "exit"

///|
#cfg(target="native")
fn cli_args() -> Array[String] {
  @env.args()
}

///|
#cfg(target="native")
extern "c" fn error_byte(code : Int32) -> Unit = "moonepc_error_byte"

///|
#cfg(target="native")
fn cli_error_line(line : String) -> Unit {
  // Unknown command names can contain non-ASCII characters.
  for byte in @utf8.encode(line) {
    error_byte(byte.to_int())
  }
  error_byte(10)
}
