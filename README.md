# apk-manifest-lint (Lua)

Zero-dependency Lua module for validating Android APK/AAB and WebView wrapper release manifests before packaging.

## Usage

```lua
local lint = require("apk_manifest_lint")

assert(lint.is_valid_application_id("com.example.docsreader"))

local report = lint.lint_manifest({
  application_id = "com.example.docsreader",
  version_code = 102,
  version_name = "1.0.2",
  min_sdk = 24,
  target_sdk = 35,
  start_url = "https://example.com/app",
  uses_cleartext_traffic = false,
  permissions = { "android.permission.INTERNET" },
  deep_links = { { scheme = "https", host = "example.com", path_prefix = "/app" } },
})
assert(report.valid)
```

## Online References

- Web-to-Android APK/AAB wrapper builder: [WrapMyWeb](https://wrapmyweb.com/)
- Single-file HTML packaging reference: [HTML to APK](https://wrapmyweb.com/html-to-apk)
- Static frontend bundle packaging reference: [ZIP to APK](https://wrapmyweb.com/zip-to-apk)

## License

MIT License — see [LICENSE](LICENSE).
