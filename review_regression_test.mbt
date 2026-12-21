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

///|
test "partition zero has empty reference not empty serial or extension" {
  for scheme in ["sgln", "grai", "gdti"] {
    let prefix = "urn:epc:tag:" + scheme + "-96:0.123456789012."
    let valid = prefix + ".0"
    assert_eq(@moonepc.parse_epc96_tag_uri(valid).unwrap().to_tag_uri(), valid)
    assert_true(@moonepc.parse_epc96_tag_uri(prefix + ".") is Err(_))
    assert_true(@moonepc.parse_epc96_tag_uri(prefix + "0.0") is Err(_))
  }
}

///|
test "unsupported headers rejected and all byte length boundaries checked" {
  let known = [44, 48, 49, 50, 51, 52]
  for header in 0..<256 {
    if !known.contains(header) {
      let bytes = Array::make(12, (0).to_byte())
      bytes[0] = header.to_byte()
      assert_true(@moonepc.decode_epc96_bytes(bytes) is Err(_))
      assert_true(@moonepc.decode_epc96_bytes_at(bytes, 0) is Err(_))
    }
  }
  for length in [0, 1, 11, 13, 24, 10000] {
    assert_true(
      @moonepc.decode_epc96_bytes(Array::make(length, (0).to_byte())) is Err(_),
    )
  }
  assert_true(@moonepc.decode_epc96(String::make(10000, '0')) is Err(_))
  assert_true(
    @moonepc.decode_epc96_bit_string(String::make(10000, '0')) is Err(_),
  )
}

///|
test "failed buffer writes are atomic including integer offset extremes" {
  let value = @moonepc.parse_epc96_tag_uri(
    "urn:epc:tag:sgtin-96:3.0614141.812345.6789",
  ).unwrap()
  for size in [0, 11, 12, 16] {
    for offset in [-2147483648, -1, size, 2147483647] {
      let bytes = Array::make(size, (165).to_byte())
      assert_true(
        @moonepc.encode_epc96_bytes_into(value, bytes, offset) is Err(_),
      )
      assert_true(@moonepc.decode_epc96_bytes_at(bytes, offset) is Err(_))
      for byte in bytes {
        assert_eq(byte.to_uint(), 165U)
      }
    }
  }
}

///|
test "truncated records report logical field offsets beyond the buffer" {
  let bytes = Array::make(18, (0).to_byte())
  let value = @moonepc.decode_epc96("3074257bf7194e4000001a85").unwrap()
  @moonepc.encode_epc96_bytes_into(value, bytes, 3).unwrap()
  let rows = @moonepc.decode_epc96_records(bytes, 1, 4, 16, 2).unwrap()
  assert_eq(rows.length(), 4)
  assert_eq(rows[0].unwrap().to_tag_uri(), value.to_tag_uri())
  for index in 1..<4 {
    match rows[index] {
      Err(@moonepc.InvalidByteOffset(offset)) =>
        assert_eq(offset, 3 + 16 * index)
      _ => fail("missing record needs a byte offset")
    }
  }
}

///|
test "record offsets distinguish Int32 max from later unrepresentable fields" {
  let rows = @moonepc.decode_epc96_records([], 0, 4, 0x7fffffff, 0).unwrap()
  assert_true(rows[0] is Err(@moonepc.InvalidByteOffset(0)))
  assert_true(rows[1] is Err(@moonepc.InvalidByteOffset(0x7fffffff)))
  for index in 2..<4 {
    assert_true(
      rows[index] is Err(@moonepc.InvalidField("record_offset_overflow")),
    )
  }
  let shifted = @moonepc.decode_epc96_records([], 0, 2, 0x7fffffff, 1).unwrap()
  assert_true(shifted[0] is Err(@moonepc.InvalidByteOffset(1)))
  assert_true(
    shifted[1] is Err(@moonepc.InvalidField("record_offset_overflow")),
  )
}
