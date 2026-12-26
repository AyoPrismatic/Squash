# Changelog

## ayoprismatic/squash 1.0.2

- Short buffers write their length directly when space permits. Encoded bytes and cursor growth are unchanged.
- Scalar signed reads use the same signed high word as arrays. This fixes a sign error near the positive limits of i56 and i64. Out-of-range i64 writes now wrap the low word consistently with arrays.
- Base conversion returns an empty string when the input contains no digits in the source alphabet, including when the target alphabet has fewer than two characters. This avoids a nonterminating loop.
- Enabled strict checks across the tests and fixed the headless test place and standalone integer boundary checks.

## ayoprismatic/squash 1.0.1

- Faster short string writes and variable-length integer encoding and decoding. The public API and wire format are unchanged.

## ayoprismatic/squash 1.0.0

Fork of `data-oriented-house/squash@5.0.0` (6ce4f1e). Same public API. The 359 samples of `test/spec.luau` write exactly the
bytes of 5.0.0, so stored data stays readable. Only values that 5.0.0 lost or could not write have new bytes; a reader on
5.0.0 can't read those. The datatypes were tested with Lune's versions, single facts (rotations, engine limits) in Studio.

### Fixed

- Arrays with more booleans than fit into the cursor threw (65 in a new one).
- `array(x, 0)` and `array(x)` were one codec, the first one that was made decided how both work.
- Tuples skipped nil values, which shifted everything after them, and returned too few values.
- Rotations close to a half turn came back up to 57 degrees off, because `ToAxisAngle` returns another axis there.
- `u64` from 2^63 on, and `range` with a span from 2^53 on, lost low digits.
- `DateTime` before 1970, `TweenInfo` with endless repeats (came back as 127).
- `CatalogSearchParams` with asset types threw; bundle types and the creator were lost. Lost as well: `Tolerance` and more
  than 65535 `MaxParts` of `OverlapParams`, the tangents of `FloatCurveKey`, `AcousticAbsorption` of `PhysicalProperties`.
- `Font` from the catalog threw. Fonts and catalog searches could write past the end of a full cursor.
- `string(length)`: shorter strings were filled with old bytes of the cursor, longer ones could throw. Now zeros, and cut.
- Reading from an empty or cut off cursor returned its header or allocated what a wrong length asked for. It throws, the
  cursor keeps its position.
- Throw instead of shifting the data: maps and tables with another size than their fixed length, literals after the 256th.
- `print` of a large cursor.
- Codecs that nobody uses anymore can be freed. Their caches grew for good with each new length, range or custom codec.
- `default.project.json` can be built, the package has its license.

### Faster (medians of offline Lune runs against 5.0.0: interpreted / native code)

- Arrays of 1000: `u16` -71% / -81%, `u40` -38% / -49%, optional `u16` -15% / -14%, optional booleans -22% / -34%.
- Array of 60 booleans -38% / -69%. Records: 5 numbers -18% / -27%, with flags and optional fields -41% / -55%.
- `vlq` -40% / -25%, `vector3(f32)` -46% / -36%, `u8` -12% / -17%, strings -16% / -1%. `CFrame` unchanged.
- Converting 512 digits to base 256 -65%.

### Not changed

- `table` numbers its types in the order of the schema table. Build the schema in the same way on both sides.
- `EnumItem` writes the position in the sorted list of items, which changes when Roblox adds an item in between.
- `vlq` holds whole numbers from 0 up to 2^53 (exactly), a negative number is not an error.
- `string.convert` skips characters that are not in the alphabet.
