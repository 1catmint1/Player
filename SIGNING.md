# 本地签名

仓库只保留不含签名凭据的 `build-profile.json5`，SDK 和构建目标不变。需要在设备上运行时，在 DevEco Studio 为本机配置签名；将证书、签名描述文件和密钥库保存在仓库外。若 DevEco 在本地写入 `sign-config.json5`，该文件已被 Git 忽略。若旧版 DevEco 直接修改 `build-profile.json5`，提交前请检查暂存区，不要暂存其中的本地签名修改。
