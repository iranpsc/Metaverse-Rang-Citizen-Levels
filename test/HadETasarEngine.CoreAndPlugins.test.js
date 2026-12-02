const { expect } = require("chai");
const { ethers } = require("hardhat");
const { time } = require("@nomicfoundation/hardhat-network-helpers");

describe("HadETasarEngine Core Kernel v2.4 — Full Production Audit Suite", function () {
  const SCALE = 1_000_000n;
  const THREE_DAYS = 3 * 24 * 3600;
  const THIRTY_DAYS = 30 * 24 * 3600;
  const SIXTY_DAYS = 60 * 24 * 3600;
  const ONE_DAY = 24 * 3600;

  async function deployFixture() {
    const [safeAdmin, dadgozar, mayor, citizen, guest] = await ethers.getSigners();

    const MockProvider = await ethers.getContractFactory("MockCitizenshipLevelProvider");
    const levelProvider = await MockProvider.deploy(safeAdmin.address);

    await levelProvider.setCitizenLevel(dadgozar.address, 13); // 16,896 capacity
    await levelProvider.setCitizenLevel(mayor.address, 9);     // 796 capacity
    await levelProvider.setCitizenLevel(citizen.address, 4);   // 18 capacity
    await levelProvider.setCitizenLevel(guest.address, 0);     // 1 capacity

    const Engine = await ethers.getContractFactory("HadETasarEngine");
    const engine = await Engine.deploy(
      safeAdmin.address,
      await levelProvider.getAddress(),
      THREE_DAYS,
      ONE_DAY
    );

    const MockMarket = await ethers.getContractFactory("MockHadETasarMarket");
    const market = await MockMarket.deploy();
    await engine.connect(safeAdmin).setMarketModule(await market.getAddress());

    const MockJudicial = await ethers.getContractFactory("MockJudicialModule");
    const judicial = await MockJudicial.deploy();
    await engine.connect(safeAdmin).setJudicialModule(await judicial.getAddress());

    return { engine, levelProvider, market, judicial, safeAdmin, dadgozar, mayor, citizen, guest };
  }

  it("Should enforce proposal level authorization, non-citizen block, and non-zero quorum", async function () {
    const { engine, dadgozar, citizen, guest } = await deployFixture();

    await expect(
      engine.connect(guest)["createProposal(uint8,uint256,uint256)"](0, 10_000, 10n * SCALE)
    ).to.be.revertedWithCustomError(engine, "NonCitizenCannotPropose");

    await expect(
      engine.connect(citizen)["createProposal(uint8,uint256,uint256)"](9, 10_000, 10n * SCALE)
    ).to.be.revertedWithCustomError(engine, "UnauthorizedTargetLevel");

    await expect(
      engine.connect(dadgozar)["createProposal(uint8,uint256,uint256)"](4, 10_000, 0n)
    ).to.be.revertedWithCustomError(engine, "InvalidQuorum");
  });

  it("Should deduct leased capacity from lessor native balance via market module and block double-spend", async function () {
    const { engine, market, dadgozar, mayor, citizen } = await deployFixture();
    const engineAddr = await engine.getAddress();

    await engine.connect(dadgozar)["createProposal(uint8,uint256,uint256)"](4, 10_000, 10n * SCALE);

    await market.settleLeaseOnEngine(engineAddr, mayor.address, citizen.address, 500n * SCALE, 5 * ONE_DAY);

    expect(await engine.getNativeHadETasar(mayor.address)).to.equal(296n * SCALE);
    expect(await engine.getLeasedHadETasar(citizen.address)).to.equal(500n * SCALE);

    await expect(
      engine.connect(mayor).castVote(1, true, 350n * SCALE)
    ).to.be.revertedWithCustomError(engine, "InsufficientHadETasar");

    await engine.connect(citizen).castVote(1, true, 500n * SCALE);
    expect(await engine.getLeasedHadETasar(citizen.address)).to.equal(0n);
  });

  it("Should reset depletedAt accurately when partially recovered balance is re-depleted", async function () {
    const { engine, market, mayor, citizen } = await deployFixture();
    const engineAddr = await engine.getAddress();

    await market.settleLeaseOnEngine(engineAddr, citizen.address, mayor.address, 18n * SCALE, ONE_DAY);
    expect(await engine.getNativeHadETasar(citizen.address)).to.equal(0n);

    await time.increase(12 * 3600);
    expect(await engine.getNativeHadETasar(citizen.address)).to.equal(9n * SCALE);

    await market.settleLeaseOnEngine(engineAddr, citizen.address, mayor.address, 9n * SCALE, ONE_DAY);
    expect(await engine.getNativeHadETasar(citizen.address)).to.equal(0n);

    await time.increase(10);
    expect(await engine.getNativeHadETasar(citizen.address)).to.equal(0n);
  });

  it("Should enforce lease duration bounds (1s..60d), block Sybil level-0 & self-lease, and isolate tranches", async function () {
    const { engine, market, dadgozar, mayor, citizen, guest } = await deployFixture();
    const engineAddr = await engine.getAddress();

    await expect(
      market.settleLeaseOnEngine(engineAddr, mayor.address, mayor.address, 10n * SCALE, ONE_DAY)
    ).to.be.revertedWithCustomError(engine, "SelfLeaseNotAllowed");

    await expect(
      market.settleLeaseOnEngine(engineAddr, guest.address, citizen.address, 1n * SCALE, ONE_DAY)
    ).to.be.revertedWithCustomError(engine, "NonCitizenCannotLease");

    await expect(
      market.settleLeaseOnEngine(engineAddr, mayor.address, guest.address, 10n * SCALE, ONE_DAY)
    ).to.be.revertedWithCustomError(engine, "NonCitizenCannotLease");

    await expect(
      market.settleLeaseOnEngine(engineAddr, mayor.address, citizen.address, 10n * SCALE, 0)
    ).to.be.revertedWithCustomError(engine, "InvalidLeaseDuration");

    await expect(
      market.settleLeaseOnEngine(engineAddr, mayor.address, citizen.address, 10n * SCALE, SIXTY_DAYS + 1)
    ).to.be.revertedWithCustomError(engine, "InvalidLeaseDuration");

    await engine.connect(dadgozar)["createProposal(uint8,uint256,uint256)"](4, 10_000, 10n * SCALE);

    await market.settleLeaseOnEngine(engineAddr, mayor.address, citizen.address, 100n * SCALE, 10 * ONE_DAY);
    await market.settleLeaseOnEngine(engineAddr, mayor.address, citizen.address, 40n * SCALE, ONE_DAY);

    expect(await engine.getActiveLeaseCount(citizen.address)).to.equal(2);
    expect(await engine.getNativeHadETasar(mayor.address)).to.be.closeTo(656n * SCALE, 20_000n);

    // Must consume 1-day tranche first, leaving 10-day tranche intact
    await engine.connect(citizen).castVote(1, true, 40n * SCALE);

    await time.increase(ONE_DAY + 1);
    expect(await engine.getLeasedHadETasar(citizen.address)).to.equal(100n * SCALE);
    expect(await engine.getActiveLeaseCount(citizen.address)).to.equal(1);
  });

  it("Should integrate JudicialModule, support 30-day hook override, and complete timelocked execution", async function () {
    const { engine, judicial, safeAdmin, dadgozar, citizen } = await deployFixture();
    const engineAddr = await engine.getAddress();

    await engine.connect(safeAdmin).setCitizenFreeze(citizen.address, true);
    expect(await engine.isCitizenFrozen(citizen.address)).to.equal(true);

    await judicial.resolveAppealOnEngine(engineAddr, citizen.address, true, 2_000);
    expect(await engine.isCitizenFrozen(citizen.address)).to.equal(false);
    expect(await engine.getPenaltyBps(citizen.address)).to.equal(2_000);

    await engine
      .connect(dadgozar)
      ["createSettlementLiberationProposal(uint256,uint256,uint256,uint256)"](
        300,
        10_000,
        100n * SCALE,
        THIRTY_DAYS
      );

    const prop = await engine.getProposal(1);
    expect(prop.votingEndsAt - prop.createdAt).to.equal(BigInt(THIRTY_DAYS));

    await engine.connect(dadgozar).castVote(1, true, 200n * SCALE);

    await time.increase(THIRTY_DAYS + ONE_DAY + 1);
    await engine.connect(safeAdmin).executeProposal(1);
    expect((await engine.getProposal(1)).executed).to.equal(true);

    // Verify dynamic voting period override via IProposalRuleHook
    const MockHook = await ethers.getContractFactory("MockProposalRuleHook");
    const hook = await MockHook.deploy();
    await hook.setOverrideVotingPeriod(THIRTY_DAYS);
    await engine.connect(safeAdmin).setProposalRuleHook(await hook.getAddress());

    await engine.connect(dadgozar)["createProposal(uint8,uint256,uint256)"](13, 10_000, 50n * SCALE);
    const prop2 = await engine.getProposal(2);
    expect(prop2.votingEndsAt - prop2.createdAt).to.equal(BigInt(THIRTY_DAYS));
  });
});
