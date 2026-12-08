# TokenVesting —— ERC20 线性归属（Linear Vesting）合约

用 Solidity + Hardhat 3 实现的代币线性归属合约：老板为员工建立归属计划后，代币在**悬崖期（Cliff）**结束后开始按时间**线性解锁**，员工可以随时来领，累计领取不会超过已解锁数量。

## 业务模型

```
老板 approve 代币 → createVesting(员工, 总量, 开始时间, 悬崖期, 总时长)
                              │
                              ▼
                    代币转入合约托管
                              │
  时间 ───────────────────────┼──────────────────────────────►
  0                        cliff                          total
  ├──── 可领 0 ────────────┤◄──── 线性解锁 ────►├──── 全部解锁 ────┤
```

- **悬崖期之前**：`vestedAmount = 0`
- **悬崖期之后、总时长之前**：`vestedAmount = 总量 × (已过时间 / 总时长)`
- **超过总时长**：`vestedAmount = 总量`
- **可领取**：`claimableAmount = vestedAmount - 已领取`

## 合约接口

| 函数 | 说明 |
| --- | --- |
| `constructor(IERC20 token_)` | 绑定被锁仓的 ERC20，`owner = msg.sender` |
| `createVesting(beneficiary, amount, startTime, cliffDuration, totalDuration)` | 仅 owner；从 owner 拉取代币进合约，建立计划 |
| `vestedAmount(beneficiary)` | 当前已解锁数量（view） |
| `claimableAmount(beneficiary)` | 当前可领取数量（view） |
| `claim()` | 员工领取已解锁部分，可多次调用 |
| `contractBalance()` | 合约托管的代币余额，便于对账 |

## 安全设计

1. **CEI 防重入**：`claim()` 先把 `claimedAmount` 记账，再调用 `safeTransfer`，即使代币带回调也无法重复领取。
2. **SafeERC20**：兼容不返回 bool / 返回 false 的非标准 ERC20。
3. **自定义错误**：`NotOwner` / `InvalidAmount` / `InvalidDuration` / `ScheduleAlreadyExists` / `NothingToClaim` / `ZeroAddress`，比 require 字符串更省 Gas 且便于前端区分。
4. **immutable token**：代币地址部署后不可改，避免 owner 换币掏空。
5. **参数校验**：受益人非零地址、数量 > 0、`cliffDuration <= totalDuration`、同一受益人不可重复建计划（避免旧计划被覆盖后代币锁死）。

## 测试

```bash
npm install
npx hardhat test
```

覆盖场景：

- 创建计划：正常创建、事件、代币入金、非 owner 拒绝、重复创建拒绝、悬崖期大于总时长拒绝、数量为 0 拒绝
- 归属计算：悬崖期内为 0、中途线性、到期全解锁、无计划查询为 0
- 领取：悬崖期内拒绝、中途领取、同一时点重复领取拒绝、到期领完、累计不超过总量、合约余额归零
- 初始化：零地址拒绝、owner/token 正确

## 目录

```
contracts/
  TokenVesting.sol   归属合约
  MockERC20.sol      测试用 ERC20
test/
  TokenVesting.test.ts
hardhat.config.ts
```

## 后续可扩展

- `revoke(address)`：老板撤销未解锁部分（已解锁仍归员工）
- 同一受益人支持多个计划（数组 + scheduleId）
- 受益人可转移/拆分计划（ERC721 化）
- 用 Foundry 补 fuzz / invariant 测试