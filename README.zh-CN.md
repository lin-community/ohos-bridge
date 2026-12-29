# ohos-bridge

[English](README.md) | 简体中文

纯 Lin 实现的 OpenHarmony（ArkTS / Node-API）原生桥接代码生成器，集成 `std.gen`（`phase = "sem"`）。

**100% `[pure]` Lin** — 零外部依赖，库源码中零 `std.ffi` / `@Extern` / `@Link`。

---

## 功能特性

- **强类型 `BridgeModel` 提取**：从 `std.gen` 语义 `Snapshot` 中解析 `@Export` 函数、`@ReprC` 结构体以及可选的 `@OhosExport` / `@OhosSkip` / `@OhosString` / `@OhosBytes` 注解，进行严格的 FFI 安全性校验并输出带源码位置映射的 `GenDiagnostic` 错误。
- **第 1 层 — C/C++ Node-API（NAPI）胶水代码（`<module>_napi.c`）**：
  - `#include "napi/native_api.h"`，包含 `extern "C"` Lin 符号声明与 `@ReprC` 结构体 typedef
  - 参数个数与运行时类型检查（`napi_get_cb_info`、`napi_typeof`、`napi_is_arraybuffer`、`napi_is_typedarray`、`napi_throw_error`）
  - 类型封送：支持 `Bool`、`I8..I64`、`U8..U64`、`F32`/`F64`、UTF-8 C 字符串（`*CChar` / `@OhosString`）、字节缓冲区（`(*U8, USize)` -> `ArrayBuffer | Uint8Array`，同时支持 `napi_get_arraybuffer_info` 与 `napi_get_typedarray_info`）、不透明 `*CVoid` 句柄以及 `@ReprC` 结构体（`napi_get_named_property` / `napi_create_object` / `napi_set_named_property`）
  - 可选 `i64AsBigInt` 模式（`napi_get_value_bigint_int64` / `napi_create_bigint_int64`）
  - 生成 `napi_property_descriptor` 表、`napi_define_properties`，同时兼容 `NAPI_MODULE` 与 OpenHarmony `__attribute__((constructor))` + `napi_module_register`
  - **异步 Promise 与 ThreadSafeFunction 回调（`@OhosExport(async = true)` / `@OhosCallback`）**：异步任务生成 `napi_create_promise` / `napi_create_async_work` / `napi_delete_async_work`；事件监听生成 `napi_create_threadsafe_function` / `napi_call_threadsafe_function` / `napi_release_threadsafe_function`（对非法事件名与非 `Unit` 返回值 fail-closed 拦截）。
- **第 2 层 — ArkTS 绑定（`index.d.ts`、`<Module>.ets`、`oh-package.json5`）**：
  - 为 `lib<module>.so` 生成 `index.d.ts` TypeScript 声明
  - 符合习惯的 ArkTS 封装（`<Module>.ets`），包含 `import native from 'lib<module>.so'`、导出接口、强类型包装函数、`Promise<T>` 异步方法与 `on_<event>(cb): () => void` 取消订阅回调
  - 原生类型声明文件 `oh-package.json5`
- **第 3 层 — OpenHarmony HAR 启动模板（`templates/ohos/`）**：
  - `CMakeLists.txt`，用于链接 Lin 编译生成的 `arm64-v8a`、`riscv64` 与 `loongarch64` `.so` 或 `.a` 库
  - `oh-package.json5` 与 `build-profile.json5`（Stage 模型 HAR）
  - `build-ohos.sh`，面向 `aarch64-ohos`、`riscv64-ohos` 与 `loongarch64-ohos` 的零 NDK 交叉编译脚本

---

## 安装

需要 Lin `>= 0.22.0`。将 `ohos-bridge` 添加到 `lin.toml`：

```toml
[dependencies]
"lin-community/ohos-bridge" = "0.1.7"
```

---

## 配合 `std.gen` 快速开始

### 1. 标注你的 Lin `@Export` 库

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
    // 在 ArkTS 中自动折叠为 `(data: ArrayBuffer | Uint8Array): number`！
    len as I64
}
```

### 2. 在 `lin.toml` 中接入 `std.gen` 生成器

创建 `tools/ohos_gen.lin`：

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

在 `lin.toml` 中注册：

```toml
[[generators]]
name = "ohos-bridge"
phase = "sem"
entry = "tools/ohos_gen.lin"
output = "ohos-har"
```

也可以通过 CLI 参数或 `LIN_OHOS_*` 环境变量调用 `ohos_bridge.RunCli()` / `ohos_bridge.RunGenerator()`：

```bash
LIN_OHOS_MODULE=my_native LIN_OHOS_HAR_LAYOUT=true lin check
```

### 3. 零 OHOS NDK 交叉编译至 OpenHarmony

Lin 可直接原生编译为全部三个 OpenHarmony ELF64 目标，无需 OpenHarmony NDK 即可产物 Lin 库：

```bash
# 动态库（.so）
lin build src --target aarch64-ohos     --shared -o libs/arm64-v8a/libmy_native_lin.so
lin build src --target riscv64-ohos     --shared -o libs/riscv64/libmy_native_lin.so
lin build src --target loongarch64-ohos --shared -o libs/loongarch64/libmy_native_lin.so

# 或静态归档（.a）
lin build src --target aarch64-ohos     --static -o libs/arm64-v8a/libmy_native_lin.a
```

也可以使用内置启动脚本 `templates/ohos/build-ohos.sh`：

```bash
LIN_ENTRY=src LIB_NAME=my_native_lin ./templates/ohos/build-ohos.sh --shared
```

---

## 类型映射

| Lin `@Export` 类型 | C ABI（`<module>_napi.c`） | ArkTS（`index.d.ts` / `.ets`） | Node-API 封送 |
|---|---|---|---|
| `Unit` / `Void` | `void` | `void` | `napi_get_undefined` |
| `Bool` | `bool` | `boolean` | `napi_get_value_bool` / `napi_get_boolean` |
| `I8` / `I16` / `I32` | `int8_t` / `int16_t` / `int32_t` | `number` | `napi_get_value_int32` / `napi_create_int32` |
| `U8` / `U16` / `U32` | `uint8_t` / `uint16_t` / `uint32_t` | `number` | `napi_get_value_uint32` / `napi_create_uint32` |
| `I64` / `U64` | `int64_t` / `uint64_t` | `number`（若启用 `i64AsBigInt` 则为 `bigint`） | `napi_get_value_int64` / `napi_create_int64`（`*_bigint_*`） |
| `F32` / `F64` | `float` / `double` | `number` | `napi_get_value_double` / `napi_create_double` |
| `*CChar` / `@OhosString` | `const char *` | `string` | `napi_get_value_string_utf8` / `napi_create_string_utf8` |
| `(*U8, len: USize/I64/I32)` | `(const uint8_t *, size_t)` | `ArrayBuffer \| Uint8Array` | `napi_get_arraybuffer_info` 与 `napi_get_typedarray_info` |
| `*CVoid` / 不透明 `*T` | `void *` | `bigint` | `napi_get_value_bigint_uint64` / `napi_create_bigint_uint64`（`uintptr_t` 句柄） |
| `@ReprC struct S` | `S` | `interface S` | `napi_get_named_property` / `napi_create_object` + `napi_set_named_property` |

非 FFI 安全的 Lin GC 类型（`String`、`List[T]`、`Map[K, V]`、`Result[T, E]`、`?T`、`^T`、闭包、泛型）会以带源码位置映射的 `GenDiagnostic` 错误拒绝。

---

## 许可证

Apache-2.0 — 详见 [LICENSE](LICENSE)。
