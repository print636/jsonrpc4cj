# jsonrpc4cj (print636 fork)

Fork of [BubblePtr/jsonrpc4cj](https://github.com/BubblePtr/jsonrpc4cj) with Windows `bin-dependencies` using the `CANGJIE_STDX_PATH` environment variable instead of a machine-local path.

Maintained by [@print636](https://github.com/print636) for [toml_lsp4cj](https://github.com/print636/toml_lsp4cj). Upstream license: MIT (see original README).

## Build

Set `CANGJIE_STDX_PATH` to your stdx **static/stdx** (or **dynamic/stdx**) root, then:

```powershell
cjpm build
cjpm test
```
