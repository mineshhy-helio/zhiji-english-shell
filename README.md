# 智记英语 iOS 壳

原生 WKWebView 壳，加载 `https://zhijiyy.com/`（智记英语手机端 H5）。
架构与智学伴 App 相同（App 只是壳，功能全在网页，前端零改动），但以下全部为智记英语独立一套：

| 项 | 值 |
|---|---|
| Bundle ID | `com.ybdc.app` |
| App 名称 | 智记英语 |
| 加载地址 | `https://zhijiyy.com/`（带 `?_t=` 绕缓存） |
| UA 标识 | `ZhiJiEnglishApp/1 (iOS; WKWebView)` |
| 主题色 | `#FF6B5B` |
| 版本 | `1.1.0 (103)` |
| Apple Team | `4TA34XHZN5` |
| ASC API Key | `R4J45UQ4RC` / Issuer `27cbcc25-1100-4113-80bc-340446bfc451` |

## 原生层职责（仅此）
- 注入 UA 标识、加载首页并绕缓存
- 顶部加载进度条、安全区适配
- `target=_blank` / `window.open`：站内当前 WebView 打开，站外跳系统浏览器
- `tel:` / `mailto:` 跳系统
- JS alert/confirm 转原生弹窗

## 构建
`.github/workflows/ios-shell-ipa.yml`：GitHub Actions macOS runner + XcodeGen 生成工程 + 签名导出 IPA。
签名私钥与 ASC Secrets 见桌面 `智记英语-上架证书备份\ios\`。

> 桌面若存在 `zxb_ios.csr`，那是智学伴的旧签名请求文件，与本 App 无关，勿混用。
