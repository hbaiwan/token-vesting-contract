import { expect } from "chai";
import hre from "hardhat";

const DAY = 24 * 60 * 60;
const CLIFF = 30 * DAY; // 悬崖期 30 天
const TOTAL = 100 * DAY; // 总归属 100 天

describe("TokenVesting 线性归属", function () {
  let ethers: any;
  let networkHelpers: any;
  let token: any;
  let vesting: any;
  let owner: any;
  let alice: any;
  let bob: any;
  let amount: bigint;
  let startTime: number;

  beforeEach(async function () {
    const connection = await hre.network.getOrCreate();
    ethers = connection.ethers;
    networkHelpers = connection.networkHelpers;

    [owner, alice, bob] = await ethers.getSigners();
    amount = ethers.parseEther("1000");

    token = await ethers.deployContract("MockERC20");
    await token.waitForDeployment();

    vesting = await ethers.deployContract("TokenVesting", [await token.getAddress()]);
    await vesting.waitForDeployment();

    // 老板把代币授权给归属合约
    await token.connect(owner).approve(await vesting.getAddress(), amount);

    startTime = await networkHelpers.time.latest();
  });

  describe("创建计划", function () {
    it("老板可以创建计划，代币进入合约托管", async function () {
      await expect(
        vesting.connect(owner).createVesting(alice.address, amount, startTime, CLIFF, TOTAL)
      )
        .to.emit(vesting, "VestingCreated")
        .withArgs(alice.address, amount, startTime, CLIFF, TOTAL);

      const schedule = await vesting.schedules(alice.address);
      expect(schedule.totalAmount).to.equal(amount);
      expect(schedule.claimedAmount).to.equal(0n);
      expect(await token.balanceOf(await vesting.getAddress())).to.equal(amount);
    });

    it("非 owner 创建计划会被拒绝", async function () {
      await expect(
        vesting.connect(alice).createVesting(alice.address, amount, startTime, CLIFF, TOTAL)
      ).to.be.revertedWithCustomError(vesting, "NotOwner");
    });

    it("同一个人不能重复创建计划", async function () {
      await vesting.connect(owner).createVesting(alice.address, amount, startTime, CLIFF, TOTAL);

      await expect(
        vesting.connect(owner).createVesting(alice.address, amount, startTime, CLIFF, TOTAL)
      ).to.be.revertedWithCustomError(vesting, "ScheduleAlreadyExists");
    });

    it("悬崖期不能大于总时长", async function () {
      await expect(
        vesting.connect(owner).createVesting(alice.address, amount, startTime, TOTAL + 1, TOTAL)
      ).to.be.revertedWithCustomError(vesting, "InvalidDuration");
    });

    it("数量为 0 会被拒绝", async function () {
      await expect(
        vesting.connect(owner).createVesting(alice.address, 0, startTime, CLIFF, TOTAL)
      ).to.be.revertedWithCustomError(vesting, "InvalidAmount");
    });
  });

  describe("归属计算", function () {
    beforeEach(async function () {
      await vesting.connect(owner).createVesting(alice.address, amount, startTime, CLIFF, TOTAL);
    });

    it("悬崖期内可领为 0", async function () {
      // 预留 60 秒余量：hardhat 每笔交易都会把时间戳往前推 1 秒
      await networkHelpers.time.increase(CLIFF - 60);
      expect(await vesting.vestedAmount(alice.address)).to.equal(0n);
      expect(await vesting.claimableAmount(alice.address)).to.equal(0n);
    });

    it("过了悬崖期后按时间线性解锁", async function () {
      const elapsed = CLIFF + (TOTAL - CLIFF) / 2;
      await networkHelpers.time.increase(elapsed);
      const vested = await vesting.vestedAmount(alice.address);
      const expected = (amount * BigInt(elapsed + 3)) / BigInt(TOTAL); // 允许几秒误差
      expect(vested).to.be.closeTo(expected, expected / 100n);
    });

    it("超过总时长后解锁全部", async function () {
      await networkHelpers.time.increase(TOTAL + DAY);
      expect(await vesting.vestedAmount(alice.address)).to.equal(amount);
    });

    it("没有计划的人查询结果为 0", async function () {
      expect(await vesting.vestedAmount(bob.address)).to.equal(0n);
    });
  });

  describe("领取代币", function () {
    beforeEach(async function () {
      await vesting.connect(owner).createVesting(alice.address, amount, startTime, CLIFF, TOTAL);
    });

    it("悬崖期内领取会失败", async function () {
      await networkHelpers.time.increase(CLIFF - 60);
      await expect(vesting.connect(alice).claim()).to.be.revertedWithCustomError(
        vesting,
        "NothingToClaim"
      );
    });

    it("中途可以领取已解锁部分，到期后再领剩余", async function () {
      await networkHelpers.time.increase(TOTAL / 2);

      const before = await token.balanceOf(alice.address);
      await expect(vesting.connect(alice).claim()).to.emit(vesting, "Claimed");
      const firstClaim = (await token.balanceOf(alice.address)) - before;
      expect(firstClaim).to.be.greaterThan(0n);

      // 紧接着再领：每笔交易时间戳 +1 秒，只会多解锁极少一点
      expect(await vesting.claimableAmount(alice.address)).to.be.lessThan(amount / 1000n);

      // 时间走到总时长之后，把剩余全部领完
      await networkHelpers.time.increase(TOTAL);
      const beforeSecond = await token.balanceOf(alice.address);
      await vesting.connect(alice).claim();
      const secondClaim = (await token.balanceOf(alice.address)) - beforeSecond;

      expect(firstClaim + secondClaim).to.equal(amount);
      expect(await token.balanceOf(await vesting.getAddress())).to.equal(0n);
      expect(await vesting.contractBalance()).to.equal(0n);
    });

    it("没有计划的人领取会失败", async function () {
      await expect(vesting.connect(bob).claim()).to.be.revertedWithCustomError(
        vesting,
        "NothingToClaim"
      );
    });

    it("累计领取不会超过总量", async function () {
      await networkHelpers.time.increase(TOTAL + DAY);
      await vesting.connect(alice).claim();
      await expect(vesting.connect(alice).claim()).to.be.revertedWithCustomError(
        vesting,
        "NothingToClaim"
      );
      expect(await token.balanceOf(alice.address)).to.equal(amount);
    });
  });

  describe("权限与初始化", function () {
    it("构造函数会拒绝零地址代币", async function () {
      await expect(
        ethers.deployContract("TokenVesting", ["0x0000000000000000000000000000000000000000"])
      ).to.be.revertedWithCustomError(vesting, "ZeroAddress");
    });

    it("owner 是部署者，token 是传入的地址", async function () {
      expect(await vesting.owner()).to.equal(owner.address);
      expect(await vesting.token()).to.equal(await token.getAddress());
    });
  });
});