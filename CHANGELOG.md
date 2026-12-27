# Changelog

## 0.1.6

- Check all 1008 positive vectors across six schemes against the 12 network-order bytes and 96 MSB-first bits derived from independent hex expectations. Keep the round trips to test decoding as well.
- Add a hand-checked vector covering all 16 hex digits and regression checks for removed assertions or reversed bit order. The public API and wire format are unchanged.

## 0.1.5

- Prevent overflow in bit-length diagnostics for oversized byte arrays and hex strings.
- Bound component collection in all six tag and identity URI parsers. Reject oversized fields before constructing a longer tag URI that could exceed the runtime string limit.
- Check executable vector assertions as well as fixtures, reconcile per-row reference translations, and verify complete CLI diagnostics.
- Exclude Python bytecode caches from the source package after running the verification scripts.

## 0.1.4

- Preserve validated tag controls in URI conversions, separate from the EPC payload.
- Distinguish malformed components, company prefix lengths, binary partitions and actual header numbers.
- Keep failed CLI diagnostics on stderr, including Unicode and long piped messages.
- Verify fixtures under optimized Python and classify exact pinned TDT differences, not whole ranges.
- Pin MoonBit 1.0.0-rc3+59b6157b9 for local checks and CI.

## 0.1.3

- Fix the reproducible GS1 comparison download path under `demo/` without changing the pinned revision or checksums.
- Preserve the requested EPC field address for every truncated or missing record. Report out-of-range logical offsets without wrapping, clamping or changing the public API.
- Distinguish unsupported URI schemes from unknown binary headers in CLI errors without echoing the URI.
- Pin MoonBit 1.0.0-rc2+ca74ebe6d and add cross-runtime offset and CLI regression checks.
- Document the provenance and redistribution boundaries of synthetic vectors, external reference materials and the standard library.

## 0.1.2

- Reject all nonzero SSCC-96 reserved bits through every binary decoding entry.
- Normalize Node.js CLI arguments and verify argument/error contracts on wasm, wasm-gc, JS and Linux native.
- Pin MoonBit 1.0.0-rc1+3c0520448; strictly format, build, check and test all four runtimes.
- Add 1008 independent normative synthetic vectors, 83 invalid binary vectors and 448 invalid numeric/filter URIs; 50 tests per runtime.
- Verify buffer failure atomicity and document caller-owned resource limits.
- Publish a hash-pinned, reproducible GS1 TDT comparison runner with classified differences (960/1008 encode, 888/1008 decode); no certification claim.

## 0.1.1

- Add a regression matrix for all eight 3-bit filter values across six EPC-96 schemes (48 scheme/filter roundtrips).
- Distinguish local regression coverage from the six official TDT reference-vector comparisons.

## 0.1.0

- Add strict EPC-96 URI parsing and encoding/decoding for SGTIN, SSCC, SGLN, GRAI, numeric GIAI and GDTI.
- Add generic dispatch, explicit-filter identity URI conversion, bit-string and network-order byte codecs, batch operations and fixed-stride record helpers.
- Add a command-line interface for scheme-specific and generic conversion, identity encoding, bit strings and EPC inspection.
- Validate decoded binary fields against decimal partition capacities and reject SGTIN serial forms that cannot round-trip without losing leading zeros.
- Verify six GS1 TDT reference vectors and malformed/boundary cases across WASM, JavaScript and wasm-gc test targets; 32 test cases pass on each target.
