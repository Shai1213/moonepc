///|
test "TDS oracle preserves nibble order and leading zeros for every hex digit" {
  // Deliberately not an EPC header: this check must not need a working codec.
  let (bytes, bits) = tds_expected_binary("0123456789abcdef0080f10e")
  let expected : Array[Byte] = [
    0x01, 0x23, 0x45, 0x67, 0x89, 0xab, 0xcd, 0xef, 0x00, 0x80, 0xf1, 0x0e,
  ]
  assert_eq(bytes, expected)
  assert_eq(
    bits,
    "00000001001000110100010101100111" +
    "10001001101010111100110111101111" +
    "00000000100000001111000100001110",
  )
}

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

///|
test "tag controls survive URI round-trip, not EPC payload or pure identity" {
  for
    suffix in [
      "sgtin-96:3.9521141.112345.400", "sscc-96:0.123456789012.12345", "sgln-96:3.123456789012..0",
      "grai-96:5.0614141.81234.123456", "giai-96:6.999999.123456789", "gdti-96:3.0614141.12345.6789",
    ] {
    let tag = "urn:epc:tag:" + suffix
    let plain = @moonepc.parse_epc96_tag_uri(tag).unwrap()
    for
      control in [
        "[umi=0]", "[umi=1]", "[att=x01][xpc=x0004]", "[att=x0F][umi=1][xpc=x80011234]",
      ] {
      let controlled = "urn:epc:tag:" + control + ":" + suffix
      let v = @moonepc.parse_epc96_tag_uri(controlled).unwrap()
      assert_eq(v.to_tag_uri(), controlled)
      assert_eq(v.to_identity_uri(), plain.to_identity_uri())
      assert_eq(v.to_identity().to_epc96().unwrap().to_tag_uri(), controlled)
      assert_eq(v.encode_hex().unwrap(), plain.encode_hex().unwrap())
      assert_eq(
        @moonepc.decode_epc96_bytes(v.encode_bytes().unwrap())
        .unwrap()
        .to_tag_uri(),
        tag,
      )
    }
  }
}

///|
test "strict controls reject duplicate, unordered, incomplete and malformed fields" {
  let suffix = "sgtin-96:3.0614141.812345.6789"
  for
    bad in [
      "[]", "[umi=]", "[umi=2]", "[umi=00]", "[umi=0][umi=1]", "[umi=0][att=x01]",
      "[xpc=x1234][umi=1]", "[att=xag]", "[att=x0f]", "[xpc=x000a]", "[xpc=x800abcde]",
      "[xpc=x00001234]", "[xpc=x7FFFFFFF]", "[att=x01]:[umi=0]", "[att=x1]", "[att=x012]",
      "[xpc=x123]", "[xpc=x12345]", "[xpc=x1234567Z]", "[xpc=x💡12]", "[attr=x00]",
      "[UMI=1]", "[umi=1", "[umi=1]x", "[umi=1]]", "[[umi=1]",
    ] {
    let uri = "urn:epc:tag:" + bad + ":" + suffix
    assert_true(
      @moonepc.parse_epc96_tag_uri(uri)
      is Err(@moonepc.InvalidField("controls")),
    )
    assert_true(@moonepc.parse_sgtin_tag_uri(uri) is Err(_))
  }
  assert_true(
    @moonepc.parse_epc96_tag_uri("urn:epc:tag:[umi=1]" + suffix) is Err(_),
  )
  assert_true(
    @moonepc.parse_epc96_identity_uri(
      "urn:epc:id:[umi=1]:sgtin:0614141.812345.6789", 3,
    )
    is Err(_),
  )
}

///|
test "company prefix length is not a partition index" {
  for
    (name, tail) in [
      ("sgtin", ".812345.6789"),
      ("sscc", ".12345"),
      ("sgln", ".00123.456"),
      ("grai", ".81234.1"),
      ("giai", ".1"),
      ("gdti", ".12345.1"),
    ] {
    for company in ["", "06141", "1234567890123"] {
      let uri = "urn:epc:tag:" + name + "-96:3." + company + tail
      assert_true(
        @moonepc.parse_epc96_tag_uri(uri)
        is Err(@moonepc.InvalidField("company_prefix_length")),
      )
      let id = "urn:epc:id:" + name + ":" + company + tail
      assert_true(
        @moonepc.parse_epc96_identity_uri(id, 3)
        is Err(@moonepc.InvalidField("company_prefix_length")),
      )
    }
  }
  assert_true(
    @moonepc.decode_epc96("301c00000000000000000000")
    is Err(@moonepc.InvalidPartition(7)),
  )
}

///|
test "SGTIN component count, scheme prefix and header are distinct diagnostics" {
  for suffix in ["3.0614141.812345", "3.0614141.812345.6789.0"] {
    assert_true(
      @moonepc.parse_sgtin_tag_uri("urn:epc:tag:sgtin-96:" + suffix)
      is Err(@moonepc.InvalidField("components")),
    )
  }
  assert_true(
    @moonepc.parse_sgtin_tag_uri("wrong") is Err(@moonepc.InvalidPrefix),
  )
}

///|
test "scheme decoders report actual header in decimal" {
  let wrong = "ff0000000000000000000000"
  assert_true(
    @moonepc.decode_sgtin96(wrong) is Err(@moonepc.UnsupportedScheme("255")),
  )
  assert_true(
    @moonepc.decode_sscc96(wrong) is Err(@moonepc.UnsupportedScheme("255")),
  )
  assert_true(
    @moonepc.decode_sgln96(wrong) is Err(@moonepc.UnsupportedScheme("255")),
  )
  assert_true(
    @moonepc.decode_grai96(wrong) is Err(@moonepc.UnsupportedScheme("255")),
  )
  assert_true(
    @moonepc.decode_giai96(wrong) is Err(@moonepc.UnsupportedScheme("255")),
  )
  assert_true(
    @moonepc.decode_gdti96(wrong) is Err(@moonepc.UnsupportedScheme("255")),
  )
}

///|
test "typed tag entry points preserve controls and reject invalid widths" {
  let p = "urn:epc:tag:[att=xEF][umi=0][xpc=xABCD0000]:"
  let bad = "urn:epc:tag:[xpc=x00001]:"
  let sgtin = "sgtin-96:3.0614141.812345.6789"
  assert_eq(
    @moonepc.parse_sgtin_tag_uri(p + sgtin).unwrap().to_tag_uri(),
    p + sgtin,
  )
  assert_true(
    @moonepc.parse_sgtin_tag_uri(bad + sgtin)
    is Err(@moonepc.InvalidField("controls")),
  )
  let sscc = "sscc-96:0.123456789012.12345"
  assert_eq(
    @moonepc.parse_sscc_tag_uri(p + sscc).unwrap().to_tag_uri(),
    p + sscc,
  )
  assert_true(
    @moonepc.parse_sscc_tag_uri(bad + sscc)
    is Err(@moonepc.InvalidField("controls")),
  )
  let sgln = "sgln-96:3.0614141.00123.456"
  assert_eq(
    @moonepc.parse_sgln_tag_uri(p + sgln).unwrap().to_tag_uri(),
    p + sgln,
  )
  assert_true(
    @moonepc.parse_sgln_tag_uri(bad + sgln)
    is Err(@moonepc.InvalidField("controls")),
  )
  let grai = "grai-96:5.0614141.81234.123456"
  assert_eq(
    @moonepc.parse_grai_tag_uri(p + grai).unwrap().to_tag_uri(),
    p + grai,
  )
  assert_true(
    @moonepc.parse_grai_tag_uri(bad + grai)
    is Err(@moonepc.InvalidField("controls")),
  )
  let giai = "giai-96:6.999999.123456789"
  assert_eq(
    @moonepc.parse_giai_tag_uri(p + giai).unwrap().to_tag_uri(),
    p + giai,
  )
  assert_true(
    @moonepc.parse_giai_tag_uri(bad + giai)
    is Err(@moonepc.InvalidField("controls")),
  )
  let gdti = "gdti-96:3.0614141.12345.6789"
  assert_eq(
    @moonepc.parse_gdti_tag_uri(p + gdti).unwrap().to_tag_uri(),
    p + gdti,
  )
  assert_true(
    @moonepc.parse_gdti_tag_uri(bad + gdti)
    is Err(@moonepc.InvalidField("controls")),
  )
  let batch = @moonepc.parse_epc96_tag_uri_batch([
    p + sgtin,
    bad + gdti,
    p + sscc,
  ])
  assert_eq(batch[0].unwrap().to_tag_uri(), p + sgtin)
  assert_true(batch[1] is Err(@moonepc.InvalidField("controls")))
  assert_eq(batch[2].unwrap().to_tag_uri(), p + sscc)
}
