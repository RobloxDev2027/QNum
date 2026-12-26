# Changelog

## 2.1.0-rc.1

### Correctness and compatibility

- Normalized powers of two that round up to a mantissa of 1. Aligned reciprocal, division and floor division on native and stored negative zero.
- Preserved long decimal coefficients for native parsing. Rejected binary coefficients that already overflowed or underflowed during parsing.
- Fixed missing high suffixes, distinguished the 123 and 153 decimal exponent groups, carried significant digits across formatting transitions and used uppercase Auto exponent suffixes from M through No.
- Validated integer leaderboard scores within ±(2^53 − 1). Tightened malformed Base64 payload handling. Valid v2 records, including padded strings and zero/one shortcuts, remain readable.
- Removed the modulo gap cap. Large shifts use bounded integer residue calculations.
- Calculated bulk prices directly from count to avoid rounding the sum of start and count before subtraction.

### Performance and APIs

- Added reusable constructors, conversions and economy destinations plus nine packed batch operations. See [API usage](README.md#packed-batches).
- Reduced intermediate allocations in economy operations, approximate comparison and interpolation. Added fast paths for native comparisons, basic decimal input, small Auto integers and destination arithmetic.
- Replaced byte-by-byte Base64 bit accumulation with fixed three-byte groups.
- Added paired benchmarks, deterministic QA, independent vectors and a simulation stress test.

### Migration

Keep the existing 16-byte layout and the original save strings. Audit manually generated records before upgrading. User interfaces that compare rendered strings should update snapshots for corrected suffixes and rounding. See [validation notes](QA_REPORT.md) for remaining limitations.

## 2.0.0-rc.1

The comparison baseline contains the original buffer module and API guide at [9345d94](https://github.com/RobloxDev2027/QNum/commit/9345d941c2e278657e7c6edff45981f2dd933c45).
