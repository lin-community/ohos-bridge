# ohos-bridge

English | [简体中文](README.zh-CN.md)

Pure-Lin OpenHarmony (ArkTS / Node-API) native bridge code generator with `std.gen` (`phase = "sem"`) integration.

**100% `[pure]` Lin** — zero external dependencies, zero `std.ffi` / `@Extern` / `@Link` in library source.

---

## Features

- **Typed `BridgeModel` Extraction**: Parses `@Export` functions, `@ReprC` structs, and optional `@OhosExport` / `@OhosSkip` / `@OhosString` / `@OhosBytes` annotations from a `std.gen` semantic `Snapshot` with strict FFI-safety validation and source-mapped `GenDiagnostic` errors.
- **Layer 1 — C/C++ Node-API (NAPI) Glue (`<module>_napi.c`)**:
  - `#include "napi/native_api.h"` with `extern "C"` Lin symbol declarations and `@ReprC` struct typedefs
  - Argument count & runtime type checks (`napi_get_cb_info`, `napi_typeof`, `napi_is_arraybuffer`, `napi_is_typedarray`, `napi_throw_error`)
  - Marshaling for `Bool`, `I8..I64`, `U8..U64`, `F32`/`F64`, UTF-8 C strings (`*CChar` / `@OhosString`), byte buffers (`(*U8, USize)` -> `ArrayBuffer | Uint8Array` via both `napi_get_arraybuffer_info` and `napi_get_typedarray_info`), opaque `*CVoid` handles, and `@ReprC` structs (`napi_get_named_property` / `napi_create_object` / `napi_set_named_property`)
  - Optional `i64AsBigInt` mode (`napi_get_value_bigint_int64` / `napi_create_bigint_int64`)
  - `napi_property_descriptor` table, `napi_define_properties`, and both `NAPI_MODULE` and OpenHarmony `__attribute__((constructor))` + `napi_module_register`
  - **Async Promise & ThreadSafeFunction callbacks (`@OhosExport(async = true)` / `@OhosCallback`)**: emits `napi_create_promise` / `napi_create_async_work` / `napi_delete_async_work` for async jobs, and `napi_create_threadsafe_function` / `napi_call_threadsafe_function` / `napi_release_threadsafe_function` for event listeners (with fail-closed validation on invalid event identifiers and non-`Unit` callback returns).
- **Layer 2 — ArkTS Bindings (`index.d.ts`, `<Module>.ets`, `oh-package.json5`)**:
  - `index.d.ts` TypeScript declarations for `lib<module>.so`
  - Idiomatic ArkTS wrapper (`<Module>.ets`) with `import native from 'lib<module>.so'`, exported interfaces, typed wrapper functions, `Promise<T>` async methods, and `on_<event>(cb): () => void` unsubscribe callbacks
  - Native types `oh-package.json5`
- **Layer 3 — OpenHarmony HAR Starter Templates (`templates/ohos/`)**:
  - `CMakeLists.txt` linking Lin-compiled `arm64-v8a`, `riscv64`, and `loongarch64` `.so` or `.a` libraries
  - `oh-package.json5` & `build-profile.json5` (Stage model HAR)
  - `build-ohos.sh` zero-NDK cross-compile script for `aarch64-ohos`, `riscv64-ohos`, and `loongarch64-ohos`

---

## Installation

Requires Lin `>= 0.22.0`. Add `ohos-bridge` to your `lin.toml`:

```toml
[dependencies]
"lin-community/ohos-bridge" = "0.1.7"
```

---

## Quick Start with `std.gen`

### 1. Annotate your Lin `@Export` library

```lin
import ohos_bridge

@ReprC
@OhosExport(doc: "2D coordinate point.")
pub struct Vec2 {
    pub x: F64
    pub y: F64
}

@Export("lin_add")
@NoGC
pub fun Add(a: I32, b: I32) -> I32 {
    a + b
}

@Export("lin_checksum")
@NoGC
pub fun Checksum(data: *U8, len: USize) -> I64 {
    // Automatically collapsed to `(data: ArrayBuffer | Uint8Array): number` in ArkTS!
    len as I64
}
```

### 2. Wire the `std.gen` generator in `lin.toml`

Create `tools/ohos_gen.lin`:

```lin
import ohos_bridge

pub fun Main() -> I64 {
    ohos_bridge.RunCliWithOptions(ohos_bridge.Options{
        moduleName: "my_native"
        harLayout: true
        emitTemplates: true
    })
}
```

Register it in `lin.toml`:

```toml
[[generators]]
name = "ohos-bridge"
phase = "sem"
entry = "tools/ohos_gen.lin"
output = "ohos-har"
```

Or use `ohos_bridge.RunCli()` / `ohos_bridge.RunGenerator()` with CLI flags or `LIN_OHOS_*` environment variables:

```bash
LIN_OHOS_MODULE=my_native LIN_OHOS_HAR_LAYOUT=true lin check
```

### 3. Cross-compile for OpenHarmony with zero OHOS NDK

Lin compiles natively to all three OpenHarmony ELF64 targets without needing the OpenHarmony NDK to produce the Lin library:

```bash
# Shared libraries (.so)
lin build src --target aarch64-ohos     --shared -o libs/arm64-v8a/libmy_native_lin.so
lin build src --target riscv64-ohos     --shared -o libs/riscv64/libmy_native_lin.so
lin build src --target loongarch64-ohos --shared -o libs/loongarch64/libmy_native_lin.so

# Or static archives (.a)
lin build src --target aarch64-ohos     --static -o libs/arm64-v8a/libmy_native_lin.a
```

Or use the included starter script `templates/ohos/build-ohos.sh`:

```bash
LIN_ENTRY=src LIB_NAME=my_native_lin ./templates/ohos/build-ohos.sh --shared
```

---

## Type Mapping

| Lin `@Export` Type | C ABI (`<module>_napi.c`) | ArkTS (`index.d.ts` / `.ets`) | Node-API Marshaling |
|---|---|---|---|
| `Unit` / `Void` | `void` | `void` | `napi_get_undefined` |
| `Bool` | `bool` | `boolean` | `napi_get_value_bool` / `napi_get_boolean` |
| `I8` / `I16` / `I32` | `int8_t` / `int16_t` / `int32_t` | `number` | `napi_get_value_int32` / `napi_create_int32` |
| `U8` / `U16` / `U32` | `uint8_t` / `uint16_t` / `uint32_t` | `number` | `napi_get_value_uint32` / `napi_create_uint32` |
| `I64` / `U64` | `int64_t` / `uint64_t` | `number` (`bigint` if `i64AsBigInt`) | `napi_get_value_int64` / `napi_create_int64` (`*_bigint_*`) |
| `F32` / `F64` | `float` / `double` | `number` | `napi_get_value_double` / `napi_create_double` |
| `*CChar` / `@OhosString` | `const char *` | `string` | `napi_get_value_string_utf8` / `napi_create_string_utf8` |
| `(*U8, len: USize/I64/I32)` | `(const uint8_t *, size_t)` | `ArrayBuffer \| Uint8Array` | `napi_get_arraybuffer_info` & `napi_get_typedarray_info` |
| `*CVoid` / opaque `*T` | `void *` | `bigint` | `napi_get_value_bigint_uint64` / `napi_create_bigint_uint64` (`uintptr_t` handle) |
| `@ReprC struct S` | `S` | `interface S` | `napi_get_named_property` / `napi_create_object` + `napi_set_named_property` |

Non-FFI-safe Lin GC types (`String`, `List[T]`, `Map[K, V]`, `Result[T, E]`, `?T`, `^T`, closures, generics) are rejected with source-mapped `GenDiagnostic` errors.

---

## License

Apache-2.0 — see [LICENSE](LICENSE).
