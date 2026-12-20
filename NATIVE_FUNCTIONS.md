# Native functions

| Name | Arguments | Result | Evidence |
| --- | --- | --- | --- |
| `isdefined` | One value | 1 for a defined value, 0 for undefined | Native integration fixture |
| `abs` | One integer or float | Absolute value, with an error for integer overflow | Native result and invalid-type tests |
| `sqrt` | One nonnegative number | Floating-point square root | Native result test |
| `println` | Values to display | Undefined | Tests capture formatted output; Godot emits to its output log |
| `isarray` | One value | 1 for an array, otherwise 0 | Native array fixture |
| `floor`, `ceil` | One number | Rounded float | Native rounding test |
| `distance`, `vectordot` | Two vectors | Distance or dot product | Native vector math test |
| `vectornormalize` | One vector | Unit vector, or zero for zero input | Native vector math test |
| `gettime` | None | Host simulation time in milliseconds | Native clock test |
| `randomint` | Positive exclusive upper bound | Random integer from zero to bound minus one | Native range test |
| `randomintrange` | Inclusive minimum and exclusive maximum | Random integer in range | Mod support test |
| `getdvar`, `getdvarint`, `getdvarfloat` | Setting name | VM-local string or numeric value | Mod support and Training Range tests |
| `setdvar` | Setting name and number or string | Undefined | Host/script setting round trip |
| `spawnstruct` | None | Record with named fields | Aliasing and cyclic heap test |
| `assert` | Condition | Undefined or script error | Mod support failure-path test |
| `isinarray`, `isstring` | Array and value, or one value | 0 or 1 | Mod support test |
| `vectorscale`, `distance2d`, `distancesquared` | Vector and scalar, or two vectors | Vector or float | Mod support test |

Implementations live in `native/runtime.cpp`. Calls to unresolved functions report the script path, source line and caller during linking. Implemented native calls that fail at runtime also report argument summaries and a frame stack. The standalone registry can accept a host C++ callback.

Names were cross-checked against published T6 modding references. The tests verify the local implementation. [BO2 function name list](https://github.com/jcsalinas20/GSC-Studio-BO2-Documentation/blob/main/Native%20Functions.cpp)
