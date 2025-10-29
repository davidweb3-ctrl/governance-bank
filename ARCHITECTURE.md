# 架构设计文档

## 系统概述

Governance Bank 是一个基于 Token 投票的去中心化治理系统，允许代币持有者通过提案和投票来管理资金池。

## 核心组件

### 1. GovernanceToken (治理代币合约)

**职责**: 提供可投票的 ERC20 代币

**核心功能**:
- ERC20 标准实现（transfer, approve, transferFrom）
- 投票权委托机制
- 检查点快照系统
- 历史投票权查询

**关键数据结构**:
```solidity
struct Checkpoint {
    uint256 fromBlock;  // 快照区块号
    uint256 votes;      // 该区块的投票权重
}

mapping(address => address) public delegates;           // 委托关系
mapping(address => Checkpoint[]) public checkpoints;    // 投票权历史
```

**设计要点**:
- 使用检查点系统防止闪电贷攻击和双重投票
- 投票权与余额分离，支持委托
- 二分查找优化历史查询性能

### 2. Bank (资金管理合约)

**职责**: 安全存储和管理 ETH 资金

**核心功能**:
- 接收 ETH 存款
- 受保护的资金提取
- 管理员权限管理

**权限模型**:
```
┌─────────┐
│ Governor│ ◄── admin
└────┬────┘
     │ can call
     ▼
┌─────────┐
│  Bank   │
│withdraw │
└─────────┘
```

**安全特性**:
- `onlyAdmin` 修饰符保护敏感操作
- 零地址检查
- 余额验证
- 使用 `call` 而非 `transfer` 避免 gas 限制问题

### 3. Governor (治理合约)

**职责**: 管理提案、投票和执行流程

**核心功能**:
- 提案创建和管理
- 投票收集和统计
- 提案状态转换
- 自动执行成功的提案

**状态机**:
```
Pending ──► Active ──► Succeeded ──► Executed
    │          │
    │          ▼
    │      Defeated
    │
    ▼
Cancelled
```

**关键数据结构**:
```solidity
struct Proposal {
    uint256 id;
    address proposer;
    address target;          // 目标合约
    uint256 value;           // 发送的 ETH 数量
    bytes callData;          // 调用数据
    string description;
    uint256 startBlock;      // 投票开始区块
    uint256 endBlock;        // 投票结束区块
    uint256 forVotes;        // 支持票数
    uint256 againstVotes;    // 反对票数
    uint256 abstainVotes;    // 弃权票数
    bool executed;
    bool cancelled;
    mapping(address => Receipt) receipts;  // 投票记录
}
```

## 工作流程

### 完整治理流程

```
1. 创建提案
   │
   ├─► 检查提案者投票权 >= proposalThreshold
   ├─► 记录提案信息
   └─► 设置投票时间窗口
   
2. 等待期 (votingDelay)
   │
   └─► 状态: Pending → Active
   
3. 投票期 (votingPeriod)
   │
   ├─► 投票者投票 (For/Against/Abstain)
   ├─► 基于快照时刻的投票权
   └─► 防止重复投票
   
4. 投票结束
   │
   ├─► 计算结果
   ├─► 检查法定人数
   └─► 状态: Active → Succeeded/Defeated
   
5. 执行提案
   │
   ├─► 状态必须为 Succeeded
   ├─► 调用目标合约
   └─► 状态: Succeeded → Executed
```

### 投票权计算流程

```
Token 持有 ──► 委托 ──► 检查点记录 ──► 投票权生效
    │           │           │              │
    │           │           │              ▼
    │           │           │         getPastVotes()
    │           │           │              │
    │           │           │              ▼
    │           │           │         投票时使用
    │           │           │
    └───────────┴───────────┴──────────► 防止操纵
```

## 安全机制

### 1. 防止双重投票
- 使用区块号快照记录投票权
- 提案创建后的投票权不受后续转账影响
- 每个地址只能对每个提案投票一次

### 2. 闪电贷防护
- 投票权基于历史区块（startBlock）
- 无法通过借贷临时获取投票权

### 3. 权限控制
- Bank 只接受 Governor 的调用
- 提案执行前验证状态
- 只有提案者可以取消提案

### 4. 法定人数
- 提案必须达到最低投票数才能通过
- 防止少数人控制决策

### 5. 重入保护
- 使用 Checks-Effects-Interactions 模式
- 状态更新在外部调用之前完成

## Gas 优化

### 1. 存储优化
- 使用 packed storage（bool + address）
- 检查点数组增量更新
- 避免不必要的 SSTORE

### 2. 计算优化
- 二分查找历史投票权
- 同一区块内复用检查点
- 惰性状态计算（不存储状态，实时计算）

### 3. 编译器优化
- 启用 Solidity 优化器（200 runs）
- 使用 via-ir 解决深度栈问题
- Solidity 0.8.20 的优化特性

## 治理参数

| 参数 | 默认值 | 说明 | 可调整性 |
|------|--------|------|----------|
| votingDelay | 1 block | 提案到投票的延迟 | ✓ |
| votingPeriod | 50,400 blocks | 投票持续时间 | ✓ |
| proposalThreshold | 1,000 tokens | 创建提案门槛 | ✓ |
| quorumVotes | 4,000 tokens | 法定人数 | ✓ |

**参数调整建议**:
- **短期项目**: 减少 votingPeriod（如 100 blocks）
- **高安全性**: 增加 proposalThreshold 和 quorumVotes
- **快速迭代**: 减少 votingDelay（如 0 blocks）

## 扩展性设计

### 支持的扩展方向

1. **多签验证**
   - 添加紧急多签机制
   - 关键操作需要额外审批

2. **时间锁**
   - 提案执行前的延迟期
   - 给社区反应时间

3. **代币经济学**
   - 投票奖励机制
   - 质押要求

4. **提案类型**
   - 批量操作提案
   - 链下投票整合
   - 快照投票

5. **升级能力**
   - 代理模式支持
   - 参数动态调整

## 测试覆盖

### 单元测试
- ✓ 基础功能测试（19/19）
- ✓ 边界条件测试
- ✓ 权限验证测试
- ✓ 状态转换测试

### 集成测试
- ✓ 完整治理流程
- ✓ 多提案并发
- ✓ 委托和投票

### 场景测试
- ✓ 成功提案执行
- ✓ 提案被否决
- ✓ 法定人数不足
- ✓ 提案取消

## 已知限制

1. **可扩展性**
   - 大量提案可能增加查询成本
   - 建议: 实现提案归档机制

2. **投票参与度**
   - 需要社区主动参与
   - 建议: 添加投票通知和激励

3. **紧急情况**
   - 没有紧急暂停机制
   - 建议: 添加多签紧急控制

4. **跨链**
   - 当前仅支持单链
   - 建议: 使用跨链桥集成

## 未来改进方向

1. **用户体验**
   - Web UI 界面
   - 提案模板
   - 投票提醒

2. **治理优化**
   - 象限投票
   - 流动民主
   - 委托投票池

3. **安全增强**
   - 形式化验证
   - 审计报告集成
   - Bug 赏金计划

4. **互操作性**
   - Snapshot 集成
   - Discord 机器人
   - 多签集成（Gnosis Safe）

## 参考资料

- [OpenZeppelin Governor](https://docs.openzeppelin.com/contracts/4.x/api/governance)
- [Compound Governance](https://compound.finance/docs/governance)
- [Foundry Book](https://book.getfoundry.sh/)
- [EIP-712: Typed structured data](https://eips.ethereum.org/EIPS/eip-712)

