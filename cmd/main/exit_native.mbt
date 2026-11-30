///|
#cfg(target="native")
extern "c" fn cli_exit_failure(code : Int32) -> Unit = "exit"

///|
#cfg(target="native")
fn cli_args() -> Array[String] {
  @env.args()
}
