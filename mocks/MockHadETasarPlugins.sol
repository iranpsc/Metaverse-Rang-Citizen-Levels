// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

// ============================================================================
// Standalone Mock Plugins (Zero External or Relative Imports)
// 100% ABI-Compatible with HadETasarEngine v2.4 & IHadETasarPlugins
// ============================================================================

interface IHadETasarEngineMockTarget {
    function marketLeaseCapacity(
        address lessor,
        address lessee,
        uint256 amountScaled,
        uint256 durationSeconds
    ) external;

    function judicialUnfreeze(address citizen) external;

    function judicialSetPenalty(address citizen, uint256 penaltyBps) external;
}

contract MockCitizenshipLevelProvider {
    address public owner;
    mapping(address => uint8) private _levels;

    error NotOwner();
    error ZeroAddress();
    error LengthMismatch();

    constructor(address owner_) {
        if (owner_ == address(0)) revert ZeroAddress();
        owner = owner_;
    }

    function setCitizenLevel(address user, uint8 level) external {
        if (msg.sender != owner) revert NotOwner();
        _levels[user] = level;
    }

    function batchSetCitizenLevels(address[] calldata users, uint8[] calldata levels) external {
        if (msg.sender != owner) revert NotOwner();
        if (users.length != levels.length) revert LengthMismatch();
        for (uint256 i = 0; i < users.length; ) {
            _levels[users[i]] = levels[i];
            unchecked {
                ++i;
            }
        }
    }

    function getCitizenLevel(address user) external view returns (uint8) {
        return _levels[user];
    }
}

contract MockProposalRuleHook {
    uint256 public constant SETTLEMENT_COOLDOWN = 13 days;
    uint256 public lastSettlementLiberatedAt;
    uint256 public overrideVotingPeriod;
    bool public enforceMultiplierOneOnSettlement;

    error SettlementCooldownActive(uint256 nextAllowed);
    error SettlementMultiplierMustBeOne();

    function setOverrideVotingPeriod(uint256 newPeriod) external {
        overrideVotingPeriod = newPeriod;
    }

    function setEnforceMultiplierOneOnSettlement(bool enforce) external {
        enforceMultiplierOneOnSettlement = enforce;
    }

    function resolveVotingPeriod(
        address,
        uint8,
        uint8,
        bool,
        uint256,
        uint256
    ) external view returns (uint256) {
        return overrideVotingPeriod;
    }

    function onProposalCreated(
        uint256,
        address,
        uint8,
        uint8,
        bool isSettlementLiberation,
        uint256,
        uint256 multiplierBps
    ) external view {
        if (isSettlementLiberation) {
            if (enforceMultiplierOneOnSettlement && multiplierBps != 10_000) {
                revert SettlementMultiplierMustBeOne();
            }
            if (
                lastSettlementLiberatedAt != 0 &&
                block.timestamp < lastSettlementLiberatedAt + SETTLEMENT_COOLDOWN
            ) {
                revert SettlementCooldownActive(lastSettlementLiberatedAt + SETTLEMENT_COOLDOWN);
            }
        }
    }

    function onVoteCast(uint256, address, uint8, bool, uint256, uint256) external pure {}

    function onProposalExecuted(
        uint256,
        address,
        bool isSettlementLiberation,
        uint256
    ) external {
        if (isSettlementLiberation) {
            lastSettlementLiberatedAt = block.timestamp;
        }
    }
}

contract MockQuorumCalculator {
    uint256 public multiplierPercent = 100;

    function setMultiplierPercent(uint256 percent) external {
        multiplierPercent = percent;
    }

    function calculateQuorum(
        uint8,
        uint8,
        bool,
        uint256 baseQuorumScaled
    ) external view returns (uint256) {
        return (baseQuorumScaled * multiplierPercent) / 100;
    }
}

contract MockHadETasarMarket {
    address public lastLessor;
    address public lastLessee;
    uint256 public lastAmountScaled;
    uint256 public lastExpiresAt;

    event MockLeaseSettled(
        address indexed lessor,
        address indexed lessee,
        uint256 amountScaled,
        uint256 expiresAt
    );

    function onLeaseSettled(
        address lessor,
        address lessee,
        uint256 amountScaled,
        uint256 expiresAt
    ) external {
        lastLessor = lessor;
        lastLessee = lessee;
        lastAmountScaled = amountScaled;
        lastExpiresAt = expiresAt;
        emit MockLeaseSettled(lessor, lessee, amountScaled, expiresAt);
    }

    function settleLeaseOnEngine(
        address engine,
        address lessor,
        address lessee,
        uint256 amountScaled,
        uint256 durationSeconds
    ) external {
        IHadETasarEngineMockTarget(engine).marketLeaseCapacity(
            lessor,
            lessee,
            amountScaled,
            durationSeconds
        );
        uint256 expiresAt = block.timestamp + durationSeconds;
        lastLessor = lessor;
        lastLessee = lessee;
        lastAmountScaled = amountScaled;
        lastExpiresAt = expiresAt;
        emit MockLeaseSettled(lessor, lessee, amountScaled, expiresAt);
    }
}

contract MockJudicialModule {
    address public lastCitizen;
    bool public lastUnfrozen;
    uint256 public lastPenaltyBps;

    event MockAppealResolved(address indexed citizen, bool unfrozen, uint256 newPenaltyBps);

    function onAppealResolved(
        address citizen,
        bool unfrozen,
        uint256 newPenaltyBps
    ) external {
        lastCitizen = citizen;
        lastUnfrozen = unfrozen;
        lastPenaltyBps = newPenaltyBps;
        emit MockAppealResolved(citizen, unfrozen, newPenaltyBps);
    }

    function resolveAppealOnEngine(
        address engine,
        address citizen,
        bool unfreeze,
        uint256 newPenaltyBps
    ) external {
        if (unfreeze) {
            IHadETasarEngineMockTarget(engine).judicialUnfreeze(citizen);
        }
        IHadETasarEngineMockTarget(engine).judicialSetPenalty(citizen, newPenaltyBps);
        lastCitizen = citizen;
        lastUnfrozen = unfreeze;
        lastPenaltyBps = newPenaltyBps;
        emit MockAppealResolved(citizen, unfreeze, newPenaltyBps);
    }
}
