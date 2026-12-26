# Apple 根憑證

`app/receipts/apple.py` 用這三張根憑證驗證 App Store 簽章資料（JWS 的 x5c 憑證鏈）。
`tests/test_receipt_verifiers.py` 會比對檔案的 SHA-256 與下表一致，檔案被換掉時測試會失敗。

| 檔案 | 憑證名稱 | 下載網址 | SHA-256 |
|---|---|---|---|
| `AppleRootCA-G3.cer` | Apple Root CA - G3 | https://www.apple.com/certificateauthority/AppleRootCA-G3.cer | `63343abfb89a6a03ebb57e9b3f5fa7be7c4f5c756f3017b3a8c488c3653e9179` |
| `AppleRootCA-G2.cer` | Apple Root CA - G2 | https://www.apple.com/certificateauthority/AppleRootCA-G2.cer | `c2b9b042dd57830e7d117dac55ac8ae19407d38e41d88f3215bc3a890444a050` |
| `AppleIncRootCertificate.cer` | Apple Root CA | https://www.apple.com/appleca/AppleIncRootCertificate.cer | `b0b1730ecbc7ff4505142c49f1295e6eda6bcaed7e2c68c5be91b5a11001f024` |

- 來源頁面：https://www.apple.com/certificateauthority/（2026-12-26 下載）。
  `AppleIncRootCertificate.cer` 在該頁的連結指向 `/appleca/`，不在 `/certificateauthority/` 底下。
- Apple 網頁本身沒有列出 SHA-256 數值，所以上表的值另外與 macOS 系統根憑證庫
  （`/System/Library/Keychains/SystemRootCertificates.keychain`，`security find-certificate -Z`）
  比對過，三張都一致。
- 要更新時：重新下載、用 `shasum -a 256` 與系統根憑證庫比對，再同時更新本表與測試。
