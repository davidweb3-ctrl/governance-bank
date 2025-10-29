# Governance Bank - 基于 Token 投票的 DAO 治理系统

这是一个使用 Foundry 开发的完整 DAO 治理系统，允许代币持有者通过投票来管理 Bank 合约中的资金。

## 项目概述

本项目实现了一个去中心化的资金管理系统，包含以下核心组件：

### 1. GovernanceToken (治理代币)
- ✅ 符合 ERC20 标准的代币
- ✅ 支持投票权委托 (delegation)
- ✅ 投票权快照机制，防止双重投票
- ✅ 历史投票权查询功能

### 2. Bank (资金管理合约)
- ✅ 接收和存储 ETH
- ✅ 提供受保护的 `withdraw()` 方法
- ✅ 只有管理员（Governor 合约）可以提取资金
- ✅ 支持管理员变更

### 3. Governor (治理合约)
- ✅ 提案创建和管理
- ✅ 投票机制（支持、反对、弃权）
- ✅ 提案状态管理（Pending, Active, Defeated, Succeeded, Executed, Cancelled）
- ✅ 自动执行成功的提案
- ✅ 法定人数检查
- ✅ 投票权重基于历史快照

## 技术栈

- **开发框架**: Foundry
- **测试网络**: Anvil (本地测试网)
- **Solidity 版本**: 0.8.20
- **测试框架**: Forge (包含在 Foundry 中)

## 项目结构

```
governance-bank/
├── src/
│   ├── GovernanceToken.sol    # 治理代币合约
│   ├── Bank.sol                # 资金管理合约
│   └── Governor.sol            # DAO 治理合约
├── test/
│   └── GovernanceSystem.t.sol  # 完整的测试用例
├── script/
│   └── Deploy.s.sol            # 部署脚本
├── foundry.toml                # Foundry 配置
└── README.md
```

## 快速开始

### 1. 安装 Foundry

```bash
curl -L https://foundry.paradigm.xyz | bash
foundryup
```

### 2. 安装依赖

```bash
forge install
```

### 3. 编译合约

```bash
forge build
```

### 4. 运行测试

```bash
# 运行所有测试
forge test

# 运行测试并显示详细日志
forge test -vv

# 运行测试并显示 gas 报告
forge test --gas-report

# 运行特定测试
forge test --match-test testCompleteGovernanceFlow -vvvv
```

## 完整的治理流程演示

项目包含一个完整的端到端测试 `testCompleteGovernanceFlow`，展示了整个治理流程：

### 步骤 1: 创建提案
```solidity
// 提案内容：从 Bank 提取 25 ETH
bytes memory callData = abi.encodeWithSelector(
    bank.withdraw.selector,
    payable(recipient),
    25 ether
);

uint256 proposalId = governor.propose(
    address(bank),
    0,
    callData,
    "Withdraw 25 ETH for community development"
);
```

### 步骤 2: 等待投票开始
- 提案创建后处于 **Pending** 状态
- 等待 `votingDelay` 个区块后变为 **Active** 状态

### 步骤 3: 投票
```solidity
// Voter1: 投 For (5000 票)
governor.castVote(proposalId, Governor.VoteType.For);

// Voter2: 投 For (3000 票)
governor.castVote(proposalId, Governor.VoteType.For);

// Voter3: 投 Against (2000 票)
governor.castVote(proposalId, Governor.VoteType.Against);
```

### 步骤 4: 等待投票结束
- 投票期结束后，系统自动计算结果
- For: 8000 票 > Against: 2000 票
- 达到法定人数 (4000 票)
- 提案状态变为 **Succeeded**

### 步骤 5: 执行提案
```solidity
governor.execute(proposalId);
```
- 自动调用 Bank 合约的 `withdraw()` 方法
- 25 ETH 转移到指定地址
- 提案状态变为 **Executed**

## 测试覆盖

项目包含 19 个测试用例，覆盖所有功能和边界情况：

### 基础功能测试
- ✅ `testTokenSetup` - 代币初始化
- ✅ `testBankSetup` - Bank 初始化
- ✅ `testVotingPower` - 投票权检查
- ✅ `testCreateProposal` - 创建提案

### 投票流程测试
- ✅ `testVotingLifecycle` - 完整投票周期
- ✅ `testSuccessfulProposalExecution` - 成功提案执行
- ✅ `testAbstainVote` - 弃权投票
- ✅ `testTokenDelegation` - 投票权委托

### 权限和限制测试
- ✅ `testCannotProposeWithoutEnoughTokens` - 提案权限检查
- ✅ `testCannotVoteTwice` - 防止重复投票
- ✅ `testCannotVoteBeforeVotingStarts` - 投票时间检查
- ✅ `testCannotVoteAfterVotingEnds` - 投票截止检查
- ✅ `testCannotExecuteDefeatedProposal` - 禁止执行失败提案

### 提案状态测试
- ✅ `testProposalDefeatedByQuorum` - 法定人数不足
- ✅ `testProposalDefeatedByVotes` - 反对票过多
- ✅ `testProposalCancellation` - 提案取消
- ✅ `testOnlyProposerCanCancel` - 取消权限

### 综合测试
- ✅ `testMultipleProposals` - 多提案管理
- ✅ `testCompleteGovernanceFlow` - 完整治理流程

## 本地部署和测试

### 启动 Anvil 本地测试网

```bash
# 在新终端窗口启动 anvil
anvil
```

### 部署合约

```bash
# 部署到本地测试网
forge script script/Deploy.s.sol --rpc-url http://127.0.0.1:8545 --broadcast
```

### 与合约交互

```bash
# 使用 cast 命令行工具与合约交互

# 查询代币余额
cast call <TOKEN_ADDRESS> "balanceOf(address)" <USER_ADDRESS>

# 委托投票权
cast send <TOKEN_ADDRESS> "delegate(address)" <DELEGATEE_ADDRESS> --private-key <YOUR_KEY>

# 创建提案
cast send <GOVERNOR_ADDRESS> "propose(address,uint256,bytes,string)" \
  <TARGET> <VALUE> <CALLDATA> <DESCRIPTION> --private-key <YOUR_KEY>

# 投票
cast send <GOVERNOR_ADDRESS> "castVote(uint256,uint8)" <PROPOSAL_ID> <VOTE_TYPE> --private-key <YOUR_KEY>

# 执行提案
cast send <GOVERNOR_ADDRESS> "execute(uint256)" <PROPOSAL_ID> --private-key <YOUR_KEY>
```

## 治理参数

可以在 Governor 合约中配置以下参数：

| 参数 | 默认值 | 说明 |
|------|--------|------|
| `votingDelay` | 1 block | 提案创建到投票开始的延迟 |
| `votingPeriod` | 50,400 blocks | 投票持续时间 (~7天，假设12秒/块) |
| `proposalThreshold` | 1,000 tokens | 创建提案所需的最低代币数量 |
| `quorumVotes` | 4,000 tokens | 提案通过所需的最低支持票数 |

## 安全特性

1. **投票权快照**: 使用区块号快照防止代币转移影响投票
2. **防重入保护**: 使用 checks-effects-interactions 模式
3. **权限控制**: Bank 合约只允许 Governor 提取资金
4. **提案状态机**: 严格的状态转换逻辑
5. **法定人数检查**: 确保社区参与度

## Gas 优化

- 使用 Solidity 0.8.20 和 via-ir 优化
- 优化器运行 200 次
- 高效的检查点数据结构
- 批量操作支持

## 测试结果

```
Ran 19 tests for test/GovernanceSystem.t.sol:GovernanceSystemTest
✓ All 19 tests passed
Test Suite: PASSED
```

## 许可证

MIT License

## 贡献

欢迎提交 Issue 和 Pull Request！

## 联系方式

如有问题或建议，请创建 Issue。
