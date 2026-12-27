# Design Notes

MoonEPC separates identifier text from the fixed 96-bit tag-memory record. The public scheme structs retain the GS1 decimal components and filter; the generic `Epc96` enum provides scheme-independent dispatch without erasing the original scheme.

## Encoding model

The first 8 bits select a scheme header, the next 3 bits carry the tag filter, and the next 3 bits select one of seven partition rows. A row determines the company-prefix decimal width and the corresponding binary width. Scheme fields occupy the remaining bits according to their fixed EPC-96 layout. The implementation writes and reads fields most-significant-bit first within 32-bit words and emits network-order bytes.

Text parsing validates decimal syntax, partition widths, filter range and field capacity before constructing a value. Decoding performs the inverse checks, including rejecting bit patterns whose values cannot be represented by the row's decimal field width. This prevents a byte sequence from being accepted and then rendered as an invalid EPC URI.

The typed and generic parsers share one control-field validator. `to_tag_uri()` retains explicit controls including zeros. They are URI metadata, not part of the EPC payload. A binary decode cannot recover them. Keep the tag URI for persistence; `Epc96Identity` retains the original immutable tag in memory.

Pure-identity URIs omit controls and the physical tag filter. MoonEPC therefore requires the caller to supply it when parsing an identity URI and preserves it explicitly in `Epc96Identity` when converting a tag value for storage.

## Buffer integration

The byte API uses exactly 12 bytes per tag. `decode_epc96_bytes_at` and `encode_epc96_bytes_into` accept an offset into a caller-owned buffer and validate the full range before reading or writing. Fixed-stride record helpers accept a stride and EPC offset; decoding reports each row independently so a malformed row does not discard later rows. These APIs describe an EPC memory field only, not a reader protocol frame, checksum or air-interface message.

The call requires `0 <= start <= buffer.length()`, nonnegative count, `stride >= 12` and `0 <= record_offset <= stride - 12`. An invalid start or layout is an outer error, including at zero count. For row `i`, the EPC field begins at `start + i * stride + record_offset`. Missing or partial fields report `InvalidByteOffset` with that logical address, not the end of the buffer. An address above `Int32` maximum reports `InvalidField("record_offset_overflow")` for that row. Later rows are never redirected to an earlier byte range.

## CLI output

Successful commands, help and version write to stdout. Failures write diagnostics to stderr and exit with status 1. The CLI uses moonrun stream 2 on WebAssembly, Node stderr with deferred exit, and an original C stdio adapter with UTF-8 bytes on native. The codec itself is independent of those host interfaces.

## Verification boundary

An independent Python bigint oracle supplies 1008 valid URI/hex pairs across all six schemes. For each pair the tests combine successive hex digits into 12 network-order bytes and expand each digit into four bits, most significant first. Neither expectation uses the library. Comparing both outputs before decoding catches ordering mistakes that matching encoder and decoder bugs could hide in a round trip.

Other tests cover partition boundaries, malformed decimal fields, invalid binary partitions, identity/filter behavior, offsets and partial records. See the [conformance evidence](gs1-tds-2.3-conformance.md) for differences from the pinned GS1 TDT implementation. These finite tests do not establish GS1 certification.

## Resource contract

Single hex/bit/byte decoders reject lengths other than 24 characters, 96 characters, or 12 bytes before field processing. URI parsing is linear in the supplied string length. Batch helpers allocate one result per requested item; record decoding deliberately returns `count` entries, including errors for absent/truncated rows, rather than silently truncating the result. `encode_epc96_records` rejects Int32 multiplication overflow, but its output allocation still scales as `values.length() * stride`. These are in-memory library APIs, not quota-enforcing network endpoints: callers handling untrusted requests must bound URI length, item/count and total output byte size before calling. No claim of an application-wide memory limit is made. The library has no filesystem, network, external process or shared mutable cache in its core.
