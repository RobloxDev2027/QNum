# QNum 2.1.0-rc.1 verification

The baseline is [9345d94](https://github.com/RobloxDev2027/QNum/commit/9345d941c2e278657e7c6edff45981f2dd933c45). Candidate QuickNum.lua has Git blob `5a12cdc59567aa825c97731fbbe5b5ce4740e62a`. The release remains a candidate. Testing used standalone Luau on Linux. Roblox Studio, live DataStores, mobile devices and multi-server behavior remain unverified.

## Reproduction

Run from the repository root with Luau CLI, luau-analyze and Python 3 on PATH. The Python script uses the standard library. It creates temporary Luau vectors under tests and removes them on exit.

```sh
luau-analyze QuickNum.lua tests/*.luau
luau -O2 tests/Edges.luau
luau -O2 --codegen tests/Edges.luau
luau -O2 tests/Correctness.luau -a quick
luau -O2 --codegen tests/Correctness.luau
python3 tests/Oracle.py luau
luau -O2 --codegen tests/Stress.luau -a 100000
luau -O2 --codegen tests/Memory.luau
git show 9345d941c2e278657e7c6edff45981f2dd933c45:QuickNum.lua > tests/Baseline.lua
luau -O2 --codegen tests/Benchmark.luau -a ./Baseline
```

Keep the temporary baseline outside version control. The benchmark path resolves relative to the benchmark file. The CLI runners use relative imports and the memory probes force collection. These runners target standalone Luau. Only the module is needed in Studio.

## Test results

The full run passed 50,000,000 counted assertions with zero failures. The test driver uses seed 21001. It stops on the first failed assertion. Reproduce with the same CLI and seed. The quick interpreter run separately passed 50,000 assertions. Neither setup checks nor supplemental checks are included in the 50 million.

| Suite | Passed | Reference or property |
| --- | ---: | --- |
| Arithmetic | 15,000,000 | Native addition, subtraction, multiplication, division and square root in overlapping ranges |
| Comparison | 8,000,000 | Eight predicates and ordering checks including equal and opposite pairs |
| Normalization | 5,000,000 | frexp components, fractional shifts, idempotence and validation |
| Boundaries | 5,000,000 | Huge binary exponents, identity, cancellation, dominance and native subnormal conversion |
| Destination and mutation | 5,000,000 | Return identity and numerical result with independent, left, right and shared operands |
| Persistence | 4,000,000 | Byte equality, canonical re-encoding, score bounds and quantization |
| Economy | 3,000,000 | Independently iterated small integer prices, affordability and caps |
| Formatting and parsing | 2,000,000 | Independent grouping and 17-digit native decimal round trips |
| Invalid inputs | 2,000,000 | Malformed decimal strings and fractional scores |
| Regression | 1,000,000 | Signed native integer remainders |
| **Total** | **50,000,000** | **0 failed** |

The strict type check and both edge runs passed. The edge suite exercises all arithmetic variants, aliasing, 20 display modes, legacy fixtures, nonfinite values, native extrema and near-unit price ratios. The Python oracle independently passed 5,000 integer modulo cases and 5,000 little-endian Base64 vectors. It compares remainders at the stored precision, including exponent gaps beyond 2^53. Agreement between variants checks consistency and cannot independently prove mathematical accuracy.

## Audit findings

| Severity | Finding and resolution |
| --- | --- |
| High | `pow2(-2^-60)` could store (1, 0), outside the valid mantissa range. A rounded carry now produces (0.5, 1). |
| High | A native negative zero and stored zero produced different reciprocal and division signs. All normal constructors and division paths now use the positive zero convention. |
| High | A missing suffix could reduce `1e3004` to `10.000` in mode 4. Scientific fallback begins when the suffix table runs out. |
| High | The decoder silently repaired malformed records, including a zero mantissa with an invalid exponent. It now validates the pair and raises an error. Preserve original data for manual inspection. |
| Medium | Leaderboard decoding accepted fractional scores and ±2^53 outside the encoder contract. Both are rejected. |
| Medium | `bulkCost` added start to count before subtracting start. Passing the count directly prevents a small count disappearing at a large index. The purchase API still requires safe integer indices. |
| Medium | Decimal input previously used an 18-character significant prefix. Native conversion can now use the full coefficient. Out-of-range binary coefficients raise an error instead of silently becoming zero or infinity. |
| Medium | Modulo rejected large exponent gaps and scaled linearly up to the limit. Small gaps now use exact binary scaling and fmod. Larger gaps use repeated squaring with bounded residue addition. |
| Low | Two suffix groups shared Qg. The exponent-153 group now uses Qq. Auto uses M for a million in an exponent. Significance is recalculated on unit carry. |

The exponent-one shortcuts are intentional. When a product needs a left shift, its exponent is b + d − 1. Substituting d = 1 leaves b unchanged, and b = 1 leaves d unchanged. A quotient needing a right shift has exponent b − d + 1, which becomes b when d = 1. The shortcuts avoid rounding a large intermediate exponent. Equal-exponent comparisons use the mantissas. The earlier suspected equality defect was not reproduced.

## Scope and remaining risks

- The payload remains two f64 components and preserves canonical v2 saves. The leaderboard retains a lossy, saturating score. Keep exact saves separately. Strict decoder rejection is intentional for previously repaired malformed data.
- Stored exponents above 2^53 can lose unit increments. Logarithms, decimal conversion and economy formulas are approximate. Extreme prices can tie, overflow or lose significance. The purchase check uses representable prices.
- Ordinary arithmetic accepts trusted QNum buffers and checks their length. Validate untrusted component pairs at ingestion. Packed operations assume validated rows.
- The simulator is an accelerated single-process workload. It cannot prove a live server is leak-free. See [performance results](BENCHMARKS.md) for the observed heap and timing data.
