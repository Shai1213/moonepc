///|
test "SSCC rejects every nonzero reserved bit through public binary entrances" {
  let good = @moonepc.parse_epc96_tag_uri(
    "urn:epc:tag:sscc-96:0.123456789012.12345",
  ).unwrap()
  let pristine = good.encode_bytes().unwrap()
  for bit in 0..<24 {
    let bytes = pristine.copy()
    let index = 11 - bit / 8
    bytes[index] = (1 << (bit % 8)).to_byte()
    assert_true(@moonepc.decode_epc96_bytes(bytes) is Err(_))
    let hex = bytes
      .map(fn(b) {
        let text = b.to_uint().to_string(radix=16)
        if text.length() == 1 {
          "0" + text
        } else {
          text
        }
      })
      .fold(init="", fn(a, b) { a + b })
    assert_true(@moonepc.decode_sscc96(hex) is Err(_))
    assert_true(@moonepc.decode_epc96(hex) is Err(_))
    let batch = @moonepc.decode_epc96_batch([hex, good.encode_hex().unwrap()])
    assert_true(batch[0] is Err(_))
    assert_eq(batch[1].unwrap().to_tag_uri(), good.to_tag_uri())
    let records = @moonepc.decode_epc96_records(bytes, 0, 1, 12, 0).unwrap()
    assert_true(records[0] is Err(_))
  }
}
