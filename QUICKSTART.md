# 快速入门指南

本指南将带你在 5 分钟内完成 Governance Bank 系统的部署和测试。

## 前置要求

- 已安装 Foundry（如未安装，运行 `curl -L https://foundry.paradigm.xyz | bash && foundryup`）
- Git

## 步骤 1: 克隆并设置项目

```bash
# 克隆项目
git clone <YOUR_REPO_URL>
cd governance-bank

# 安装依赖
forge install
```

## 步骤 2: 运行测试

```bash
# 编译合约
forge build

# 运行所有测试
forge test

# 查看详细测试日志
forge test -vv

# 查看完整的治理流程演示
forge test --match-test testCompleteGovernanceFlow -vvvv
```

预期输出：
```
Ran 19 tests for test/GovernanceSystem.t.sol:GovernanceSystemTest
✓ All 19 tests passed
```

## 步骤 3: 在本地测试网部署

### 3.1 启动 Anvil 本地测试网

在新的终端窗口中运行：
```bash
anvil
```

这将启动一个本地以太坊测试网，并提供 10 个测试账户。

### 3.2 部署合约

在原终端窗口中运行：
```bash
forge script script/Deploy.s.sol --rpc-url http://127.0.0.1:8545 --broadcast
```

部署成功后，你会看到类似输出：
```
=== Deployment Summary ===
GovernanceToken: 0x5FbDB2315678afecb367f032d93F642f64180aa3
Bank: 0xe7f1725E7734CE288F8367e1Bb143E90bb3F0512
Governor: 0x9fE46736679d2D9a65F0992F2272dE9f3c7fa6e0
```

记下这些地址，后面会用到。

## 步骤 4: 与合约交互

### 4.1 设置环境变量

```bash
# 使用 Anvil 提供的第一个私钥
export PRIVATE_KEY=0xac0974bec39a17e36ba4a6b4d238ff944bacb478cbed5efcae784d7bf4f2ff80

# 设置合约地址（替换为你部署的实际地址）
export TOKEN=<YOUR_TOKEN_ADDRESS>
export BANK=<YOUR_BANK_ADDRESS>
export GOVERNOR=<YOUR_GOVERNOR_ADDRESS>
```

### 4.2 检查初始状态

```bash
# 查看代币余额
cast call $TOKEN "balanceOf(address)" 0xf39Fd6e51aad88F6F4ce6aB8827279cffFb92266

# 查看投票权
cast call $TOKEN "getVotes(address)" 0xf39Fd6e51aad88F6F4ce6aB8827279cffFb92266

# 查看 Bank 余额
cast call $BANK "getBalance()"
```

### 4.3 创建提案

```bash
# 编码 withdraw 调用数据
CALLDATA=$(cast calldata "withdraw(address,uint256)" 0x70997970C51812dc3A010C7d01b50e0d17dc79C8 1000000000000000000)

# 创建提案
cast send $GOVERNOR "propose(address,uint256,bytes,string)" \
  $BANK \
  0 \
  $CALLDATA \
  "Withdraw 1 ETH for community development" \
  --private-key $PRIVATE_KEY

# 获取提案 ID（通常是 1）
export PROPOSAL_ID=1
```

### 4.4 等待投票开始

```bash
# 查看提案状态（0=Pending, 1=Active）
cast call $GOVERNOR "state(uint256)" $PROPOSAL_ID

# 挖几个区块让提案变为 Active
cast rpc anvil_mine 2
```

### 4.5 投票

```bash
# 投赞成票 (VoteType.For = 1)
cast send $GOVERNOR "castVote(uint256,uint8)" $PROPOSAL_ID 1 --private-key $PRIVATE_KEY

# 查看投票结果
cast call $GOVERNOR "getProposal(uint256)(uint256,address,address,uint256,bytes,string,uint256,uint256,uint256,uint256,uint256,bool,bool)" $PROPOSAL_ID
```

### 4.6 执行提案

```bash
# 挖区块让投票期结束
cast rpc anvil_mine 50400

# 检查提案状态（3=Succeeded）
cast call $GOVERNOR "state(uint256)" $PROPOSAL_ID

# 执行提案
cast send $GOVERNOR "execute(uint256)" $PROPOSAL_ID --private-key $PRIVATE_KEY

# 确认资金已转移
cast balance 0x70997970C51812dc3A010C7d01b50e0d17dc79C8
```

## 常用命令参考

### 代币操作

```bash
# 转移代币
cast send $TOKEN "transfer(address,uint256)" <RECIPIENT> <AMOUNT> --private-key $PRIVATE_KEY

# 委托投票权
cast send $TOKEN "delegate(address)" <DELEGATEE> --private-key $PRIVATE_KEY

# 查询投票权
cast call $TOKEN "getVotes(address)" <ADDRESS>

# 查询历史投票权
cast call $TOKEN "getPastVotes(address,uint256)" <ADDRESS> <BLOCK_NUMBER>
```

### 提案操作

```bash
# 查看提案数量
cast call $GOVERNOR "proposalCount()"

# 查看提案状态
# 0=Pending, 1=Active, 2=Defeated, 3=Succeeded, 4=Executed, 5=Cancelled
cast call $GOVERNOR "state(uint256)" <PROPOSAL_ID>

# 检查是否已投票
cast call $GOVERNOR "hasVoted(uint256,address)" <PROPOSAL_ID> <VOTER>

# 取消提案（仅提案者）
cast send $GOVERNOR "cancel(uint256)" <PROPOSAL_ID> --private-key $PRIVATE_KEY
```

### Bank 操作

```bash
# 查看 Bank 余额
cast call $BANK "getBalance()"

# 向 Bank 存款
cast send $BANK "deposit()" --value 1ether --private-key $PRIVATE_KEY

# 查看管理员
cast call $BANK "admin()"
```

## 治理参数

可以通过以下命令查看治理参数：

```bash
# 投票延迟（区块数）
cast call $GOVERNOR "votingDelay()"

# 投票期限（区块数）
cast call $GOVERNOR "votingPeriod()"

# 提案门槛（代币数量）
cast call $GOVERNOR "proposalThreshold()"

# 法定人数（代币数量）
cast call $GOVERNOR "quorumVotes()"
```

## 故障排查

### 问题：提案创建失败
**原因**: 投票权不足
**解决**: 确保你有足够的代币并已委托投票权给自己

```bash
cast send $TOKEN "delegate(address)" <YOUR_ADDRESS> --private-key $PRIVATE_KEY
```

### 问题：无法投票
**原因**: 提案未进入 Active 状态或已结束
**解决**: 检查提案状态并等待正确的时间窗口

```bash
cast call $GOVERNOR "state(uint256)" <PROPOSAL_ID>
```

### 问题：提案无法执行
**原因**: 提案被否决或未达到法定人数
**解决**: 确保有足够的赞成票并且赞成票 > 反对票

## 下一步

- 阅读 [README.md](README.md) 了解更多架构细节
- 查看 [test/GovernanceSystem.t.sol](test/GovernanceSystem.t.sol) 学习完整的测试用例
- 探索 Governor 合约的高级功能（参数修改、多提案管理等）
- 部署到测试网（Sepolia、Goerli 等）

## 需要帮助？

- 查看 [Foundry Book](https://book.getfoundry.sh/)
- 提交 Issue 到项目仓库
- 加入社区讨论

祝你使用愉快！🎉

