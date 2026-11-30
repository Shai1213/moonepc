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
