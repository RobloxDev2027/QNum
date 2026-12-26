# QuickNum (QNum)

A lightweight, buffer-based large-number library for **Roblox and Luau**, designed for incremental games, simulators, upgrade economies and other systems that need values beyond the native floating-point range.

![Luau](https://img.shields.io/badge/Luau-strict-00A2FF)
![Version](https://img.shields.io/badge/version-2.1.0--rc.1-orange)
![Representation](https://img.shields.io/badge/payload-16%20bytes-blue)
![Runtime](https://img.shields.io/badge/runtime-Roblox-red)

> **Release status:** v2.1.0-rc.1. The library is under active development. Profile it in your own Roblox experience and validate saved data before migrating production systems.

[Release notes](CHANGELOG.md) · [Correctness and compatibility](QA_REPORT.md) · [Performance and memory](BENCHMARKS.md)

## Contents

- [Features](#features)
- [Installation](#installation)
- [Quick start](#quick-start)
- [Number representation](#number-representation)
- [Formatting](#formatting)
- [Arithmetic and buffer reuse](#arithmetic-and-buffer-reuse)
- [Packed batches](#packed-batches)
- [Simulator economics](#simulator-economics)
- [Serialization and leaderboards](#serialization-and-leaderboards)
- [API reference](#api-reference)
- [Performance and limitations](#performance-and-limitations)
- [Credits](#credits)

## Features

- Compact 16-byte binary scientific representation.
- Arithmetic with native numbers and QNum buffers.
- Numbers beyond the native `1.79e308` boundary.
- In-place operations and reusable destination buffers.
- Scientific, engineering, suffix, comma and automatic number formatting.
- Configurable precision, rounding and display thresholds.
- Compact Base64 persistence and quantized leaderboard scores.
- Geometric cost calculations and buy-max utilities.
- Strict Luau typing and native compilation directives.
- No external runtime dependencies.

## Installation

1. Open [QuickNum.lua](QuickNum.lua) and copy its source.
2. In Roblox Studio, create a ModuleScript named `QuickNum` in `ReplicatedStorage`.
3. Paste the source into the ModuleScript.
4. Require the module from your scripts:

```luau
local Q = require(game.ReplicatedStorage.QuickNum)
```

Use server-side validation for authoritative currency and upgrade transactions.

## Quick start

```luau
local Q = require(game.ReplicatedStorage.QuickNum)

local balance = Q.fromString("1.234e1000")
local reward = Q.new10(2, 1000)
local total = Q.add(balance, reward)

print(Q.format(balance, Q.SuffixTypes.Auto))
print(Q.format(total, Q.SuffixTypes.Auto))
print(Q.gt(total, balance))
```

Expected output:

```text
1.23e1k
3.23e1k
true
```

To initialize ordinary currencies, use `Q.fromNumber(1000)`. For values beyond native number range, use `Q.new10(mantissa, decimalExponent)` or `Q.fromString("1e1000")`. Writing `1e1000` directly as a Luau number literal overflows before QNum receives it.

## Number representation

Every QNum buffer contains two IEEE 754 double-precision values:

| Offset | Size | Component |
| --- | ---: | --- |
| 0 | 8 bytes | Signed mantissa |
| 8 | 8 bytes | Binary exponent |

The represented value is `mantissa * 2^exponent`. Normalized finite nonzero values have an absolute mantissa in the interval [0.5, 1).

| Property | Specification |
| --- | --- |
| Payload | 16 bytes, excluding runtime object overhead |
| Mantissa | 53 bits of significand precision (approximately 15–16 decimal significant digits) |
| Exponent | f64 binary exponent |
| Theoretical upper range | Approximately 10^(5.41 × 10^307) |
| Input type | `number | buffer` for most arithmetic |
| Special values | Zero, NaN, positive infinity and negative infinity |

At exponents above 2^53, the stored exponent loses single-integer resolution. QNum is fixed-precision, so the theoretical range does not imply exact arithmetic or arbitrary precision across that range.

## Formatting

`Q.format(value, suffixType?, options?)` is the configurable display API.

```luau
local value = Q.fromString("1.234e1000")

print(Q.format(value, Q.SuffixTypes.Auto))
print(Q.format(value, Q.SuffixTypes.Comma))
print(Q.format(value, Q.SuffixTypes.Auto, {abbreviate = false}))
```

```text
1.23e1k
1.23e1,000
1.23e1,000
```

### Automatic formatting

Auto switches between comma-separated numbers, standard suffixes and scientific notation as values grow. By default it uses commas below one million, suffixes from one million and scientific notation beginning at decimal exponent 306 (as well as sufficiently small nonzero values).

| Input | Auto output |
| --- | --- |
| 999 | `999` |
| 1,000 | `1,000` |
| 100,000 | `100,000` |
| 999,999 | `999,999` |
| 1,000,000 | `1M` |
| 1,234,567 | `1.23M` |
| 1,000,000,000 | `1B` |
| 1,000,000,000,000 | `1T` |
| 1.234e1000 | `1.23e1k` |
| 1.23e1000000 | `1.23e1M` |
| -1.234e1000 | `-1.23e1k` |

Set Auto as the default for your project:

```luau
Q.DefaultSuffixType = Q.SuffixTypes.Auto
print(Q.format(1234567))
```

The library's initial default is `Scientific306`. `CommaSuffix` is an alias of `Auto`.

### Formatting modes

| Mode | ID | Behavior |
| --- | ---: | --- |
| Scientific | 0 | Always scientific notation |
| Scientific3 | 1 | Scientific from exponent 3 |
| Scientific36 | 2 | Scientific from exponent 36 |
| Scientific306 | 3 | Scientific from exponent 306 |
| Scientific3006 | 4 | Scientific by exponent 3006, with safety fallback at 3003 |
| Engineer | 5 | Always engineering notation |
| Engineer3 | 6 | Engineering from exponent 3 |
| Engineer36 | 7 | Engineering from exponent 36 |
| Engineer306 | 8 | Engineering from exponent 306 |
| Engineer3006 | 9 | Engineering by exponent 3006, with safety fallback at 3003 |
| Alphabet | 10 | Alphabetic suffixes |
| Standard | 11 | Standard short suffixes |
| Compact | 12 | Standard compact suffixes |
| ShortScale | 13 | Short-scale suffixes |
| LongScale | 14 | Six-exponent suffix grouping |
| Comma | 15 | Grouped digits and grouped scientific exponents |
| Logarithmic | 16 | Base-10 logarithmic display |
| Raw | 17 | Mantissa and binary exponent in p notation |
| BinaryScientific | 18 | Mantissa × 2^exponent |
| Auto / CommaSuffix | 19 | Commas, suffixes and scientific notation |

Threshold modes can also select scientific notation for very small numbers. Display values are rounded approximations.

### Formatting options

| Option | Type | Description |
| --- | --- | --- |
| `decimals` | number | Requested decimal places |
| `significant` | number | Significant-digit setting; overrides decimal places |
| `trim` | boolean | Remove trailing fractional zeros; enabled by default for Auto |
| `truncate` | boolean | Truncate digits instead of normal display rounding |
| `threshold` | number | Scientific-notation exponent threshold for applicable modes |
| `separator` | string | Scientific separator, such as `"E"` |
| `abbreviate` | boolean | Abbreviate large exponents; false selects commas |
| `suffixAt` | number | Auto suffix transition, an integer from 1,000 through 10^15 |

```luau
local value = Q.fromNumber(1234567)

print(Q.format(value, Q.SuffixTypes.Auto, {suffixAt = 1e9, decimals = 2, trim = true}))
```

Output: `1,234,567`.

Use `Q.tostring(value, kind?)` for legacy display behavior and `Q.scientific(value)` for scientific conversion. Display strings are intended for UI; use the serialization API for saving. The string parser supports decimal and scientific inputs, binary p notation, common suffixes (k/K, M, B, T, Qd, Qt, Sx, Sp, Oc, No), NaN and infinity, with a 4,096-byte input limit.

## Arithmetic and buffer reuse

QNum exposes three operation styles.

| Style | Example | Behavior |
| --- | --- | --- |
| Non-mutating | `Q.add(a, b)` | Returns a newly allocated result buffer |
| In-place | `Q.addeq(a, b)` | Mutates and returns the first buffer |
| Destination | `Q.addTo(out, a, b)` | Writes to and returns a reusable destination buffer |

```luau
local balance = Q.fromNumber(1000)
local reward = Q.fromNumber(250)
local preview = Q.fromNumber(0)

Q.addTo(preview, balance, reward)
Q.addeq(balance, reward)

print(Q.format(balance, Q.SuffixTypes.Auto))
```

For a snapshot of a mutable value, call `Q.clone(value)`. Assigning a buffer to another variable shares the same buffer object.

Use `Q.eq`, `Q.lt` and the other comparison functions to compare numerical values. Ordinary Lua buffer equality compares identity.

The following functions take a 16-byte destination as their first argument and return that same buffer. For arithmetic, the destination may alias either operand. For parsing, validation finishes before the destination changes.

| Destination API | Remaining arguments |
| --- | --- |
| `fromNumberTo`, `fromStringTo` | Native number or input string, respectively |
| `newTo`, `new10To` | Mantissa and binary or decimal exponent |
| `cloneTo`, `normalizeTo` | Source value |
| `geosumTo` | Base, ratio, start, exclusive end |
| `bulkCostTo` | Base, ratio, start, count |

## Packed batches

Each row contains the same 16 bytes as a scalar. Use contiguous storage for an inventory or upgrade table when all rows share an operation.

```luau
local Q = require(game.ReplicatedStorage.QuickNum)
local prices = buffer.create(32)
local rewards = buffer.create(32)
local scratch = buffer.create(16)

for i = 0, 1 do
    buffer.copy(prices, i * 16, Q.fromNumberTo(scratch, 100 * (i + 1)))
    buffer.copy(rewards, i * 16, Q.fromNumberTo(scratch, 25))
end

Q.addBatch(prices, prices, rewards)
print(Q.toNumber(Q.sumBatch(prices))) -- 350
```

- `addBatch`, `subBatch`, `mulBatch` and `divBatch` take `(out, left, right)`. The three buffers must have equal lengths divisible by 16. The output may alias either input.
- `compareBatch(out, left, right)` requires one signed byte per row in the output. Read it with `buffer.readi8`. Values are −1, 0, 1 and 2 for less, equal, greater and unordered.
- `sumBatch`, `productBatch`, `minBatch` and `maxBatch` take one packed buffer and return one new scalar buffer. Empty inputs yield 0, 1, positive infinity and negative infinity respectively. NaN propagates. Operations follow row order.
- Use canonical records. Arithmetic checks buffer lengths and assumes valid components. Validate external values with `Q.fromBuffer` or `Q.decode` before packing. A single packed row has the same length as a scalar.

## Simulator economics

QNum includes helpers for exponential upgrade prices, geometric series, growth rates and purchasing multiple upgrades.

```luau
local wallet = Q.fromNumber(70)
local basePrice = 10
local multiplier = 2
local owned = 0

local count = Q.buyMax(basePrice, multiplier, owned, wallet, 100)
local price = Q.bulkCost(basePrice, multiplier, owned, count)

if Q.gte(wallet, price) then
    Q.subeq(wallet, price)
    owned += count
end

print(count)
print(Q.toNumber(wallet))
```

Expected output:

```text
3
0
```

`geosum(base, ratio, start, last)` uses the half-open interval [start, last). `geosumR` returns a continuous exclusive end index. `bulkCost` accepts a purchase count. `buyMax` returns an integer count for an increasing or constant positive price curve. The search estimates a count, checks neighboring prices and falls back to binary search when necessary. Affordability follows the rounded `bulkCost` result. At high magnitudes multiple prices can round to one value.

## Serialization and leaderboards

### Persistent data

```luau
local balance = Q.fromString("1.25e1000")
local saved = Q.encode(balance)
local restored = Q.decode(saved)

print(Q.eq(balance, restored))
```

The general encoding is 22-character unpadded Base64 over the 16-byte buffer. Zero and one use the compact strings `"0"` and `"1"`. The decoder also accepts the padded variant. Normalized finite values retain their stored components during serialization. Invalid padding and malformed component pairs raise errors. Use `pcall` when loading untrusted records. Back up any hand-crafted records that previously relied on automatic repair.

For player saves, store the encoded string in a regular DataStore. Keep backups and validate compatibility with existing saved values before migrating.

### Leaderboard scores

```luau
local score = Q.lbencode(balance)
local approximateBalance = Q.lbdecode(score)
```

Leaderboard encoding produces integer scores within ±(2^53 − 1), reserving zero. The logarithmic mapping is lossy: nearby values can share a score and extreme values can saturate. Keep the full encoded value separately. Live OrderedDataStore behavior and legacy score migration should be validated in your experience.

## API reference

Most numerical inputs accept a native number or a QNum buffer. Constructors and operations return buffers unless specified otherwise.

### Construction and conversion

| Function | Description |
| --- | --- |
| `fromNumber(n)` | Convert a native number |
| `fromString(s)` | Parse a supported numerical string |
| `fromBuffer(b)` | Validate and clone a buffer |
| `new(m, e)` | Construct m × 2^e |
| `new10(m, e)` | Construct m × 10^e |
| `toNumber(x)` | Convert to native number; may overflow or underflow |
| `show(x)` | Return stored mantissa and binary exponent |
| `clone(x)` | Create an independent buffer |
| `normalize(x)` | Normalize numerical components |

### Arithmetic

The following operations provide matching `eq` (in-place) and `To` (destination) variants, e.g. `subeq(x, y)` and `subTo(out, x, y)`.

| Operations | Purpose |
| --- | --- |
| `add`, `sub`, `mul`, `div` | Basic arithmetic |
| `intdiv`, `mod` | Floor division and modulo |
| `pow`, `root`, `sqrt` | Powers and roots |
| `pow2`, `pow10`, `exp` | Exponentials |
| `log`, `log2`, `log10`, `ln` | Logarithms |
| `neg`, `abs`, `recip` | Negation, absolute value and reciprocal |

### Comparison, rounding and validation

| Functions | Purpose |
| --- | --- |
| `eq`, `neq`, `lt`, `lte`, `gt`, `gte` | Numerical comparisons |
| `compare`, `compareAbs` | Three-way ordering; NaN is unordered |
| `approxEq(x, y, tolerance?)` | Relative approximate equality |
| `min`, `max`, `clamp` | Value selection |
| `floor`, `ceil`, `round` | Rounding |
| `sign`, `isPositive`, `isNegative`, `isZero` | Sign and zero checks |
| `isNaN`, `isInf`, `isFinite` | Special value checks |
| `isInteger`, `isValid` | Integer and representation checks |
| `random(min, max)` | Random interpolation between bounds |

### Formatting and persistence

| Function | Return |
| --- | --- |
| `format(x, kind?, options?)` | Display string |
| `tostring(x, kind?)` | Legacy display string |
| `scientific(x)` | Scientific display string |
| `encode(buffer)` | Persistence string |
| `decode(string)` | QNum buffer |
| `lbencode(x)` | Quantized integer leaderboard score |
| `lbdecode(score)` | Approximate QNum buffer |

### Economy helpers

| Function | Purpose |
| --- | --- |
| `geosum(base, ratio, start, last)` | Geometric series sum |
| `geosumR(base, ratio, start, amount)` | Inverse geometric series |
| `bulkCost(base, ratio, start, count)` | Cost of a quantity of upgrades |
| `buyMax(base, ratio, start, budget, cap?)` | Maximum affordable capped quantity |
| `linear(base, step, n)` | Linear scaling |
| `cost(base, ratio, n)` / `exponential` | Exponential scaling |
| `percent(x, p)` | Percentage of a value |
| `growth(x, p, n)` | Repeated percentage growth |
| `diminishingReturns(x, k)` | x / (x + k) |
| `inverseDiminishingReturns(y, k)` | Inverse diminishing-returns calculation |

## Performance and limitations

For hot loops, favor the in-place and destination-buffer variants when mutation is appropriate. Reuse buffers, avoid unnecessary conversions and format for the UI only when a displayed value changes.

The module enables `--!strict`, `--!optimize 2` and `--!native`. Actual performance depends on the Roblox runtime, hardware, input distribution and garbage collection. See [paired CLI results](BENCHMARKS.md) for workload-specific latency, including slower cases. See [QA](QA_REPORT.md) for reproducible commands and scope.

Additional considerations:

- Arithmetic is approximate and uses fixed-width floating-point components. QNum canonicalizes either sign of zero to positive zero, including zero divisors.
- Extremely large exponents can lose precision, including low-order displayed digits.
- NaN, infinity and invalid domains require application-level handling where appropriate.
- Modulo supports gaps beyond 65,536. Very large gaps require more work than ordinary remainders.
- Format output is not intended to round-trip every display notation through the parser.
- For exact persistence, use the complete encoding rather than leaderboard scores or display strings.

## Contributing

Report reproducible bugs through [GitHub Issues](https://github.com/RobloxDev2027/QNum/issues). Include the input, expected result, actual result, module version and whether the issue occurs in Roblox Studio or a standalone Luau runtime. Performance reports should include benchmark methodology and hardware.

## Credits

QuickNum was originally created by **@Valkzius**. The QNum v2 development version retains the original attribution and is maintained in this repository.

No license file is currently present in this repository.
