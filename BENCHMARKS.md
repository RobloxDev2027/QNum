# QNum 2.1.0-rc.1 measurements

The largest gains in this run came from avoiding repeated geometric series calculations, reducing large exponent gaps and formatting common UI integers. For example, uncapped buyMax fell from 43.39 μs to 0.52 μs. Buffer multiplication was essentially unchanged. Native division, mixed equality, pow and some conversions measured slower. Several aspirational latency targets remain unmet.

## Paired scalar timings

[Reproduction and baseline](QA_REPORT.md#reproduction) · Linux x86-64 · AMD EPYC 9V74 virtual CPU · standalone Luau CLI `-O2 --codegen` · executable SHA-256 `672bf03aaff8a944d0f8a9fa68e131027ac3de97b1a6a29ce82fe22aab884562`.

The benchmark alternates execution order across 11 samples after warm-up. Each sample contains 16,384 calls, except Auto, Scientific and fromString (4,096), buyMax (512) and largeMod (32). Inputs cycle through 256 prepared values. The loop and callback overhead are included. Each timed batch contributes its last result to a checksum. The native VM, CPU scheduling and garbage collection can affect results. Small differences can be noise.

B denotes buffer and N denotes native number, in operand order. Unmarked basic binary operations use two buffers. Auto formats six-digit native integers. Scientific uses format mode 0. The lowercase scientific row uses the standalone converter. The parser sees short ordinary decimals. The purchase workload uses base prices 1–256, a 1.05 ratio, 10 owned, a budget of 1e15 and no explicit cap. The large remainder workload uses binary exponent 65,536 and divisor 3.

Times are nanoseconds per call. P95 is the nearest-rank 95th percentile of batch means, the maximum of 11 samples. SD is the population standard deviation of those means. Rates are millions of operations per second. Positive savings mean lower median latency.

| Operation | Old median | New median | Savings | Old P95 | New P95 | Old SD | New SD | Old M/s | New M/s |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Auto | 1520.99 | 215.21 | +85.9% | 1924.70 | 269.46 | 163.01 | 17.03 | 0.657465 | 4.646709 |
| Scientific | 552.00 | 452.05 | +18.1% | 576.85 | 498.59 | 13.30 | 13.70 | 1.811600 | 2.212129 |
| add | 126.38 | 113.54 | +10.2% | 143.58 | 125.19 | 7.37 | 6.40 | 7.912858 | 8.807456 |
| add BN | 130.33 | 109.65 | +15.9% | 154.97 | 130.47 | 10.63 | 8.06 | 7.672679 | 9.120016 |
| add NB | 113.75 | 103.18 | +9.3% | 121.52 | 113.11 | 4.61 | 5.35 | 8.791548 | 9.691337 |
| add NN | 104.52 | 81.25 | +22.3% | 116.17 | 98.34 | 6.36 | 6.73 | 9.567729 | 12.307979 |
| addTo | 161.45 | 98.43 | +39.0% | 165.96 | 109.67 | 1.72 | 4.07 | 6.193828 | 10.159889 |
| addeq | 94.44 | 77.99 | +17.4% | 95.26 | 83.52 | 0.39 | 1.71 | 10.588638 | 12.821737 |
| approxEq | 545.07 | 202.96 | +62.8% | 576.48 | 210.42 | 16.85 | 3.95 | 1.834620 | 4.927030 |
| bulkCost | 477.14 | 263.69 | +44.7% | 999.01 | 297.93 | 151.95 | 13.80 | 2.095806 | 3.792371 |
| buyMax | 43386.77 | 524.04 | +98.8% | 45288.70 | 756.92 | 692.07 | 67.80 | 0.023049 | 1.908262 |
| compare | 104.70 | 75.06 | +28.3% | 108.91 | 91.21 | 1.84 | 5.46 | 9.550802 | 13.322611 |
| compare BN | 94.51 | 68.35 | +27.7% | 114.85 | 71.80 | 8.33 | 1.42 | 10.580897 | 14.629525 |
| compare NB | 91.98 | 63.28 | +31.2% | 98.79 | 73.78 | 2.24 | 3.15 | 10.872147 | 15.801951 |
| compare NN | 71.65 | 28.59 | +60.1% | 83.14 | 37.90 | 4.08 | 2.98 | 13.956456 | 34.982908 |
| decode | 772.07 | 544.75 | +29.4% | 795.03 | 578.62 | 15.56 | 14.02 | 1.295213 | 1.835700 |
| div | 101.30 | 96.38 | +4.9% | 117.32 | 114.77 | 7.40 | 7.26 | 9.871925 | 10.375360 |
| div BN | 101.11 | 103.22 | -2.1% | 117.49 | 116.87 | 6.45 | 8.64 | 9.890071 | 9.687784 |
| div NB | 88.97 | 86.87 | +2.4% | 102.06 | 104.22 | 6.62 | 6.98 | 11.239801 | 11.511964 |
| div NN | 77.84 | 83.05 | -6.7% | 90.85 | 93.34 | 5.81 | 5.79 | 12.846901 | 12.041631 |
| divTo | 132.65 | 86.78 | +34.6% | 155.83 | 93.13 | 8.15 | 2.29 | 7.538919 | 11.523956 |
| diveq | 66.30 | 66.47 | -0.3% | 69.47 | 86.12 | 1.52 | 6.58 | 15.082431 | 15.044291 |
| encode | 760.71 | 249.03 | +67.3% | 834.44 | 297.12 | 24.92 | 17.06 | 1.314561 | 4.015551 |
| eq | 67.17 | 69.21 | -3.0% | 74.56 | 76.32 | 3.07 | 3.38 | 14.888617 | 14.448252 |
| eq BN | 54.81 | 58.15 | -6.1% | 59.29 | 103.66 | 1.55 | 13.16 | 18.244623 | 17.198341 |
| eq NB | 50.12 | 52.51 | -4.8% | 73.53 | 56.74 | 6.72 | 1.28 | 19.953137 | 19.045338 |
| eq NN | 38.86 | 30.54 | +21.4% | 53.93 | 58.55 | 5.72 | 11.01 | 25.732603 | 32.745013 |
| fromNumber | 74.16 | 67.88 | +8.5% | 87.76 | 87.99 | 7.56 | 8.59 | 13.484463 | 14.732144 |
| fromString | 1683.31 | 320.93 | +80.9% | 1877.13 | 369.33 | 81.76 | 17.87 | 0.594068 | 3.115931 |
| geosumR | 1093.75 | 419.32 | +61.7% | 1166.98 | 472.72 | 45.47 | 24.42 | 0.914289 | 2.384811 |
| gt | 74.56 | 74.59 | -0.0% | 87.53 | 85.41 | 3.75 | 3.95 | 13.411293 | 13.405795 |
| largeMod | 436241.38 | 6554.38 | +98.5% | 448031.94 | 7622.22 | 5924.88 | 348.68 | 0.002292 | 0.152570 |
| lbencode | 78.85 | 78.42 | +0.5% | 142.21 | 88.39 | 18.45 | 3.94 | 12.682469 | 12.751276 |
| log10 | 106.16 | 104.67 | +1.4% | 122.84 | 111.12 | 6.75 | 5.37 | 9.419643 | 9.554205 |
| lt | 74.12 | 74.71 | -0.8% | 77.94 | 96.18 | 1.19 | 6.37 | 13.491247 | 13.384954 |
| mod | 274.45 | 174.59 | +36.4% | 303.35 | 199.49 | 15.17 | 10.16 | 3.643664 | 5.727846 |
| mul | 102.80 | 102.96 | -0.2% | 112.36 | 111.99 | 6.06 | 5.43 | 9.727183 | 9.712110 |
| mul BN | 100.12 | 93.47 | +6.6% | 163.08 | 293.45 | 20.95 | 57.46 | 9.987583 | 10.698672 |
| mul NB | 87.36 | 92.16 | -5.5% | 104.31 | 122.86 | 8.30 | 11.32 | 11.446401 | 10.850949 |
| mul NN | 77.37 | 74.92 | +3.2% | 91.56 | 88.27 | 5.71 | 5.95 | 12.924336 | 13.346834 |
| mulTo | 136.89 | 87.18 | +36.3% | 168.32 | 92.50 | 9.62 | 2.55 | 7.304965 | 11.470466 |
| muleq | 67.01 | 67.30 | -0.4% | 77.33 | 87.80 | 3.52 | 6.13 | 14.922559 | 14.858722 |
| new | 86.52 | 72.23 | +16.5% | 106.94 | 86.56 | 8.88 | 7.23 | 11.558394 | 13.844608 |
| new10 | 96.48 | 99.06 | -2.7% | 113.34 | 105.82 | 7.39 | 5.09 | 10.365363 | 10.094811 |
| normalize | 128.89 | 118.61 | +8.0% | 136.84 | 128.40 | 5.70 | 6.24 | 7.758810 | 8.431301 |
| pow | 164.26 | 172.77 | -5.2% | 178.00 | 191.97 | 5.43 | 8.66 | 6.087918 | 5.787931 |
| powTo | 183.23 | 160.86 | +12.2% | 188.37 | 171.00 | 3.74 | 4.23 | 5.457529 | 6.216447 |
| poweq | 108.16 | 73.83 | +31.7% | 154.94 | 80.92 | 17.69 | 3.23 | 9.245361 | 13.545309 |
| scientific | 226.84 | 221.79 | +2.2% | 245.51 | 231.84 | 9.31 | 4.08 | 4.408297 | 4.508858 |
| sqrt | 97.55 | 85.55 | +12.3% | 120.41 | 93.74 | 9.36 | 5.44 | 10.251373 | 11.688464 |
| sub | 124.84 | 116.61 | +6.6% | 142.82 | 134.75 | 7.86 | 8.59 | 8.010459 | 8.575240 |
| sub BN | 129.28 | 118.12 | +8.6% | 136.96 | 138.10 | 6.16 | 9.96 | 7.734964 | 8.465989 |
| sub NB | 116.47 | 115.46 | +0.9% | 131.62 | 140.93 | 6.97 | 10.64 | 8.586269 | 8.661368 |
| sub NN | 113.27 | 84.88 | +25.1% | 130.25 | 96.81 | 8.16 | 6.03 | 8.828323 | 11.780804 |
| subTo | 171.25 | 99.40 | +42.0% | 181.37 | 245.96 | 4.50 | 42.02 | 5.839539 | 10.060489 |
| subeq | 94.95 | 79.01 | +16.8% | 99.70 | 90.76 | 2.68 | 3.96 | 10.532257 | 12.656478 |
| toNumber | 45.22 | 47.01 | -4.0% | 52.67 | 58.97 | 2.75 | 3.87 | 22.113765 | 21.270491 |

## Representation experiment

The memory runner holds 100,000 entries per variant. Heap deltas after collection include the array slot in the total. The object column subtracts the preallocated array. Build and read-plus-sum timings are a single exploratory pass, in ns/value. The smaller layouts are storage prototypes for integers 1 through 100,000. They do not implement full QNum arithmetic or persistence.

| Prototype | Total B/value | Extra B/value | Build | Read and sum |
| --- | ---: | ---: | ---: | ---: |
| f64 | 32.00 | 16.01 | 42.25 | 16.20 |
| f64+i16 | 34.00 | 17.99 | 59.03 | 17.32 |
| f64+i32 | 36.00 | 20.00 | 45.67 | 17.05 |
| QNum | 40.00 | 23.99 | 50.86 | 35.71 |
| native | 16.01 | 0.00 | 11.67 | 11.01 |
| hybrid | 18.40 | 2.40 | 25.71 | 14.71 |

A single buffered f64 and a native scalar have native double range. The 10- and 12-byte pairs retain f64 mantissas but restrict binary exponents to signed 16- and 32-bit integers. The hybrid sample holds 90% native values and 10% QNum buffers. A native return cannot be mutated in place. No compact prototype is a drop-in replacement for the existing save layout. The module keeps the 16-byte payload with two f64s. Contiguous batches remove the separate object and slot for each value.

### Allocation pressure

The following 100,000-call probes sample heap size every 100 calls. Positive growth sums observed increases only. Drops are sample intervals with net decreases. Collections can run between samples, so these are proxies. The last column counts result buffers from code inspection. The CLI does not expose exact allocator events or GC pause times.

| Function | Observed positive B/op | Drops | Retained B/op | New result buffers/op |
| --- | ---: | ---: | ---: | ---: |
| add | 21.637 | 99 | 0.000 | 1 |
| addeq | 0.000 | 0 | 0.000 | 0 |
| addTo | 0.000 | 0 | 0.000 | 0 |
| buyMax | 0.010 | 0 | 0.010 | 0 |
| bulkCostTo | 0.010 | 0 | 0.000 | 0 |

## Packed throughput

Seven samples per operation. Each cell shows median / P95 nanoseconds per element. Multiply the time by the row count for batch latency. The scalar comparison copies rows to reusable buffers, calls addTo and copies back. The packed path reads contiguous rows directly. Inputs cycle through integers 1–1,024 and a second column of ones. Multiplication and division here use identity operands. Packed operations expect validated data.

| Operation | 1,000 | 10,000 | 100,000 | 1,000,000 |
| --- | ---: | ---: | ---: | ---: |
| scalar | 159.09 / 177.84 | 160.02 / 161.86 | 161.30 / 205.77 | 168.31 / 180.49 |
| add | 48.34 / 67.55 | 49.93 / 63.81 | 49.36 / 73.56 | 51.23 / 54.10 |
| sub | 50.72 / 51.32 | 52.93 / 63.58 | 52.04 / 54.14 | 54.04 / 56.30 |
| mul | 13.27 / 13.69 | 13.01 / 17.74 | 13.32 / 13.49 | 13.76 / 14.10 |
| div | 13.25 / 13.57 | 14.06 / 20.39 | 13.53 / 13.69 | 13.87 / 14.00 |
| compare | 21.81 / 36.02 | 26.24 / 34.16 | 22.32 / 23.18 | 22.85 / 23.62 |
| sum | 50.14 / 53.71 | 56.88 / 65.72 | 51.39 / 54.27 | 52.10 / 53.80 |
| product | 16.36 / 16.99 | 16.29 / 20.11 | 16.62 / 16.83 | 16.92 / 17.20 |
| min | 32.48 / 32.96 | 33.88 / 34.56 | 33.06 / 35.63 | 33.70 / 34.32 |
| max | 21.99 / 22.88 | 30.87 / 39.63 | 32.37 / 32.51 | 33.71 / 34.36 |

At one million rows the three scalar arrays and signed comparison bytes used about 47,851 KiB. Addition took 51.23 ms per million rows versus 168.31 ms for the copy-based loop. Chunk large batches if a frame budget is shorter than the measured work.

## Economy stress test

The accelerated test ran 100 player states for 100,000 simulated ticks. It executed 100 million balance updates, 10 million upgrade-price calculations, one million purchase decisions and 2.5 million each of UI formatting and leaderboard encoding. Each purchase checked the current and next prices or the cap. The total was 11,917,800 purchased upgrades.

Timed work totaled 15.82 seconds using os.clock, excluding checkpoint collections. Peak sampled heap growth was 2,493 KiB. Post-collection growth was 10 KiB at tick 10,000 and 9 KiB at tick 100,000. This covers a single process with synthetic data. It does not measure live Roblox frame time or network overhead.
