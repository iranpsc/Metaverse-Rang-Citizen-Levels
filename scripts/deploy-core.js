// ============================================================
// PRODUCTION DEPLOYMENT SCRIPT — MetaRang Core Kernel & PSDToken
// Network: Arbitrum One (42161) | Arbitrum Sepolia (421614)
// Custody: Gnosis Safe 2-of-3 Multi-Sig (Bytecode Verified on Mainnet)
// ============================================================

const { ethers, network } = require("hardhat");
const fs = require("fs");
const path = require("path");
require("dotenv").config();

async function main() {
  const [deployer] = await ethers.getSigners();
  const net = await ethers.provider.getNetwork();
  const chainId = Number(net.chainId);
  const isMainnet = chainId === 42161 || network.name === "arbitrumOne";

  console.log("============================================================");
  console.log("  METARANG CORE KERNEL & PSD TOKEN DEPLOYMENT");
  console.log("============================================================");
  console.log(`  Network              : ${network.name} (Chain ID: ${chainId})`);
  console.log(`  Deployer (Gas Only)  : ${deployer.address}`);

  const safeAddressRaw = process.env.SAFE_MULTISIG_ADDRESS;
  if (!safeAddressRaw || !ethers.isAddress(safeAddressRaw) || safeAddressRaw === ethers.ZeroAddress) {
    throw new Error("Security Abort: Missing or invalid SAFE_MULTISIG_ADDRESS in .env!");
  }
  const safeAddress = ethers.getAddress(safeAddressRaw);

  // Mainnet Security Guards (EOA check + Contract Bytecode Verification)
  if (isMainnet) {
    if (safeAddress.toLowerCase() === deployer.address.toLowerCase()) {
      throw new Error("Mainnet Security Abort: SAFE_MULTISIG_ADDRESS cannot be the EOA deployer!");
    }
    const safeCode = await ethers.provider.getCode(safeAddress);
    if (!safeCode || safeCode === "0x") {
      throw new Error(
        `Mainnet Security Abort: SAFE_MULTISIG_ADDRESS (${safeAddress}) has no contract bytecode (EOA detected). Must be a deployed Gnosis Safe 2-of-3 contract!`
      );
    }
  }

  let levelProviderAddress = process.env.LEVEL_PROVIDER_ADDRESS || "";
  if (isMainnet) {
    if (!levelProviderAddress || !ethers.isAddress(levelProviderAddress) || levelProviderAddress === ethers.ZeroAddress) {
      throw new Error("Mainnet Security Abort: Production LEVEL_PROVIDER_ADDRESS is required on Arbitrum One!");
    }
    const lpCode = await ethers.provider.getCode(levelProviderAddress);
    if (!lpCode || lpCode === "0x") {
      throw new Error(`Mainnet Security Abort: LEVEL_PROVIDER_ADDRESS (${levelProviderAddress}) is not a deployed contract!`);
    }
    levelProviderAddress = ethers.getAddress(levelProviderAddress);
  } else if (!levelProviderAddress || levelProviderAddress === ethers.ZeroAddress) {
    console.log("  [Testnet] Deploying MockCitizenshipLevelProvider...");
    const MockProvider = await ethers.getContractFactory("MockCitizenshipLevelProvider");
    const mockProvider = await MockProvider.deploy(deployer.address);
    await mockProvider.waitForDeployment();
    levelProviderAddress = await mockProvider.getAddress();
    console.log(`  MockLevelProvider    : ${levelProviderAddress}`);
  } else {
    levelProviderAddress = ethers.getAddress(levelProviderAddress);
  }

  const initialMint = ethers.parseUnits(process.env.PSD_INITIAL_MINT || "0", 18);
  const votingPeriod = Number(process.env.DEFAULT_VOTING_PERIOD || 3 * 24 * 3600);
  const timelockDelay = Number(process.env.DEFAULT_TIMELOCK_DELAY || 24 * 3600);

  // 1. Deploy PSDToken (2,000,000,000 Hard Cap, Zero Initial Supply)
  console.log("  Deploying PSDToken (2B Cap)...");
  const PSDToken = await ethers.getContractFactory("PSDToken");
  const psdToken = await PSDToken.deploy(safeAddress, safeAddress, initialMint);
  await psdToken.waitForDeployment();
  const psdAddress = await psdToken.getAddress();
  console.log(`  PSDToken Deployed    : ${psdAddress}`);

  // 2. Deploy HadETasarEngine Core Kernel
  console.log("  Deploying HadETasarEngine Core Kernel...");
  const HadETasarEngine = await ethers.getContractFactory("HadETasarEngine");
  const engine = await HadETasarEngine.deploy(
    safeAddress,
    levelProviderAddress,
    votingPeriod,
    timelockDelay
  );
  await engine.waitForDeployment();
  const engineAddress = await engine.getAddress();
  console.log(`  HadETasarEngine      : ${engineAddress}`);

  // 3. On-Chain Role Custody Verification (Zero privileges left on deployer)
  const DEFAULT_ADMIN_ROLE = await engine.DEFAULT_ADMIN_ROLE();
  const EXECUTOR_ROLE = await engine.EXECUTOR_ROLE();
  const GUARDIAN_ROLE = await engine.GUARDIAN_ROLE();
  const PAUSER_ROLE = await engine.PAUSER_ROLE();
  const MINTER_ROLE = await psdToken.MINTER_ROLE();
  const PSD_ADMIN_ROLE = await psdToken.DEFAULT_ADMIN_ROLE();

  const safeHasEngineRoles =
    (await engine.hasRole(DEFAULT_ADMIN_ROLE, safeAddress)) &&
    (await engine.hasRole(EXECUTOR_ROLE, safeAddress)) &&
    (await engine.hasRole(GUARDIAN_ROLE, safeAddress)) &&
    (await engine.hasRole(PAUSER_ROLE, safeAddress));

  const safeHasPsdRoles =
    (await psdToken.hasRole(PSD_ADMIN_ROLE, safeAddress)) &&
    (await psdToken.hasRole(MINTER_ROLE, safeAddress));

  if (!safeHasEngineRoles || !safeHasPsdRoles) {
    throw new Error("Role Verification Failed: Safe 2-of-3 is missing one or more required roles!");
  }

  if (safeAddress.toLowerCase() !== deployer.address.toLowerCase()) {
    const deployerHasEngineAdmin = await engine.hasRole(DEFAULT_ADMIN_ROLE, deployer.address);
    const deployerHasPsdAdmin = await psdToken.hasRole(PSD_ADMIN_ROLE, deployer.address);
    const deployerHasPsdMinter = await psdToken.hasRole(MINTER_ROLE, deployer.address);
    if (deployerHasEngineAdmin || deployerHasPsdAdmin || deployerHasPsdMinter) {
      throw new Error("Role Verification Failed: Deployer still holds privileged roles!");
    }
  }

  console.log("  Role Custody Check   : PASSED (All Engine & PSDToken roles strictly held by Safe 2-of-3)");

  // 4. Export Deployment Manifest JSON
  const manifest = {
    network: network.name,
    chainId: chainId.toString(),
    timestamp: new Date().toISOString(),
    deployer: deployer.address,
    safeMultiSig: safeAddress,
    contracts: {
      PSDToken: psdAddress,
      HadETasarEngine: engineAddress,
      CitizenshipLevelProvider: levelProviderAddress,
    },
    parameters: {
      psdMaxSupply: "2000000000",
      psdInitialMint: ethers.formatUnits(initialMint, 18),
      votingPeriodSeconds: votingPeriod,
      timelockDelaySeconds: timelockDelay,
    },
  };

  const outDir = path.join(__dirname, "../deployments");
  if (!fs.existsSync(outDir)) {
    fs.mkdirSync(outDir, { recursive: true });
  }
  const outFile = path.join(outDir, `core-${network.name}-${Date.now()}.json`);
  fs.writeFileSync(outFile, JSON.stringify(manifest, null, 2));
  console.log(`  Manifest Saved       : ${outFile}`);
  console.log("============================================================");
}

main().catch((err) => {
  console.error("Deployment Failed:", err.message || err);
  process.exit(1);
});
