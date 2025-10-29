# GitHub 部署指南

项目已经完成并创建了本地 Git 仓库。按照以下步骤将代码推送到 GitHub。

## 步骤 1: 在 GitHub 创建新仓库

1. 访问 https://github.com/new
2. 填写仓库信息：
   - **Repository name**: `governance-bank`
   - **Description**: `基于 Token 投票的 DAO 治理系统 - Foundry 实现`
   - **Visibility**: Public（推荐）或 Private
   - ⚠️ **不要**勾选 "Initialize with README"（我们已有 README）
   - ⚠️ **不要**添加 .gitignore 或 license（已经包含在项目中）

3. 点击 "Create repository"

## 步骤 2: 推送代码到 GitHub

复制 GitHub 给你的仓库 URL（形如 `git@github.com:YOUR_USERNAME/governance-bank.git`），然后执行：

```bash
# 进入项目目录
cd /Users/xiadawei/codeSpace/decert/governance-bank

# 添加远程仓库（替换 YOUR_USERNAME 为你的 GitHub 用户名）
git remote add origin git@github.com:YOUR_USERNAME/governance-bank.git

# 推送代码
git push -u origin main
```

### 如果使用 HTTPS（不是 SSH）

```bash
# 使用 HTTPS URL
git remote add origin https://github.com/YOUR_USERNAME/governance-bank.git

# 推送代码（会要求输入 GitHub 用户名和 Personal Access Token）
git push -u origin main
```

## 步骤 3: 验证推送

访问你的 GitHub 仓库页面，应该能看到：
- ✅ 所有源代码文件
- ✅ README.md 在首页显示
- ✅ 81 个文件
- ✅ 最近的提交记录

## 步骤 4: 设置仓库描述和标签（可选）

在 GitHub 仓库页面：

1. 点击 ⚙️ Settings
2. 在 "About" 部分添加：
   - **Description**: `基于 Token 投票的 DAO 治理系统，使用 Foundry 开发`
   - **Topics**: `dao`, `governance`, `token-voting`, `foundry`, `solidity`, `smart-contracts`, `ethereum`, `defi`
   - **Website**: 如果有演示站点的话

## 项目结构预览

推送后，GitHub 上的项目结构如下：

```
governance-bank/
├── 📄 README.md              # 项目主文档
├── 📄 QUICKSTART.md          # 快速入门指南
├── 📄 ARCHITECTURE.md        # 架构设计文档
├── 📄 PROJECT_SUMMARY.md     # 项目总结
├── 📄 GITHUB_SETUP.md        # 本文件
├── 📄 LICENSE                # MIT 许可证
├── 📄 .gitignore             # Git 忽略配置
├── 📄 foundry.toml           # Foundry 配置
│
├── 📁 src/                   # 源代码
│   ├── GovernanceToken.sol   # 治理代币合约
│   ├── Bank.sol              # 资金管理合约
│   └── Governor.sol          # 治理合约
│
├── 📁 test/                  # 测试文件
│   └── GovernanceSystem.t.sol # 完整测试套件
│
├── 📁 script/                # 部署脚本
│   ├── Deploy.s.sol          # 部署脚本
│   └── Interact.s.sol        # 交互脚本
│
└── 📁 lib/                   # 依赖库
    └── forge-std/            # Foundry 标准库
```

## GitHub README 徽章（可选）

在 README.md 顶部添加徽章，让项目看起来更专业：

```markdown
[![Solidity](https://img.shields.io/badge/Solidity-0.8.20-blue)](https://soliditylang.org/)
[![Foundry](https://img.shields.io/badge/Built%20with-Foundry-FFDB1C.svg)](https://book.getfoundry.sh/)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](https://opensource.org/licenses/MIT)
[![Tests](https://img.shields.io/badge/tests-19%20passed-success)]()
```

## 设置 GitHub Actions CI（可选）

创建 `.github/workflows/ci.yml` 自动运行测试：

```yaml
name: CI

on:
  push:
    branches: [ main ]
  pull_request:
    branches: [ main ]

jobs:
  test:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v3
        with:
          submodules: recursive
      
      - name: Install Foundry
        uses: foundry-rs/foundry-toolchain@v1
      
      - name: Run tests
        run: forge test -vvv
      
      - name: Run coverage
        run: forge coverage
```

## 后续步骤

### 1. 添加更多文档
- [ ] 添加贡献指南 (CONTRIBUTING.md)
- [ ] 添加安全政策 (SECURITY.md)
- [ ] 添加变更日志 (CHANGELOG.md)

### 2. 配置 GitHub 功能
- [ ] 启用 GitHub Issues
- [ ] 设置 Issue 模板
- [ ] 配置 GitHub Discussions
- [ ] 添加 PR 模板

### 3. 发布
- [ ] 创建第一个 Release (v1.0.0)
- [ ] 生成部署的 ABI 文件
- [ ] 发布到 npm（如果需要）

### 4. 社区
- [ ] 在 Twitter 分享
- [ ] 在相关 Discord/Telegram 群组分享
- [ ] 提交到 DeFi 项目列表

## 你的 GitHub 链接

推送完成后，你的项目链接将是：

```
https://github.com/YOUR_USERNAME/governance-bank
```

请将 `YOUR_USERNAME` 替换为你的实际 GitHub 用户名。

## 示例 GitHub 链接格式

```
https://github.com/xiadawei/governance-bank
```

## 常见问题

### Q: 推送时提示权限错误
**A**: 确保你已经配置了 SSH key 或使用 Personal Access Token

### Q: 如何更新远程仓库
**A**: 使用 `git push` 推送新的提交

### Q: 如何创建新分支
**A**: 使用 `git checkout -b feature-name`

### Q: 如何查看提交历史
**A**: 使用 `git log --oneline`

---

**完成后，请分享你的 GitHub 链接！** 🎉

