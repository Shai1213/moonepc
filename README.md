# MoonEPC

[简体中文](README.zh-CN.md) · [Design](docs/design.md) · [Conformance and examples](docs/gs1-tds-2.3-conformance.md) · [Changelog](CHANGELOG.md)

MoonEPC is a MoonBit library and CLI for converting GS1 EPC tag URIs and pure-identity URIs to and from 96-bit RFID tag data. It supports SGTIN-96, SSCC-96, SGLN-96, GRAI-96, numeric GIAI-96 and GDTI-96. The pure MoonBit codec validates each field. Only the CLI uses platform-specific argument, exit and stderr handling.

The library works with the EPC memory field, not reader hardware, air-interface frames or CRCs. It does not implement general barcode or GS1 Application Identifier parsing, GS1 Digital Link, EPCIS events or the full GS1 Tag Data Standard / Tag Data Translation.

## Requirements and installation

- MoonBit compiler `1.0.0-rc3+59b6157b9` and CLI `0.1.20261218`, matching CI.
- CI targets: `wasm`, `wasm-gc`, `js` (Node.js) and Linux `native` (GCC). Windows native is unverified.
- Source version: `0.1.6`. Check [MoonCakes](https://mooncakes.io/docs/Shai1213/moonepc/) for availability before pinning this version.

Add the dependency to your application's `moon.mod`:

```moonbit
import {
  "Shai1213/moonepc@0.1.6",
}
```

Import it in the calling package's `moon.pkg`:

```moonbit
import {
  "Shai1213/moonepc",
}
```

Run `moon update` and `moon check --target wasm --deny-warn` in your application. Place the API example below in `fn main` or a test block. To try the CLI directly, run the following commands from the MoonEPC source root.

## Quick start

```sh
moon run --target wasm cmd/main -- sgtin-encode urn:epc:tag:sgtin-96:3.0614141.812345.6789
# 3074257bf7194e4000001a85

moon run --target wasm cmd/main -- sgtin-decode 3074257bf7194e4000001a85
# urn:epc:tag:sgtin-96:3.0614141.812345.6789

moon run --target wasm cmd/main -- sscc-encode urn:epc:tag:sscc-96:0.123456789012.12345
# 310072fa6468503039000000

moon run --target wasm cmd/main -- sgln-encode urn:epc:tag:sgln-96:3.0614141.00123.456
# 3274257bf400f600000001c8

moon run --target wasm cmd/main -- grai-encode urn:epc:tag:grai-96:5.0614141.81234.123456
# 33b4257bf44f54800001e240

moon run --target wasm cmd/main -- giai-encode urn:epc:tag:giai-96:6.999999.123456789
# 34dbd08fc0000000075bcd15

moon run --target wasm cmd/main -- gdti-encode urn:epc:tag:gdti-96:3.0614141.12345.6789
# 2c74257bf460720000001a85
```

Each scheme has a `<scheme>-encode` command for tag URIs and a `<scheme>-decode` command for exactly 24 hex digits, in either case. The generic commands select the scheme from the URI prefix or EPC header:

```sh
moon run --target wasm cmd/main -- encode urn:epc:tag:gdti-96:3.0614141.12345.6789
# 2c74257bf460720000001a85

moon run --target wasm cmd/main -- decode 2c74257bf460720000001a85
# urn:epc:tag:gdti-96:3.0614141.12345.6789

moon run --target wasm cmd/main -- identity-encode 3 urn:epc:id:gdti:0614141.12345.6789
# 2c74257bf460720000001a85

moon run --target wasm cmd/main -- bits-encode urn:epc:tag:sgtin-96:3.0614141.812345.6789
# 001100000111010000100101011110111111011100011001010011100100000000000000000000000001101010000101
```

`bits-encode` emits 96 binary digits, most significant bit first. `bits-decode` accepts that representation. Use `inspect` with a hex payload to see the decoded fields, `--help` or `-h` for the command list, and `--version` or `-V` for the version.

## MoonBit API

```mbt
let epc = @moonepc.parse_sgtin_tag_uri(
  "urn:epc:tag:sgtin-96:3.0614141.812345.6789",
).unwrap()
let encoded = epc.encode_hex().unwrap()
let decoded = @moonepc.decode_sgtin96(encoded).unwrap()
assert_eq(decoded.to_tag_uri(), epc.to_tag_uri())
```

The example uses known valid inputs. For user input, handle errors via `Result[..., EpcError]`.

- `parse_epc96_tag_uri` selects the scheme from the URI. `decode_epc96` selects it from the header. For a known scheme, use `parse_*_tag_uri` and its typed decoder: `decode_sgtin96`, `decode_sscc96`, `decode_sgln96`, `decode_grai96`, `decode_giai96` or `decode_gdti96`.
- Pure-identity URIs omit the physical tag filter. Both `parse_epc96_identity_uri` and `parse_*_identity_uri` require an explicit filter from 0 to 7. Batch parsers preserve input order and require one filter per identity URI.
- `encode_bytes` and `decode_epc96_bytes` use 12 bytes in network order. `encode_bit_string` and `decode_epc96_bit_string` use 96 binary digits.
- `encode_epc96_records` and `decode_epc96_records` take a fixed stride and an EPC offset within each record. The encoder fills surrounding bytes with the supplied value. The decoder returns a separate result for each row.

### Input and output in 0.1.6

Hex and byte length errors report the length in bits. If the bit count exceeds `Int32`, the decoder returns `InvalidField("bit_length_overflow")` instead of wrapping. `InvalidField("company_prefix_length")` indicates a company prefix outside 6–12 digits. `InvalidPartition(7)` indicates an invalid binary partition.

All six tag URI schemes accept optional control fields after `urn:epc:tag:` in the order `att`, `umi`, `xpc`:

```sh
moon run --target wasm cmd/main -- encode 'urn:epc:tag:[att=x01][umi=1][xpc=x0004]:sgtin-96:3.0614141.812345.6789'
# 3074257bf7194e4000001a85
```

`to_tag_uri()` and an in-memory `to_identity().to_epc96()` preserve the controls. A pure-identity URI carries neither controls nor a filter. The 96-bit payload carries the filter but no controls. Keep the full tag URI if you need to recover them. MoonEPC does not write control words to a reader.

The CLI writes successful results, help and version to stdout. On failure it exits with status 1 and writes diagnostics and any usage text only to stderr.

Record decoding requires `0 <= start <= buffer.length()`, `count >= 0`, `stride >= 12` and `0 <= record_offset <= stride - 12`. Invalid layouts fail the entire call. Otherwise missing or truncated fields report their logical offset per row, or `record_offset_overflow` if the offset exceeds `Int32`. Callers must bound input lengths, record counts and total allocations.

## Development and verification

```sh
moon info
moon fmt
python3 scripts/generate_tds_vectors.py --check
python3 -O scripts/test_verification.py
node scripts/test_reference.cjs
moon build --target all --deny-warn
moon check --target all --deny-warn
moon test --target wasm --deny-warn
moon test --target wasm-gc --deny-warn
moon test --target js --deny-warn
moon test --target native --deny-warn
moon run --target wasm cmd/main -- sgtin-decode 3074257bf7194e4000001a85
```

After changing the generator, run `python3 scripts/generate_tds_vectors.py` before formatting and checking. On pushes, pull requests and manual runs, GitHub Actions checks formatting, public interfaces and fixture integrity, builds and checks all targets, and runs the 62 MoonBit tests and CLI regressions.

## Coverage and limits

An independent Python script uses arbitrary-precision integers to generate 1008 positive vectors: six schemes × seven partitions × eight filters × three field profiles (zero, maximum and asymmetric). Each fixture stores just a URI and its expected hex. Tests derive the 12 network-order bytes and 96 MSB-first bits from that hex without calling MoonEPC. They compare both encoded outputs directly and also decode them back to the URI. A matching swap of the high and low nibbles in both directions can pass a round trip but fails the direct comparison.

The suite also covers 83 invalid binary inputs, 448 invalid numeric or filter URIs, all 24 SSCC reserved bits, 250 unsupported headers, buffer failure atomicity and offset/stride boundaries. These synthetic vectors are neither an official test suite nor exhaustive.

The library rejects unsupported schemes such as SGTIN-198, GRAI-170, alphanumeric GIAI, CPI and GID. It reports unknown headers, incorrect lengths, illegal characters and out-of-range fields rather than guessing or repairing the input.

## Standards, sources and license

The baseline is [GS1 TDS 2.3.0](https://ref.gs1.org/standards/tds/2.3.0/) with [TDT 2.2.0](https://ref.gs1.org/standards/tdt/2.2.0/) as the machine-readable reference. The scope is limited to the six schemes above and excludes the newer “++” schemes. This is not a claim of GS1 certification.

The pinned GS1 TDT reference matched 960/1008 encodings and 888/1008 decodings exactly. The differences involve empty fields in partition 0 and large-integer precision. See the [conformance notes](docs/gs1-tds-2.3-conformance.md) for the classifications and six representative inputs and outputs.

MoonEPC is an independent implementation under [Apache-2.0](LICENSE). The source package contains no GS1 documents, upstream TDT code or JSON data, or bundled standard library source. See [sources and distribution](docs/gs1-tds-2.3-conformance.md#来源与分发). AI assisted with writing and reviewing the code, tests and documentation. Maintainers remain responsible for verifying the implementation against the standards and reproducible tests.
