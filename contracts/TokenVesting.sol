// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";

/// @title TokenVesting —— 线性归属（Linear Vesting）合约
/// @notice 老板（owner）为员工建立归属计划：代币在 cliff（悬崖期）后按时间线性解锁，
///         员工随时来 claim，可重复领取，但累计不能超过已解锁数量。
/// @dev 使用 CEI（Checks-Effects-Interactions）模式，先更新已领取额度再转账，防重入。
contract TokenVesting {
    using SafeERC20 for IERC20;

    /// @notice 合约拥有者，只有它可以创建归属计划
    address public owner;

    /// @notice 被锁仓的 ERC20 代币
    IERC20 public immutable token;

    /// @dev 归属计划：总量、开始时间、悬崖期、总时长、已领取
    struct VestingSchedule {
        uint256 totalAmount;
        uint256 startTime;
        uint256 cliffDuration;
        uint256 totalDuration;
        uint256 claimedAmount;
    }

    mapping(address beneficiary => VestingSchedule) public schedules;

    event VestingCreated(
        address indexed beneficiary,
        uint256 amount,
        uint256 startTime,
        uint256 cliffDuration,
        uint256 totalDuration
    );
    event Claimed(address indexed beneficiary, uint256 amount);

    error ZeroAddress();
    error InvalidAmount();
    error InvalidDuration();
    error ScheduleAlreadyExists();
    error NothingToClaim();
    error NotOwner();

    modifier onlyOwner() {
        if (msg.sender != owner) revert NotOwner();
        _;
    }

    constructor(IERC20 token_) {
        if (address(token_) == address(0)) revert ZeroAddress();
        owner = msg.sender;
        token = token_;
    }

    /// @notice 创建一个归属计划（老板调用）
    /// @param beneficiary 受益人地址
    /// @param amount 锁仓总量（需要提前 approve 本合约）
    /// @param startTime 开始时间（Unix 时间戳，允许等于或晚于当前时间）
    /// @param cliffDuration 悬崖期时长（秒），从 startTime 起算
    /// @param totalDuration 总归属时长（秒），必须 >= cliffDuration
    function createVesting(
        address beneficiary,
        uint256 amount,
        uint256 startTime,
        uint256 cliffDuration,
        uint256 totalDuration
    ) external onlyOwner {
        if (beneficiary == address(0)) revert ZeroAddress();
        if (amount == 0) revert InvalidAmount();
        if (totalDuration == 0 || cliffDuration > totalDuration) revert InvalidDuration();
        if (schedules[beneficiary].totalAmount != 0) revert ScheduleAlreadyExists();

        // 代币先从老板转入合约托管（CEI 中的 Interaction 放在状态写入之前也安全：
        // 这里尚未写入任何状态，失败即整体回滚）
        token.safeTransferFrom(msg.sender, address(this), amount);

        schedules[beneficiary] = VestingSchedule({
            totalAmount: amount,
            startTime: startTime,
            cliffDuration: cliffDuration,
            totalDuration: totalDuration,
            claimedAmount: 0
        });

        emit VestingCreated(beneficiary, amount, startTime, cliffDuration, totalDuration);
    }

    /// @notice 某个受益人在当前时间点已经解锁的代币数量
    function vestedAmount(address beneficiary) public view returns (uint256) {
        VestingSchedule memory s = schedules[beneficiary];
        if (s.totalAmount == 0) return 0;
        if (block.timestamp < s.startTime + s.cliffDuration) return 0;
        if (block.timestamp >= s.startTime + s.totalDuration) return s.totalAmount;

        uint256 elapsed = block.timestamp - s.startTime;
        return (s.totalAmount * elapsed) / s.totalDuration;
    }

    /// @notice 当前还能领取的数量（已解锁 - 已领取）
    function claimableAmount(address beneficiary) public view returns (uint256) {
        return vestedAmount(beneficiary) - schedules[beneficiary].claimedAmount;
    }

    /// @notice 领取已解锁的代币；可多次调用，累计不超过已解锁总量
    function claim() external {
        uint256 amount = claimableAmount(msg.sender);
        if (amount == 0) revert NothingToClaim();

        // Checks-Effects-Interactions：先记账，再转账
        schedules[msg.sender].claimedAmount += amount;
        token.safeTransfer(msg.sender, amount);

        emit Claimed(msg.sender, amount);
    }

    /// @notice 合约当前托管的代币余额，便于对账
    function contractBalance() external view returns (uint256) {
        return token.balanceOf(address(this));
    }
}