///|
test "bit diagnostics do not wrap at the Int32 boundary" {
  for width in [4, 8] {
    let max_length = 0x7fffffff / width
    assert_true(
      invalid_bit_length(max_length, width) is InvalidBitLength(n) &&
      n == 0x7fffffff - width + 1,
    )
    for
      length in [max_length + 1, (max_length + 1) * 2 + 96 / width, 0x7fffffff] {
      assert_true(
        invalid_bit_length(length, width) is InvalidField("bit_length_overflow"),
      )
    }
  }
  assert_true(
    decode_epc96_bytes(Array::make(13, b'0')) is Err(InvalidBitLength(104)),
  )
  assert_true(decode_epc96("000") is Err(InvalidBitLength(12)))
  assert_true(decode_giai96("") is Err(InvalidBitLength(0)))
}

///|
test "separator-heavy input fails without hiding extra or empty components" {
  let dots = ".".repeat(100000)
  for scheme in ["sgtin", "sscc", "sgln", "grai", "giai", "gdti"] {
    assert_true(
      parse_epc96_tag_uri("urn:epc:tag:[umi=1]:" + scheme + "-96:" + dots)
      is Err(InvalidField("components")),
    )
    assert_true(
      parse_epc96_identity_uri("urn:epc:id:" + scheme + ":" + dots, 3)
      is Err(InvalidField("identity_components")),
    )
  }
  let valid = "urn:epc:tag:sgln-96:1.123456789012..9"
  let rows = parse_epc96_tag_uri_batch([valid + ".", valid + dots, valid])
  assert_true(rows[0] is Err(InvalidField("components")))
  assert_true(rows[1] is Err(InvalidField("components")))
  assert_eq(rows[2].unwrap().to_tag_uri(), valid)
}

///|
test "oversized fields are rejected before identity expansion with no truncation" {
  let max_asset = "4611686018427387903"
  let extra = max_asset + "0"
  assert_true(
    uri_components(extra[:], ["asset_reference"], "components")
    is Err(InvalidField("asset_reference")),
  )
  let long = "9".repeat(100000)
  for
    (name, middle, error) in [
      ("sgtin", "123456.1234567.", "serial"),
      ("sscc", "123456.", "serial_reference"),
      ("sgln", "123456.123456.", "extension"),
      ("grai", "123456.123456.", "serial"),
      ("giai", "123456.", "asset_reference"),
      ("gdti", "123456.123456.", "serial"),
    ] {
    let id = "urn:epc:id:" + name + ":" + middle + long
    let tag = "urn:epc:tag:" + name + "-96:7." + middle + long
    assert_true(
      parse_epc96_identity_uri(id, 7) is Err(InvalidField(reason)) &&
      reason == error,
    )
    assert_true(
      parse_epc96_tag_uri(tag) is Err(InvalidField(reason)) && reason == error,
    )
  }
  let prefix = "urn:epc:id:giai:123456."
  let batch = parse_epc96_identity_uri_batch(
    [prefix + extra, prefix + max_asset],
    [0, 7],
  ).unwrap()
  assert_true(batch[0] is Err(InvalidField("asset_reference")))
  assert_eq(batch[1].unwrap().to_identity_uri(), prefix + max_asset)
}
