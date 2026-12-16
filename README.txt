# RTL8851BU 云编译包

## 用途
为 R3P（OpenWrt 25.12.2 / 内核 6.12.74 / mipsel_24kc）编译 RTL8851BU USB WiFi 驱动。

## 使用步骤
1. 在 GitHub 新建一个空仓库（例如 r3p-driver-build），设为 Public
2. 把本目录所有文件（含隐藏的 .github 目录）上传到仓库
   - 用 GitHub 网页上传，或：
     cd E:\cloud-build
     git init && git add . && git commit -m init
     git remote add origin https://github.com/<你的用户名>/r3p-8851bu-build.git
     git push -u origin main
3. 推送后 Actions 自动触发（或手动在 Actions 页点 Run workflow）
   - 需要 GitHub 账号与 Personal Access Token（repo 权限）用于推送
4. 编译完成后，在 Actions 运行记录的 Artifacts 下载 `rtl8851bu.ko`
5. 把 .ko 传到 R3P 的 /lib/modules/6.12.74/ 并 insmod

## 说明
- workflow 在 Ubuntu 24.04 真 Linux 环境运行 SDK，无本地 ELF 兼容问题
- 内核版本 6.12.74 与 R3P 精确匹配，vermagic 一致
- 驱动源码：grizzlyfred/rtl8851bu（Realtek 官方 out-of-tree，支持 MIPS）
