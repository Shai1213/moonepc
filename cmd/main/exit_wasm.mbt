///|
#cfg(target="wasm")
fn cli_exit_failure(code : Int32) -> Unit = "wasi_snapshot_preview1" "proc_exit"

///|
#cfg(target="wasm-gc")
fn cli_exit_failure(code : Int32) -> Unit = "__moonbit_sys_unstable" "exit"

///|
#cfg(target="wasm")
fn cli_args() -> Array[String] {
  @env.args()
}

///|
#cfg(target="wasm-gc")
fn cli_args() -> Array[String] {
  @env.args()
}

///|
// Both moonrun targets expose the same character stream ABI (2 = stderr).
#cfg(any(target="wasm", target="wasm-gc"))
fn error_char(stream : Int32, code : Int32) -> Unit = "__moonbit_io_unstable" "write_char"

///|
#cfg(any(target="wasm", target="wasm-gc"))
fn error_flush(stream : Int32) -> Unit = "__moonbit_io_unstable" "flush"

///|
#cfg(any(target="wasm", target="wasm-gc"))
fn cli_error_line(line : String) -> Unit {
  for c in line {
    error_char(2, c.to_int())
  }
  error_char(2, 10)
  error_flush(2)
}
