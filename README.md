# ConsensusRank

A reputation oracle smart contract for Stacks blockchain consensus participants that measures uptime, penalty events, and network participation with stake-weighted scoring for security assessment.

## Overview

ConsensusRank provides a decentralized reputation system for consensus participants (validators, miners, or other network contributors) on the Stacks blockchain. The contract tracks participant metrics over time and calculates reputation scores using a sophisticated stake-weighted algorithm that combines uptime performance, penalty history, and network participation.

## Features

- **Participant Registration**: Self-service registration system with minimum stake requirements
- **Multi-Factor Reputation Scoring**: Combines three key metrics with configurable weights:
  - Uptime percentage (40% weight)
  - Penalty events (30% weight, inverted scoring)
  - Network participation (30% weight)
- **Stake-Weighted Scoring**: Reputation scores are amplified based on stake amount, with multipliers ranging from 1x to 2x
- **Historical Tracking**: Complete epoch-by-epoch history of participant metrics
- **Active/Inactive Status Management**: Participants can be deactivated or reactivated by the contract owner
- **Flexible Stake Management**: Participants can update their stake amounts while maintaining their reputation history
- **Oracle Integration Ready**: Owner-controlled metric updates designed for integration with external oracles

## Technical Specifications

### Blockchain
- **Platform**: Stacks
- **Language**: Clarity v3
- **Contract Version**: 1.0.0

### Scoring System

#### Reputation Components
The reputation score is calculated as a weighted average of three components:

1. **Uptime Score** (40% weight): Direct measure of uptime percentage (0-10000 basis points = 0-100%)
2. **Penalty Score** (30% weight): Inverted penalty rate where fewer penalties yield higher scores
   - Formula: `10000 - (penalties × 10000 / total-epochs)`
3. **Participation Score** (30% weight): Ratio of participation events to total epochs
   - Formula: `(participations × 10000 / total-epochs)`

#### Stake Weighting
The base reputation score is then multiplied by a stake factor:
- **Minimum stake**: 1,000,000 microSTX (1 STX)
- **1x multiplier**: At minimum stake
- **2x multiplier**: At 10x minimum stake (10 STX) or higher
- **Linear scaling**: Between minimum and 10x minimum stake

### Data Structures

#### Participant Record
```clarity
{
  stake: uint,                    // Participant's stake in microSTX
  uptime-percentage: uint,        // 0-10000 (0-100%)
  penalty-count: uint,            // Total penalties accumulated
  participation-count: uint,      // Total participation events
  total-epochs: uint,             // Number of epochs tracked
  reputation-score: uint,         // Calculated score (0-10000+)
  is-active: bool,                // Active status
  last-update-block: uint         // Last update block height
}
```

#### Historical Record
```clarity
{
  uptime: uint,                   // Uptime at epoch
  penalties: uint,                // Cumulative penalties
  participations: uint,           // Cumulative participations
  stake-snapshot: uint            // Stake amount at epoch
}
```

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) v2.0.0 or higher
- [Node.js](https://nodejs.org/) v18 or higher (for testing)
- [Stacks CLI](https://docs.stacks.co/stacks-101/command-line-interface) (for deployment)

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd ConsensusRank
```

2. Navigate to the contract directory:
```bash
cd ConsensusRank_contract
```

3. Install dependencies for testing:
```bash
npm install
```

4. Verify the contract:
```bash
clarinet check
```

## Usage Examples

### Registering as a Participant

```clarity
;; Register with 5 STX stake (5,000,000 microSTX)
(contract-call? .ConsensusRank register-participant u5000000)
```

### Updating Stake

```clarity
;; Update stake to 10 STX
(contract-call? .ConsensusRank update-stake u10000000)
```

### Querying Participant Data

```clarity
;; Get full participant record
(contract-call? .ConsensusRank get-participant 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)

;; Get reputation score only
(contract-call? .ConsensusRank get-reputation 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)

;; Check active status
(contract-call? .ConsensusRank is-participant-active 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)

;; Get historical data for epoch 5
(contract-call? .ConsensusRank get-participant-epoch-data
  'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM
  u5)
```

### Owner Operations (Oracle Updates)

```clarity
;; Update metrics for a participant
;; uptime: 9500 (95%), add-penalty: false, add-participation: true
(contract-call? .ConsensusRank update-metrics
  'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM
  u9500
  false
  true)

;; Deactivate a participant
(contract-call? .ConsensusRank deactivate-participant
  'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)

;; Reactivate a participant
(contract-call? .ConsensusRank reactivate-participant
  'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)

;; Update minimum stake requirement to 2 STX
(contract-call? .ConsensusRank set-minimum-stake u2000000)
```

## Contract Functions Documentation

### Public Functions

#### `register-participant`
Registers a new consensus participant.
- **Parameters**: `stake (uint)` - Initial stake amount in microSTX
- **Requirements**:
  - Stake must meet minimum requirement
  - Principal must not already be registered
- **Returns**: `(ok true)` on success
- **Errors**: `err-invalid-stake`, `err-already-registered`

#### `update-stake`
Updates the stake amount for the calling participant.
- **Parameters**: `new-stake (uint)` - New stake amount in microSTX
- **Requirements**:
  - Caller must be registered
  - New stake must meet minimum requirement
- **Returns**: `(ok true)` on success
- **Errors**: `err-not-registered`, `err-invalid-stake`

#### `update-metrics`
Updates participant metrics and recalculates reputation score (owner only).
- **Parameters**:
  - `participant (principal)` - Participant to update
  - `uptime (uint)` - Current uptime percentage (0-10000)
  - `add-penalty (bool)` - Whether to increment penalty count
  - `add-participation (bool)` - Whether to increment participation count
- **Requirements**:
  - Caller must be contract owner
  - Participant must be registered
  - Uptime must be 0-10000
- **Returns**: `(ok reputation-score)` with the new stake-weighted reputation score
- **Errors**: `err-owner-only`, `err-participant-not-found`, `err-invalid-uptime`

#### `deactivate-participant`
Marks a participant as inactive (owner only).
- **Parameters**: `participant (principal)` - Participant to deactivate
- **Returns**: `(ok true)` on success
- **Errors**: `err-owner-only`, `err-participant-not-found`

#### `reactivate-participant`
Marks a participant as active (owner only).
- **Parameters**: `participant (principal)` - Participant to reactivate
- **Returns**: `(ok true)` on success
- **Errors**: `err-owner-only`, `err-participant-not-found`

#### `set-minimum-stake`
Updates the minimum stake requirement (owner only).
- **Parameters**: `new-minimum (uint)` - New minimum stake in microSTX
- **Returns**: `(ok true)` on success
- **Errors**: `err-owner-only`

### Read-Only Functions

#### `get-participant`
Retrieves complete participant data.
- **Parameters**: `participant (principal)`
- **Returns**: `(ok (some participant-data))` or `(ok none)`

#### `get-reputation`
Retrieves only the reputation score for a participant.
- **Parameters**: `participant (principal)`
- **Returns**: `(ok reputation-score)` (returns 0 for non-existent participants)

#### `get-participant-epoch-data`
Retrieves historical data for a specific epoch.
- **Parameters**:
  - `participant (principal)`
  - `epoch (uint)`
- **Returns**: `(ok (some epoch-data))` or `(ok none)`

#### `is-participant-active`
Checks if a participant is currently active.
- **Parameters**: `participant (principal)`
- **Returns**: `(ok is-active)` (returns false for non-existent participants)

#### `get-total-participants`
Returns the total number of registered participants.
- **Returns**: `(ok total-participants)`

#### `get-minimum-stake`
Returns the current minimum stake requirement.
- **Returns**: `(ok minimum-stake)`

#### `get-contract-owner`
Returns the contract owner principal.
- **Returns**: `(ok contract-owner)`

## Deployment Guide

### Testnet Deployment

1. Configure your testnet settings in `settings/Testnet.toml`

2. Deploy using Clarinet:
```bash
clarinet deployments generate --testnet
clarinet deployments apply --testnet
```

3. Verify deployment:
```bash
clarinet deployments check --testnet
```

### Mainnet Deployment

1. Review and configure mainnet settings in `settings/Mainnet.toml`

2. Test thoroughly on testnet before mainnet deployment

3. Generate deployment plan:
```bash
clarinet deployments generate --mainnet
```

4. Review the deployment plan carefully

5. Deploy to mainnet:
```bash
clarinet deployments apply --mainnet
```

### Manual Deployment with Stacks CLI

```bash
stacks-cli deploy ConsensusRank.clar \
  --network <testnet|mainnet> \
  --private-key <your-private-key>
```

## Testing

### Run All Tests

```bash
npm test
```

### Run Tests with Coverage

```bash
npm run test:report
```

### Watch Mode (Auto-run on Changes)

```bash
npm run test:watch
```

## Security Notes

### Access Control

- **Owner-Only Functions**: The following functions can only be called by the contract owner:
  - `update-metrics`
  - `deactivate-participant`
  - `reactivate-participant`
  - `set-minimum-stake`

- **Participant Functions**: Anyone can register or update their own stake, but cannot modify other participants' data.

### Considerations

1. **Oracle Trust Model**: The contract owner has significant control over reputation scores through the `update-metrics` function. In production, this should be:
   - Called by a trusted oracle service
   - Governed by a DAO or multi-sig
   - Monitored on-chain for transparency

2. **Stake Requirements**: The minimum stake requirement can be modified by the owner. Ensure proper governance before changing this value in production.

3. **No Stake Locking**: The contract does not lock or custody participant stakes. It only records stake amounts as claimed by participants. For production use, consider integrating with a stake-locking mechanism.

4. **No Slashing**: The contract tracks penalties but does not implement automatic slashing. Slashing logic should be implemented in a separate contract if required.

5. **Integer Arithmetic**: All calculations use integer arithmetic with basis points (10000 = 100%) to avoid floating-point precision issues. Be mindful of rounding when interpreting scores.

6. **Historical Data Growth**: Participant history is stored per epoch. Monitor storage costs as epochs accumulate over time.

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| 100 | `err-owner-only` | Operation requires contract owner privileges |
| 101 | `err-participant-not-found` | Participant does not exist |
| 102 | `err-invalid-uptime` | Uptime value exceeds 10000 (100%) |
| 103 | `err-invalid-stake` | Stake amount below minimum requirement |
| 104 | `err-already-registered` | Participant already registered |
| 105 | `err-not-registered` | Participant not registered |

## License

This project is available under the ISC License.

## Contributing

Contributions are welcome! Please ensure all tests pass before submitting pull requests.

## Support

For issues, questions, or contributions, please open an issue in the project repository.
