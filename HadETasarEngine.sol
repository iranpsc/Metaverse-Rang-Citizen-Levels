// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

// ============================================================================
// Minimal Standalone OpenZeppelin-Compatible Security & Math Modules
// Zero External or Relative Imports (Compiles offline in Remix & Hardhat)
// ============================================================================

abstract contract Context {
    function _msgSender() internal view virtual returns (address) {
        return msg.sender;
    }
}

abstract contract Pausable is Context {
    bool private _paused;

    event Paused(address account);
    event Unpaused(address account);

    error EnforcedPause();
    error ExpectedPause();

    modifier whenNotPaused() {
        if (_paused) revert EnforcedPause();
        _;
    }

    modifier whenPaused() {
        if (!_paused) revert ExpectedPause();
        _;
    }

    function paused() public view virtual returns (bool) {
        return _paused;
    }

    function _pause() internal virtual whenNotPaused {
        _paused = true;
        emit Paused(_msgSender());
    }

    function _unpause() internal virtual whenPaused {
        _paused = false;
        emit Unpaused(_msgSender());
    }
}

abstract contract ReentrancyGuard {
    uint256 private constant NOT_ENTERED = 1;
    uint256 private constant ENTERED = 2;
    uint256 private _status = NOT_ENTERED;

    error ReentrancyGuardReentrantCall();

    modifier nonReentrant() {
        if (_status == ENTERED) revert ReentrancyGuardReentrantCall();
        _status = ENTERED;
        _;
        _status = NOT_ENTERED;
    }
}

abstract contract AccessControl is Context {
    struct RoleData {
        mapping(address account => bool) hasRole;
        bytes32 adminRole;
    }

    mapping(bytes32 role => RoleData) private _roles;

    bytes32 public constant DEFAULT_ADMIN_ROLE = 0x00;

    event RoleAdminChanged(bytes32 indexed role, bytes32 indexed previousAdminRole, bytes32 indexed newAdminRole);
    event RoleGranted(bytes32 indexed role, address indexed account, address indexed sender);
    event RoleRevoked(bytes32 indexed role, address indexed account, address indexed sender);

    error AccessControlUnauthorizedAccount(address account, bytes32 neededRole);
    error AccessControlBadConfirmation();

    modifier onlyRole(bytes32 role) {
        _checkRole(role, _msgSender());
        _;
    }

    function hasRole(bytes32 role, address account) public view virtual returns (bool) {
        return _roles[role].hasRole[account];
    }

    function getRoleAdmin(bytes32 role) public view virtual returns (bytes32) {
        return _roles[role].adminRole;
    }

    function grantRole(bytes32 role, address account) public virtual onlyRole(getRoleAdmin(role)) {
        _grantRole(role, account);
    }

    function revokeRole(bytes32 role, address account) public virtual onlyRole(getRoleAdmin(role)) {
        _revokeRole(role, account);
    }

    function renounceRole(bytes32 role, address callerConfirmation) public virtual {
        if (callerConfirmation != _msgSender()) revert AccessControlBadConfirmation();
        _revokeRole(role, callerConfirmation);
    }

    function _checkRole(bytes32 role, address account) internal view virtual {
        if (!hasRole(role, account)) {
            revert AccessControlUnauthorizedAccount(account, role);
        }
    }

    function _grantRole(bytes32 role, address account) internal virtual returns (bool) {
        if (!hasRole(role, account)) {
            _roles[role].hasRole[account] = true;
            emit RoleGranted(role, account, _msgSender());
            return true;
        }
        return false;
    }

    function _revokeRole(bytes32 role, address account) internal virtual returns (bool) {
        if (hasRole(role, account)) {
            _roles[role].hasRole[account] = false;
            emit RoleRevoked(role, account, _msgSender());
            return true;
        }
        return false;
    }
}

library Math {
    function mulDiv(uint256 x, uint256 y, uint256 denominator) internal pure returns (uint256 result) {
        unchecked {
            uint256 prod0;
            uint256 prod1;
            assembly {
                let mm := mulmod(x, y, not(0))
                prod0 := mul(x, y)
                prod1 := sub(sub(mm, prod0), lt(mm, prod0))
            }
            if (prod1 == 0) {
                return prod0 / denominator;
            }
            require(denominator > prod1, "Math: mulDiv overflow");
            uint256 remainder;
            assembly {
                remainder := mulmod(x, y, denominator)
                prod1 := sub(prod1, gt(remainder, prod0))
                prod0 := sub(prod0, remainder)
            }
            uint256 twos = denominator & (~denominator + 1);
            assembly {
                denominator := div(denominator, twos)
                prod0 := div(prod0, twos)
                twos := add(div(sub(0, twos), twos), 1)
            }
            prod0 |= prod1 * twos;
            uint256 inverse = (3 * denominator) ^ 2;
            inverse *= 2 - denominator * inverse;
            inverse *= 2 - denominator * inverse;
            inverse *= 2 - denominator * inverse;
            inverse *= 2 - denominator * inverse;
            inverse *= 2 - denominator * inverse;
            inverse *= 2 - denominator * inverse;
            result = prod0 * inverse;
            return result;
        }
    }

    function sqrt(uint256 a) internal pure returns (uint256) {
        if (a == 0) return 0;
        uint256 result = 1 << (log2(a) >> 1);
        unchecked {
            result = (result + a / result) >> 1;
            result = (result + a / result) >> 1;
            result = (result + a / result) >> 1;
            result = (result + a / result) >> 1;
            result = (result + a / result) >> 1;
            result = (result + a / result) >> 1;
            result = (result + a / result) >> 1;
            uint256 roundedDownResult = a / result;
            return result >= roundedDownResult ? roundedDownResult : result;
        }
    }

    function log2(uint256 value) internal pure returns (uint256) {
        uint256 result = 0;
        unchecked {
            if (value >> 128 > 0) { value >>= 128; result += 128; }
            if (value >> 64 > 0) { value >>= 64; result += 64; }
            if (value >> 32 > 0) { value >>= 32; result += 32; }
            if (value >> 16 > 0) { value >>= 16; result += 16; }
            if (value >> 8 > 0) { value >>= 8; result += 8; }
            if (value >> 4 > 0) { value >>= 4; result += 4; }
            if (value >> 2 > 0) { value >>= 2; result += 2; }
            if (value >> 1 > 0) { result += 1; }
        }
        return result;
    }
}

// ============================================================================
// Layer 1 & Modular Plugin Interfaces (MR-GOV-SPEC-001 Core Kernel)
// ============================================================================

interface ICitizenshipLevelProvider {
    function getCitizenLevel(address user) external view returns (uint8);
}

interface IProposalRuleHook {
    function resolveVotingPeriod(
        address proposer,
        uint8 proposerLevel,
        uint8 targetLevel,
        bool isSettlementLiberation,
        uint256 settlementRadiusMeters,
        uint256 requestedVotingPeriod
    ) external view returns (uint256);

    function onProposalCreated(
        uint256 proposalId,
        address proposer,
        uint8 proposerLevel,
        uint8 targetLevel,
        bool isSettlementLiberation,
        uint256 settlementRadiusMeters,
        uint256 multiplierBps
    ) external;

    function onVoteCast(
        uint256 proposalId,
        address voter,
        uint8 voterLevel,
        bool support,
        uint256 amountConsumedScaled,
        uint256 effectiveImpactScaled
    ) external;

    function onProposalExecuted(
        uint256 proposalId,
        address executor,
        bool isSettlementLiberation,
        uint256 settlementRadiusMeters
    ) external;
}

interface IQuorumCalculator {
    function calculateQuorum(
        uint8 proposerLevel,
        uint8 targetLevel,
        bool isSettlementLiberation,
        uint256 baseQuorumScaled
    ) external view returns (uint256);
}

interface IHadETasarMarket {
    function onLeaseSettled(
        address lessor,
        address lessee,
        uint256 amountScaled,
        uint256 expiresAt
    ) external;
}

interface IJudicialModule {
    function onAppealResolved(address citizen, bool unfrozen, uint256 newPenaltyBps) external;
}

// ============================================================================
// HadETasarEngine Core Kernel v2.4 — Stack-Safe Production Freeze
// ============================================================================

contract HadETasarEngine is AccessControl, Pausable, ReentrancyGuard {
    bytes32 public constant EXECUTOR_ROLE = keccak256("EXECUTOR_ROLE");
    bytes32 public constant GUARDIAN_ROLE = keccak256("GUARDIAN_ROLE");
    bytes32 public constant PAUSER_ROLE = keccak256("PAUSER_ROLE");
    bytes32 public constant MARKET_ROLE = keccak256("MARKET_ROLE");
    bytes32 public constant JUDICIAL_ROLE = keccak256("JUDICIAL_ROLE");

    uint256 public constant SCALE = 1e6;
    uint256 public constant BPS_DENOMINATOR = 10_000;
    uint256 public constant MAX_MULTIPLIER_BPS = 50_000; // 5.0x max

    uint256 public constant COOLDOWN_SECONDS = 60;
    uint256 public constant GUEST_COOLDOWN_SECONDS = 86_400;
    uint256 public constant RECHARGE_CYCLE_SECONDS = 86_400;
    uint256 public constant RECHARGE_CYCLE_MINUTES = 1_440;

    uint256 public constant MIN_SETTLEMENT_RADIUS = 66;
    uint256 public constant MAX_SETTLEMENT_RADIUS = 696;

    uint256 public constant MIN_VOTING_PERIOD = 1 hours;
    uint256 public constant MAX_VOTING_PERIOD = 60 days;
    uint256 public constant MIN_TIMELOCK_DELAY = 1 hours;
    uint256 public constant MAX_TIMELOCK_DELAY = 30 days;
    uint256 public constant MAX_LEASE_DURATION = 60 days;

    uint256 public constant MAX_ACTIVE_LEASES = 16;
    uint8 public constant MAX_TIER = 13;

    uint256[14] private _tierMaxCapacity = [
        1 * SCALE,      // Level 0: Non-Citizen (Guest)
        1 * SCALE,      // Level 1: Newcomer
        3 * SCALE,      // Level 2: Journalist
        8 * SCALE,      // Level 3: Contributor
        18 * SCALE,     // Level 4: Developer
        36 * SCALE,     // Level 5: Inspector
        76 * SCALE,     // Level 6: Merchant
        166 * SCALE,    // Level 7: Lawyer
        366 * SCALE,    // Level 8: City Council
        796 * SCALE,    // Level 9: Mayor
        1_696 * SCALE,  // Level 10: Governor
        3_696 * SCALE,  // Level 11: Judge L1
        7_896 * SCALE,  // Level 12: Judge L2
        16_896 * SCALE  // Level 13: Judge L3 (Dadgozar)
    ];

    struct CitizenAccount {
        uint256 storedBalanceScaled;
        uint256 lastUpdate;
        uint256 lastActionAt;
        uint256 depletedAt;
        bool initialized;
        bool frozen;
        uint256 penaltyBps;
    }

    struct LeaseTranche {
        uint256 amountScaled;
        uint256 expiresAt;
    }

    struct Proposal {
        uint256 id;
        address proposer;
        uint8 proposerLevel;
        uint8 targetLevel;
        uint256 multiplierBps;
        uint256 quorumRequiredScaled;
        uint256 forVotesScaled;
        uint256 againstVotesScaled;
        uint256 createdAt;
        uint256 votingEndsAt;
        uint256 executableAt;
        bool isSettlementLiberation;
        uint256 settlementRadiusMeters;
        bool executed;
    }

    // Internal memory structs to prevent Stack Too Deep without requiring viaIR
    struct ProposalDraft {
        address proposer;
        uint8 proposerLevel;
        uint8 targetLevel;
        uint256 multiplierBps;
        uint256 quorumRequiredScaled;
        uint256 votingPeriod;
        bool isSettlementLiberation;
        uint256 settlementRadiusMeters;
    }

    struct VoteContext {
        uint256 proposalId;
        address voter;
        uint8 voterLevel;
        bool support;
        uint256 amountConsumedScaled;
        uint256 leasedUsedScaled;
        uint256 nativeUsedScaled;
        uint256 effectiveImpactScaled;
        uint256 remainingNativeScaled;
    }

    ICitizenshipLevelProvider public levelProvider;
    IProposalRuleHook public proposalRuleHook;
    IQuorumCalculator public quorumCalculator;
    address public marketModule;
    address public judicialModule;

    uint256 public defaultVotingPeriod;
    uint256 public defaultTimelockDelay;
    uint256 public proposalCount;

    mapping(address => CitizenAccount) private _accounts;
    mapping(address => LeaseTranche[]) private _leaseTranches;
    mapping(uint256 => Proposal) private _proposals;
    mapping(uint256 => mapping(address => bool)) public hasVoted;

    event LevelProviderUpdated(address indexed previousProvider, address indexed newProvider);
    event ProposalRuleHookUpdated(address indexed previousHook, address indexed newHook);
    event QuorumCalculatorUpdated(address indexed previousCalculator, address indexed newCalculator);
    event MarketModuleUpdated(address indexed previousModule, address indexed newModule);
    event JudicialModuleUpdated(address indexed previousModule, address indexed newModule);
    event GovernanceDelaysUpdated(uint256 votingPeriod, uint256 timelockDelay);

    event ProposalCreated(
        uint256 indexed proposalId,
        address indexed proposer,
        uint8 proposerLevel,
        uint8 targetLevel,
        uint256 multiplierBps,
        uint256 quorumRequiredScaled,
        uint256 votingEndsAt,
        uint256 executableAt,
        bool isSettlementLiberation,
        uint256 settlementRadiusMeters
    );

    event HadETasarConsumed(
        uint256 indexed proposalId,
        address indexed voter,
        uint8 voterLevel,
        bool support,
        uint256 amountConsumedScaled,
        uint256 leasedUsedScaled,
        uint256 nativeUsedScaled,
        uint256 effectiveImpactScaled,
        uint256 remainingNativeScaled
    );

    event ProposalExecuted(uint256 indexed proposalId, address indexed executor);
    event CitizenFreezeUpdated(address indexed citizen, bool frozen, address indexed actor);
    event CitizenPenaltyUpdated(address indexed citizen, uint256 penaltyBps, address indexed actor);
    event CapacityLeased(
        address indexed lessor,
        address indexed lessee,
        uint256 addedScaled,
        uint256 totalLeasedScaled,
        uint256 expiresAt
    );
    event LeaseRevoked(address indexed lessee, uint256 revokedScaled);

    error ZeroAddress();
    error InvalidCitizenLevel(uint8 level);
    error NonCitizenCannotPropose();
    error NonCitizenCannotLease();
    error CitizenFrozen(address citizen);
    error CooldownActive(uint256 nextAllowedTimestamp);
    error InsufficientHadETasar(uint256 availableScaled, uint256 requiredScaled);
    error ZeroAmount();
    error SelfLeaseNotAllowed();
    error InvalidMultiplier(uint256 multiplierBps);
    error InvalidQuorum();
    error InvalidPenaltyBps(uint256 penaltyBps);
    error InvalidDelayBounds();
    error InvalidLeaseDuration();
    error MaxActiveLeasesReached(uint256 maxLeases);
    error UnauthorizedTargetLevel(uint8 proposerLevel, uint8 targetLevel);
    error DadgozarOnly(uint8 actualLevel);
    error InvalidSettlementRadius(uint256 radiusMeters);
    error ProposalNotFound(uint256 proposalId);
    error AlreadyVoted(uint256 proposalId, address voter);
    error VotingEnded(uint256 proposalId);
    error TimelockNotExpired(uint256 executableAt);
    error ProposalAlreadyExecuted(uint256 proposalId);
    error QuorumNotReached(uint256 totalVotesScaled, uint256 quorumRequiredScaled);
    error ProposalDefeated(uint256 forVotesScaled, uint256 againstVotesScaled);

    constructor(
        address safeAdmin_,
        address levelProvider_,
        uint256 votingPeriod_,
        uint256 timelockDelay_
    ) {
        if (safeAdmin_ == address(0) || levelProvider_ == address(0)) revert ZeroAddress();
        if (
            votingPeriod_ < MIN_VOTING_PERIOD ||
            votingPeriod_ > MAX_VOTING_PERIOD ||
            timelockDelay_ < MIN_TIMELOCK_DELAY ||
            timelockDelay_ > MAX_TIMELOCK_DELAY
        ) {
            revert InvalidDelayBounds();
        }

        _grantRole(DEFAULT_ADMIN_ROLE, safeAdmin_);
        _grantRole(EXECUTOR_ROLE, safeAdmin_);
        _grantRole(GUARDIAN_ROLE, safeAdmin_);
        _grantRole(PAUSER_ROLE, safeAdmin_);

        levelProvider = ICitizenshipLevelProvider(levelProvider_);
        defaultVotingPeriod = votingPeriod_;
        defaultTimelockDelay = timelockDelay_;

        emit LevelProviderUpdated(address(0), levelProvider_);
        emit GovernanceDelaysUpdated(votingPeriod_, timelockDelay_);
    }

    // ========================================================================
    // Admin & Plugin Management (Gnosis Safe 2-of-3)
    // ========================================================================

    function setLevelProvider(address newProvider) external onlyRole(DEFAULT_ADMIN_ROLE) {
        if (newProvider == address(0)) revert ZeroAddress();
        address prev = address(levelProvider);
        levelProvider = ICitizenshipLevelProvider(newProvider);
        emit LevelProviderUpdated(prev, newProvider);
    }

    function setProposalRuleHook(address newHook) external onlyRole(DEFAULT_ADMIN_ROLE) {
        address prev = address(proposalRuleHook);
        proposalRuleHook = IProposalRuleHook(newHook);
        emit ProposalRuleHookUpdated(prev, newHook);
    }

    function setQuorumCalculator(address newCalculator) external onlyRole(DEFAULT_ADMIN_ROLE) {
        address prev = address(quorumCalculator);
        quorumCalculator = IQuorumCalculator(newCalculator);
        emit QuorumCalculatorUpdated(prev, newCalculator);
    }

    function setMarketModule(address newMarket) external onlyRole(DEFAULT_ADMIN_ROLE) {
        address prev = marketModule;
        if (prev != address(0)) {
            _revokeRole(MARKET_ROLE, prev);
        }
        marketModule = newMarket;
        if (newMarket != address(0)) {
            _grantRole(MARKET_ROLE, newMarket);
        }
        emit MarketModuleUpdated(prev, newMarket);
    }

    function setJudicialModule(address newJudicial) external onlyRole(DEFAULT_ADMIN_ROLE) {
        address prev = judicialModule;
        if (prev != address(0)) {
            _revokeRole(JUDICIAL_ROLE, prev);
        }
        judicialModule = newJudicial;
        if (newJudicial != address(0)) {
            _grantRole(JUDICIAL_ROLE, newJudicial);
        }
        emit JudicialModuleUpdated(prev, newJudicial);
    }

    function setGovernanceDelays(uint256 votingPeriod_, uint256 timelockDelay_) external onlyRole(DEFAULT_ADMIN_ROLE) {
        if (
            votingPeriod_ < MIN_VOTING_PERIOD ||
            votingPeriod_ > MAX_VOTING_PERIOD ||
            timelockDelay_ < MIN_TIMELOCK_DELAY ||
            timelockDelay_ > MAX_TIMELOCK_DELAY
        ) {
            revert InvalidDelayBounds();
        }
        defaultVotingPeriod = votingPeriod_;
        defaultTimelockDelay = timelockDelay_;
        emit GovernanceDelaysUpdated(votingPeriod_, timelockDelay_);
    }

    function pause() external onlyRole(PAUSER_ROLE) {
        _pause();
    }

    function unpause() external onlyRole(PAUSER_ROLE) {
        _unpause();
    }

    // ========================================================================
    // Guardian & Judicial Functions
    // ========================================================================

    function setCitizenFreeze(address citizen, bool frozen) external onlyRole(GUARDIAN_ROLE) {
        if (citizen == address(0)) revert ZeroAddress();
        _accounts[citizen].frozen = frozen;
        emit CitizenFreezeUpdated(citizen, frozen, _msgSender());
    }

    function judicialUnfreeze(address citizen) external onlyRole(JUDICIAL_ROLE) {
        if (citizen == address(0)) revert ZeroAddress();
        _accounts[citizen].frozen = false;
        emit CitizenFreezeUpdated(citizen, false, _msgSender());
    }

    function judicialSetPenalty(address citizen, uint256 penaltyBps) external onlyRole(JUDICIAL_ROLE) {
        if (citizen == address(0)) revert ZeroAddress();
        if (penaltyBps > BPS_DENOMINATOR) revert InvalidPenaltyBps(penaltyBps);
        _accounts[citizen].penaltyBps = penaltyBps;
        emit CitizenPenaltyUpdated(citizen, penaltyBps, _msgSender());
    }

    // ========================================================================
    // Market Lease Functions (Anti-Double-Spend Deduction + Bounded Tranches)
    // ========================================================================

    function marketLeaseCapacity(
        address lessor,
        address lessee,
        uint256 amountScaled,
        uint256 durationSeconds
    ) external onlyRole(MARKET_ROLE) whenNotPaused nonReentrant {
        if (lessor == address(0) || lessee == address(0)) revert ZeroAddress();
        if (lessor == lessee) revert SelfLeaseNotAllowed();
        if (amountScaled == 0) revert ZeroAmount();
        if (durationSeconds == 0 || durationSeconds > MAX_LEASE_DURATION) {
            revert InvalidLeaseDuration();
        }
        if (_accounts[lessor].frozen) revert CitizenFrozen(lessor);
        if (_accounts[lessee].frozen) revert CitizenFrozen(lessee);

        {
            uint8 lessorLevel = _validatedLevel(lessor);
            uint8 lesseeLevel = _validatedLevel(lessee);
            if (lessorLevel == 0 || lesseeLevel == 0) revert NonCitizenCannotLease();

            uint256 lessorNative = _computeNativeCapacity(lessor, lessorLevel);
            if (lessorNative < amountScaled) {
                revert InsufficientHadETasar(lessorNative, amountScaled);
            }

            // Deduct leased amount from lessor's native capacity to prevent double-spending
            CitizenAccount storage lessorAcct = _accounts[lessor];
            uint256 remainingLessorNative = lessorNative - amountScaled;

            lessorAcct.initialized = true;
            lessorAcct.storedBalanceScaled = remainingLessorNative;
            lessorAcct.lastUpdate = block.timestamp;
            lessorAcct.depletedAt = remainingLessorNative == 0 ? block.timestamp : 0;
        }

        _pruneExpiredLeases(lessee);

        LeaseTranche[] storage tranches = _leaseTranches[lessee];
        if (tranches.length >= MAX_ACTIVE_LEASES) {
            revert MaxActiveLeasesReached(MAX_ACTIVE_LEASES);
        }

        uint256 expiresAt = block.timestamp + durationSeconds;
        tranches.push(LeaseTranche({
            amountScaled: amountScaled,
            expiresAt: expiresAt
        }));

        uint256 totalLeased = getLeasedHadETasar(lessee);
        emit CapacityLeased(lessor, lessee, amountScaled, totalLeased, expiresAt);
    }

    function marketRevokeLease(address lessee) external onlyRole(MARKET_ROLE) nonReentrant {
        if (lessee == address(0)) revert ZeroAddress();
        uint256 revoked = getLeasedHadETasar(lessee);
        delete _leaseTranches[lessee];
        emit LeaseRevoked(lessee, revoked);
    }

    // ========================================================================
    // Proposals & Governance Lifecycle (Supports Default & Custom 30d-60d Periods)
    // ========================================================================

    function createProposal(
        uint8 targetLevel,
        uint256 multiplierBps,
        uint256 baseQuorumScaled
    ) external whenNotPaused nonReentrant returns (uint256 proposalId) {
        return _createStandardProposal(targetLevel, multiplierBps, baseQuorumScaled, 0);
    }

    function createProposal(
        uint8 targetLevel,
        uint256 multiplierBps,
        uint256 baseQuorumScaled,
        uint256 customVotingPeriod
    ) external whenNotPaused nonReentrant returns (uint256 proposalId) {
        return _createStandardProposal(targetLevel, multiplierBps, baseQuorumScaled, customVotingPeriod);
    }

    function createSettlementLiberationProposal(
        uint256 settlementRadiusMeters,
        uint256 multiplierBps,
        uint256 baseQuorumScaled
    ) external whenNotPaused nonReentrant returns (uint256 proposalId) {
        return _createSettlementProposal(settlementRadiusMeters, multiplierBps, baseQuorumScaled, 0);
    }

    function createSettlementLiberationProposal(
        uint256 settlementRadiusMeters,
        uint256 multiplierBps,
        uint256 baseQuorumScaled,
        uint256 customVotingPeriod
    ) external whenNotPaused nonReentrant returns (uint256 proposalId) {
        return _createSettlementProposal(settlementRadiusMeters, multiplierBps, baseQuorumScaled, customVotingPeriod);
    }

    function castVote(
        uint256 proposalId,
        bool support,
        uint256 amountToConsumeScaled
    ) external whenNotPaused nonReentrant {
        if (amountToConsumeScaled == 0) revert ZeroAmount();

        Proposal storage prop = _proposals[proposalId];
        if (prop.id == 0) revert ProposalNotFound(proposalId);
        if (block.timestamp >= prop.votingEndsAt) revert VotingEnded(proposalId);

        VoteContext memory ctx;
        ctx.proposalId = proposalId;
        ctx.voter = _msgSender();
        ctx.support = support;
        ctx.amountConsumedScaled = amountToConsumeScaled;

        if (hasVoted[proposalId][ctx.voter]) revert AlreadyVoted(proposalId, ctx.voter);

        ctx.voterLevel = _validateVoteEligibility(ctx.voter);
        (ctx.leasedUsedScaled, ctx.nativeUsedScaled, ctx.remainingNativeScaled) = _consumeCapacity(
            ctx.voter,
            ctx.voterLevel,
            amountToConsumeScaled
        );

        hasVoted[proposalId][ctx.voter] = true;
        ctx.effectiveImpactScaled = _recordVote(prop, ctx.voter, support, amountToConsumeScaled);

        _emitAndNotifyVote(ctx);
    }

    function executeProposal(uint256 proposalId) external onlyRole(EXECUTOR_ROLE) whenNotPaused nonReentrant {
        Proposal storage prop = _proposals[proposalId];
        if (prop.id == 0) revert ProposalNotFound(proposalId);
        if (prop.executed) revert ProposalAlreadyExecuted(proposalId);
        if (block.timestamp < prop.executableAt) revert TimelockNotExpired(prop.executableAt);

        uint256 totalVotes = prop.forVotesScaled + prop.againstVotesScaled;
        if (totalVotes < prop.quorumRequiredScaled) {
            revert QuorumNotReached(totalVotes, prop.quorumRequiredScaled);
        }
        if (prop.forVotesScaled <= prop.againstVotesScaled) {
            revert ProposalDefeated(prop.forVotesScaled, prop.againstVotesScaled);
        }

        prop.executed = true;
        emit ProposalExecuted(proposalId, _msgSender());

        if (address(proposalRuleHook) != address(0)) {
            proposalRuleHook.onProposalExecuted(
                proposalId,
                _msgSender(),
                prop.isSettlementLiberation,
                prop.settlementRadiusMeters
            );
        }
    }

    // ========================================================================
    // Internal Helpers (Stack-Safe without viaIR)
    // ========================================================================

    function _createStandardProposal(
        uint8 targetLevel,
        uint256 multiplierBps,
        uint256 baseQuorumScaled,
        uint256 customVotingPeriod
    ) internal returns (uint256 proposalId) {
        ProposalDraft memory draft;
        draft.proposer = _msgSender();
        if (_accounts[draft.proposer].frozen) revert CitizenFrozen(draft.proposer);

        draft.proposerLevel = _validatedLevel(draft.proposer);
        if (draft.proposerLevel == 0) revert NonCitizenCannotPropose();
        if (targetLevel > MAX_TIER) revert InvalidCitizenLevel(targetLevel);
        if (targetLevel > draft.proposerLevel) revert UnauthorizedTargetLevel(draft.proposerLevel, targetLevel);
        if (multiplierBps == 0 || multiplierBps > MAX_MULTIPLIER_BPS) {
            revert InvalidMultiplier(multiplierBps);
        }

        draft.targetLevel = targetLevel;
        draft.multiplierBps = multiplierBps;
        draft.votingPeriod = _resolveVotingPeriod(draft, customVotingPeriod);
        draft.quorumRequiredScaled = _resolveQuorum(
            draft.proposerLevel,
            targetLevel,
            false,
            baseQuorumScaled
        );
        if (draft.quorumRequiredScaled == 0) revert InvalidQuorum();

        proposalId = _storeProposal(draft);
        _notifyProposalCreated(proposalId, draft);
    }

    function _createSettlementProposal(
        uint256 settlementRadiusMeters,
        uint256 multiplierBps,
        uint256 baseQuorumScaled,
        uint256 customVotingPeriod
    ) internal returns (uint256 proposalId) {
        ProposalDraft memory draft;
        draft.proposer = _msgSender();
        if (_accounts[draft.proposer].frozen) revert CitizenFrozen(draft.proposer);

        draft.proposerLevel = _validatedLevel(draft.proposer);
        if (draft.proposerLevel != MAX_TIER) revert DadgozarOnly(draft.proposerLevel);
        if (
            settlementRadiusMeters < MIN_SETTLEMENT_RADIUS ||
            settlementRadiusMeters > MAX_SETTLEMENT_RADIUS
        ) {
            revert InvalidSettlementRadius(settlementRadiusMeters);
        }
        if (multiplierBps == 0 || multiplierBps > MAX_MULTIPLIER_BPS) {
            revert InvalidMultiplier(multiplierBps);
        }

        draft.targetLevel = MAX_TIER;
        draft.multiplierBps = multiplierBps;
        draft.isSettlementLiberation = true;
        draft.settlementRadiusMeters = settlementRadiusMeters;
        draft.votingPeriod = _resolveVotingPeriod(draft, customVotingPeriod);
        draft.quorumRequiredScaled = _resolveQuorum(
            draft.proposerLevel,
            MAX_TIER,
            true,
            baseQuorumScaled
        );
        if (draft.quorumRequiredScaled == 0) revert InvalidQuorum();

        proposalId = _storeProposal(draft);
        _notifyProposalCreated(proposalId, draft);
    }

    function _resolveVotingPeriod(
        ProposalDraft memory draft,
        uint256 customVotingPeriod
    ) internal view returns (uint256 resolvedPeriod) {
        resolvedPeriod = customVotingPeriod == 0 ? defaultVotingPeriod : customVotingPeriod;

        if (address(proposalRuleHook) != address(0)) {
            uint256 hookPeriod = proposalRuleHook.resolveVotingPeriod(
                draft.proposer,
                draft.proposerLevel,
                draft.targetLevel,
                draft.isSettlementLiberation,
                draft.settlementRadiusMeters,
                resolvedPeriod
            );
            if (hookPeriod != 0) {
                resolvedPeriod = hookPeriod;
            }
        }

        if (resolvedPeriod < MIN_VOTING_PERIOD || resolvedPeriod > MAX_VOTING_PERIOD) {
            revert InvalidDelayBounds();
        }
    }

    function _storeProposal(ProposalDraft memory draft) internal returns (uint256 proposalId) {
        proposalId = ++proposalCount;
        Proposal storage prop = _proposals[proposalId];
        prop.id = proposalId;
        prop.proposer = draft.proposer;
        prop.proposerLevel = draft.proposerLevel;
        prop.targetLevel = draft.targetLevel;
        prop.multiplierBps = draft.multiplierBps;
        prop.quorumRequiredScaled = draft.quorumRequiredScaled;
        prop.createdAt = block.timestamp;
        prop.votingEndsAt = block.timestamp + draft.votingPeriod;
        prop.executableAt = prop.votingEndsAt + defaultTimelockDelay;
        prop.isSettlementLiberation = draft.isSettlementLiberation;
        prop.settlementRadiusMeters = draft.settlementRadiusMeters;

        _emitProposalCreated(proposalId);
    }

    function _emitProposalCreated(uint256 proposalId) internal {
        Proposal storage prop = _proposals[proposalId];
        emit ProposalCreated(
            proposalId,
            prop.proposer,
            prop.proposerLevel,
            prop.targetLevel,
            prop.multiplierBps,
            prop.quorumRequiredScaled,
            prop.votingEndsAt,
            prop.executableAt,
            prop.isSettlementLiberation,
            prop.settlementRadiusMeters
        );
    }

    function _notifyProposalCreated(uint256 proposalId, ProposalDraft memory draft) internal {
        if (address(proposalRuleHook) != address(0)) {
            proposalRuleHook.onProposalCreated(
                proposalId,
                draft.proposer,
                draft.proposerLevel,
                draft.targetLevel,
                draft.isSettlementLiberation,
                draft.settlementRadiusMeters,
                draft.multiplierBps
            );
        }
    }

    function _emitAndNotifyVote(VoteContext memory ctx) internal {
        emit HadETasarConsumed(
            ctx.proposalId,
            ctx.voter,
            ctx.voterLevel,
            ctx.support,
            ctx.amountConsumedScaled,
            ctx.leasedUsedScaled,
            ctx.nativeUsedScaled,
            ctx.effectiveImpactScaled,
            ctx.remainingNativeScaled
        );

        if (address(proposalRuleHook) != address(0)) {
            proposalRuleHook.onVoteCast(
                ctx.proposalId,
                ctx.voter,
                ctx.voterLevel,
                ctx.support,
                ctx.amountConsumedScaled,
                ctx.effectiveImpactScaled
            );
        }
    }

    function _validateVoteEligibility(address voter) internal view returns (uint8 voterLevel) {
        CitizenAccount storage acct = _accounts[voter];
        if (acct.frozen) revert CitizenFrozen(voter);

        voterLevel = _validatedLevel(voter);
        if (acct.lastActionAt != 0) {
            uint256 cooldown = voterLevel == 0 ? GUEST_COOLDOWN_SECONDS : COOLDOWN_SECONDS;
            uint256 nextAllowed = acct.lastActionAt + cooldown;
            if (block.timestamp < nextAllowed) {
                revert CooldownActive(nextAllowed);
            }
        }
    }

    function _consumeCapacity(
        address voter,
        uint8 voterLevel,
        uint256 amountToConsumeScaled
    ) internal returns (uint256 leasedUsed, uint256 nativeUsed, uint256 remainingNative) {
        _pruneExpiredLeases(voter);

        uint256 availableNative = _computeNativeCapacity(voter, voterLevel);
        uint256 availableLeased = getLeasedHadETasar(voter);

        uint256 totalAvailable = availableLeased + availableNative;
        if (totalAvailable < amountToConsumeScaled) {
            revert InsufficientHadETasar(totalAvailable, amountToConsumeScaled);
        }

        if (availableLeased >= amountToConsumeScaled) {
            leasedUsed = amountToConsumeScaled;
            _consumeLeasedTranches(voter, amountToConsumeScaled);
        } else {
            leasedUsed = availableLeased;
            if (availableLeased > 0) {
                delete _leaseTranches[voter];
            }
            nativeUsed = amountToConsumeScaled - availableLeased;
        }

        CitizenAccount storage acct = _accounts[voter];
        remainingNative = availableNative - nativeUsed;
        acct.lastActionAt = block.timestamp;

        if (nativeUsed > 0) {
            acct.initialized = true;
            acct.storedBalanceScaled = remainingNative;
            acct.lastUpdate = block.timestamp;
            acct.depletedAt = remainingNative == 0 ? block.timestamp : 0;
        }
    }

    function _pruneExpiredLeases(address citizen) internal {
        LeaseTranche[] storage tranches = _leaseTranches[citizen];
        uint256 i = 0;
        while (i < tranches.length) {
            if (tranches[i].expiresAt <= block.timestamp || tranches[i].amountScaled == 0) {
                tranches[i] = tranches[tranches.length - 1];
                tranches.pop();
            } else {
                unchecked {
                    ++i;
                }
            }
        }
    }

    function _consumeLeasedTranches(address citizen, uint256 amountToConsume) internal {
        LeaseTranche[] storage tranches = _leaseTranches[citizen];
        uint256 remaining = amountToConsume;

        // Consume earliest-expiring lease tranches first so older leases never inherit later expiries
        while (remaining > 0 && tranches.length > 0) {
            uint256 earliestIdx = 0;
            uint256 earliestExpiry = tranches[0].expiresAt;

            for (uint256 i = 1; i < tranches.length; ) {
                if (tranches[i].expiresAt < earliestExpiry) {
                    earliestExpiry = tranches[i].expiresAt;
                    earliestIdx = i;
                }
                unchecked {
                    ++i;
                }
            }

            uint256 trancheAmt = tranches[earliestIdx].amountScaled;
            if (trancheAmt <= remaining) {
                remaining -= trancheAmt;
                tranches[earliestIdx] = tranches[tranches.length - 1];
                tranches.pop();
            } else {
                tranches[earliestIdx].amountScaled = trancheAmt - remaining;
                remaining = 0;
            }
        }
    }

    function _recordVote(
        Proposal storage prop,
        address voter,
        bool support,
        uint256 amountConsumedScaled
    ) internal returns (uint256 effectiveImpact) {
        uint256 baseImpact = Math.mulDiv(amountConsumedScaled, prop.multiplierBps, BPS_DENOMINATOR);
        uint256 penalty = _accounts[voter].penaltyBps;
        effectiveImpact = penalty == 0
            ? baseImpact
            : Math.mulDiv(baseImpact, BPS_DENOMINATOR - penalty, BPS_DENOMINATOR);

        if (support) {
            prop.forVotesScaled += effectiveImpact;
        } else {
            prop.againstVotesScaled += effectiveImpact;
        }
    }

    function _resolveQuorum(
        uint8 proposerLevel,
        uint8 targetLevel,
        bool isSettlementLiberation,
        uint256 baseQuorumScaled
    ) internal view returns (uint256) {
        if (address(quorumCalculator) != address(0)) {
            return quorumCalculator.calculateQuorum(
                proposerLevel,
                targetLevel,
                isSettlementLiberation,
                baseQuorumScaled
            );
        }
        return baseQuorumScaled;
    }

    function _computeNativeCapacity(address citizen, uint8 level) internal view returns (uint256) {
        uint256 maxCap = _tierMaxCapacity[level];
        CitizenAccount storage acct = _accounts[citizen];

        if (!acct.initialized) {
            return maxCap;
        }

        uint256 current = acct.storedBalanceScaled > maxCap ? maxCap : acct.storedBalanceScaled;
        if (current == maxCap) {
            return maxCap;
        }

        if (acct.depletedAt != 0) {
            uint256 elapsedMinutes = (block.timestamp - acct.depletedAt) / 60;
            if (elapsedMinutes == 0) return current;
            // slither-disable-next-line divide-before-multiply
            uint256 recovered = (elapsedMinutes * maxCap) / RECHARGE_CYCLE_MINUTES;
            uint256 total = current + recovered;
            return total > maxCap ? maxCap : total;
        } else {
            uint256 elapsedSeconds = block.timestamp - acct.lastUpdate;
            if (elapsedSeconds == 0) return current;
            uint256 recovered = Math.mulDiv(maxCap, elapsedSeconds, RECHARGE_CYCLE_SECONDS);
            uint256 total = current + recovered;
            return total > maxCap ? maxCap : total;
        }
    }

    function _validatedLevel(address user) internal view returns (uint8 level) {
        level = levelProvider.getCitizenLevel(user);
        if (level > MAX_TIER) revert InvalidCitizenLevel(level);
    }

    // ========================================================================
    // View Functions
    // ========================================================================

    function getTierMaxCapacity(uint8 level) external view returns (uint256) {
        if (level > MAX_TIER) revert InvalidCitizenLevel(level);
        return _tierMaxCapacity[level];
    }

    function getNativeHadETasar(address citizen) public view returns (uint256) {
        uint8 level = _validatedLevel(citizen);
        return _computeNativeCapacity(citizen, level);
    }

    function getLeasedHadETasar(address citizen) public view returns (uint256 totalLeased) {
        LeaseTranche[] storage tranches = _leaseTranches[citizen];
        for (uint256 i = 0; i < tranches.length; ) {
            if (tranches[i].expiresAt > block.timestamp) {
                totalLeased += tranches[i].amountScaled;
            }
            unchecked {
                ++i;
            }
        }
    }

    function getActiveLeaseCount(address citizen) external view returns (uint256 count) {
        LeaseTranche[] storage tranches = _leaseTranches[citizen];
        for (uint256 i = 0; i < tranches.length; ) {
            if (tranches[i].expiresAt > block.timestamp && tranches[i].amountScaled > 0) {
                ++count;
            }
            unchecked {
                ++i;
            }
        }
    }

    function getLeaseTranche(address citizen, uint256 index) external view returns (uint256 amountScaled, uint256 expiresAt) {
        LeaseTranche storage tranche = _leaseTranches[citizen][index];
        return (tranche.amountScaled, tranche.expiresAt);
    }

    function getCurrentHadETasar(address citizen) external view returns (uint256) {
        return getNativeHadETasar(citizen) + getLeasedHadETasar(citizen);
    }

    function getProposal(uint256 proposalId) external view returns (Proposal memory) {
        if (_proposals[proposalId].id == 0) revert ProposalNotFound(proposalId);
        return _proposals[proposalId];
    }

    function isCitizenFrozen(address citizen) external view returns (bool) {
        return _accounts[citizen].frozen;
    }

    function getPenaltyBps(address citizen) external view returns (uint256) {
        return _accounts[citizen].penaltyBps;
    }

    function calculateQuadraticWeight(uint256 stakeAmount) external pure returns (uint256) {
        return Math.sqrt(stakeAmount);
    }
}
