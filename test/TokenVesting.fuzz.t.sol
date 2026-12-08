// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Test} from "forge-std/Test.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {TokenVesting} from "../contracts/TokenVesting.sol";
import {MockERC20} from "../contracts/MockERC20.sol";

/// @notice TokenVesting 的 Foundry 测试：单元 + fuzz + invariant
/// @dev 每个断言上面都写了「为什么这么断言」，方便你照着改需求练手
contract TokenVestingTest is Test {
    TokenVesting internal vesting;
    MockERC20 internal token;

    address internal owner = address(this);
    address internal alice = address(0xA11CE);
    address internal bob = address(0xB0B);

    uint256 internal constant AMOUNT = 1000 ether;
    uint256 internal constant CLIFF = 30 days;
    uint256 internal constant TOTAL = 100 days;

    uint256 internal start;

    function setUp() public {
        token = new MockERC20(); // 部署者（本测试合约）拿到 1,000,000 枚
        vesting = new TokenVesting(IERC20(address(token)));

        // 老板授权归属合约，允许它拉取代币
        token.approve(address(vesting), type(uint256).max);

        start = block.timestamp;
    }

    /// 建一个默认计划，供多个用例复用
    function _createDefaultSchedule() internal {
        vesting.createVesting(alice, AMOUNT, start, CLIFF, TOTAL);
    }

    // ---------------------------------------------------------------
    // 创建计划
    // ---------------------------------------------------------------

    function test_CreateVesting() public {
        _createDefaultSchedule();

        (uint256 totalAmount, uint256 startTime, uint256 cliff, uint256 duration, uint256 claimed) =
            vesting.schedules(alice);

        // 字段必须原样落库，否则后面所有计算都错
        assertEq(totalAmount, AMOUNT, "total");
        assertEq(startTime, start, "start");
        assertEq(cliff, CLIFF, "cliff");
        assertEq(duration, TOTAL, "duration");
        assertEq(claimed, 0, "claimed should start at 0");

        // 代币必须真的进了合约托管，而不是只改了记账
        assertEq(token.balanceOf(address(vesting)), AMOUNT, "tokens escrowed");
    }

    function test_RevertWhen_NotOwner() public {
        // 非 owner 调用要精确命中 NotOwner 自定义错误
        vm.prank(alice);
        vm.expectRevert(TokenVesting.NotOwner.selector);
        vesting.createVesting(alice, AMOUNT, start, CLIFF, TOTAL);
    }

    function test_RevertWhen_DuplicateSchedule() public {
        _createDefaultSchedule();

        // 同一受益人重复建档会覆盖旧计划，旧计划的代币就锁死了，所以必须拒绝
        vm.expectRevert(TokenVesting.ScheduleAlreadyExists.selector);
        vesting.createVesting(alice, AMOUNT, start, CLIFF, TOTAL);
    }

    function test_RevertWhen_CliffLongerThanDuration() public {
        vm.expectRevert(TokenVesting.InvalidDuration.selector);
        vesting.createVesting(alice, AMOUNT, start, TOTAL + 1, TOTAL);
    }

    // ---------------------------------------------------------------
    // 线性解锁
    // ---------------------------------------------------------------

    function test_VestedIsZeroInsideCliff() public {
        _createDefaultSchedule();

        // 悬崖期最后 1 秒仍应为 0——这是 cliff 的语义边界
        vm.warp(start + CLIFF - 1);
        assertEq(vesting.vestedAmount(alice), 0, "inside cliff must be 0");
    }

    function test_VestedAtCliffIsProportional() public {
        _createDefaultSchedule();

        vm.warp(start + CLIFF);
        // 本合约采用「cliff 只做闸门、线性从 start 起算」的语义，
        // 所以 cliff 到点的可领比例 = CLIFF / TOTAL
        uint256 expected = (AMOUNT * CLIFF) / TOTAL;
        assertEq(vesting.vestedAmount(alice), expected, "cliff endpoint");
    }

    /// @notice 任意时间点的线性解锁都应等于 AMOUNT * elapsed / TOTAL
    /// @dev 这就是 fuzz 的价值：手写测试只会挑几个整数时间点，fuzz 会探索边界
    function testFuzz_VestedMatchesFormula(uint256 elapsed) public {
        _createDefaultSchedule();
        elapsed = bound(elapsed, 0, TOTAL);

        vm.warp(start + elapsed);
        uint256 vested = vesting.vestedAmount(alice);

        if (elapsed < CLIFF) {
            assertEq(vested, 0, "before cliff");
        } else {
            uint256 expected = (AMOUNT * elapsed) / TOTAL;
            // 整数除法最多差 1 wei
            assertApproxEqAbs(vested, expected, 1, "linear formula");
        }
    }

    function testFuzz_VestedIsMonotonic(uint256 t1, uint256 t2) public {
        _createDefaultSchedule();
        t1 = bound(t1, 0, TOTAL);
        t2 = bound(t2, 0, TOTAL);
        if (t1 > t2) (t1, t2) = (t2, t1);

        vm.warp(start + t1);
        uint256 v1 = vesting.vestedAmount(alice);

        vm.warp(start + t2);
        uint256 v2 = vesting.vestedAmount(alice);

        // 时间只会让解锁量增加，永远不会减少
        assertLe(v1, v2, "vested must be monotonic");
    }

    // ---------------------------------------------------------------
    // 领取
    // ---------------------------------------------------------------

    function test_ClaimPartialThenRest() public {
        _createDefaultSchedule();

        vm.warp(start + TOTAL / 2);
        vm.prank(alice);
        vesting.claim();

        uint256 firstClaim = token.balanceOf(alice);
        assertGt(firstClaim, 0, "first claim should be positive");

        // 同一时间点再领会失败：没有新的解锁
        vm.prank(alice);
        vm.expectRevert(TokenVesting.NothingToClaim.selector);
        vesting.claim();

        // 走到终点，把剩余全部领完
        vm.warp(start + TOTAL + 1);
        vm.prank(alice);
        vesting.claim();

        // 两笔加起来必须正好等于总量，不多不少
        assertEq(token.balanceOf(alice), AMOUNT, "total claimed == amount");
        assertEq(token.balanceOf(address(vesting)), 0, "contract drained");
    }

    function test_RevertWhen_NothingToClaim() public {
        _createDefaultSchedule();

        vm.prank(alice);
        vm.expectRevert(TokenVesting.NothingToClaim.selector);
        vesting.claim();

        // 没建档的人同样领不到
        vm.prank(bob);
        vm.expectRevert(TokenVesting.NothingToClaim.selector);
        vesting.claim();
    }

    // ---------------------------------------------------------------
    // 不变量：无论怎么乱序调用，都不能超发
    // ---------------------------------------------------------------

    function testFuzz_ClaimNeverExceedsVested(uint256 t1, uint256 t2) public {
        _createDefaultSchedule();
        t1 = bound(t1, 0, TOTAL + 1 days);
        t2 = bound(t2, 0, TOTAL + 1 days);

        vm.warp(start + t1);
        vm.prank(alice);
        try vesting.claim() {} catch {}

        vm.warp(start + t2);
        vm.prank(alice);
        try vesting.claim() {} catch {}

        // 核心不变量：已领取 <= 总量 <= 合约当初托管量
        (, , , , uint256 claimed) = vesting.schedules(alice);
        assertLe(claimed, AMOUNT, "claimed must never exceed total");
        assertLe(token.balanceOf(alice), AMOUNT, "beneficiary never overpaid");
    }
}