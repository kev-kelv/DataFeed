# DataFeed

A decentralized oracle protocol for assessing the accuracy and reliability of off-chain data feeds, tokenizing data quality on the Stacks blockchain.

## Overview

DataFeed is a Clarity smart contract that enables a decentralized network of validators to assess and score off-chain data feeds. The protocol introduces the Data Quality Token (DQT), a fungible token that rewards validators for their accurate assessments. By staking STX tokens, validators gain the ability to submit quality assessments, creating a trustworthy reputation system for data feed reliability.

## Features

- **Data Feed Registration**: Register off-chain data sources with metadata for community validation
- **Stake-Based Validation**: Validators must stake a minimum of 1 STX to participate, ensuring skin-in-the-game
- **Multi-Dimensional Scoring**: Assess feeds across three dimensions - accuracy, reliability, and timeliness (0-100 scale)
- **Data Quality Token (DQT)**: Fungible token rewards for validators who submit assessments
- **Time-Bounded Validation Windows**: ~24-hour validation periods (144 blocks) for structured assessment cycles
- **Reputation Tracking**: Validators build reputation scores based on their validation history
- **Feed Lifecycle Management**: Owners can activate/deactivate feeds as needed
- **Emergency Controls**: Contract pause functionality for security emergencies

## Technical Specifications

| Parameter | Value |
|-----------|-------|
| Blockchain | Stacks |
| Language | Clarity |
| Token Standard | SIP-010 (Fungible Token) |
| Minimum Stake | 1,000,000 microSTX (1 STX) |
| Validation Window | 144 blocks (~24 hours) |
| Reward per Validation | 100 DQT |
| Score Range | 0-100 |

### Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | ERR-NOT-AUTHORIZED | Caller lacks required permissions |
| u101 | ERR-FEED-NOT-FOUND | Specified feed does not exist |
| u102 | ERR-FEED-ALREADY-EXISTS | Feed with same parameters exists |
| u103 | ERR-INVALID-SCORE | Score outside valid range (0-100) |
| u104 | ERR-ALREADY-VALIDATED | Validator already assessed this feed |
| u105 | ERR-INSUFFICIENT-STAKE | Stake below minimum requirement |
| u106 | ERR-FEED-NOT-ACTIVE | Feed is currently deactivated |
| u107 | ERR-VALIDATION-WINDOW-CLOSED | Validation period has ended |
| u108 | ERR-CANNOT-UNSTAKE | Unable to withdraw stake |

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) v1.0.0 or higher
- [Node.js](https://nodejs.org/) v16 or higher (for testing)

### Setup

1. Clone the repository:
```bash
git clone https://github.com/your-org/DataFeed.git
cd DataFeed
```

2. Install dependencies:
```bash
cd DataFeed_contract
npm install
```

3. Verify the installation:
```bash
clarinet check
```

## Usage Examples

### Register a Data Feed

Register a new off-chain data source for community validation:

```clarity
(contract-call? .DataFeed register-feed
    "BTC-USD Price Feed"
    "https://api.example.com/btc-usd"
)
;; Returns: (ok u1) - the new feed ID
```

### Stake to Become a Validator

Stake STX tokens to gain validation privileges:

```clarity
(contract-call? .DataFeed stake-to-validate u1000000)
;; Stakes 1 STX (1,000,000 microSTX)
;; Returns: (ok true)
```

### Submit a Validation Assessment

Assess a data feed across three quality dimensions:

```clarity
(contract-call? .DataFeed submit-validation
    u1      ;; feed-id
    u85     ;; accuracy-score (0-100)
    u90     ;; reliability-score (0-100)
    u80     ;; timeliness-score (0-100)
)
;; Returns: (ok true)
;; Validator receives 100 DQT tokens
```

### Query Feed Quality Score

Retrieve the average quality score for a feed:

```clarity
(contract-call? .DataFeed get-feed-quality-score u1)
;; Returns: (ok u85) - average score across all assessments
```

### Check Validation Window Status

Verify if a feed's validation window is currently open:

```clarity
(contract-call? .DataFeed is-validation-window-open u1)
;; Returns: true or false
```

## Contract Functions

### Public Functions

#### Feed Management

| Function | Parameters | Description |
|----------|------------|-------------|
| `register-feed` | `name: string-ascii(64)`, `source-url: string-ascii(256)` | Register a new data feed for validation |
| `deactivate-feed` | `feed-id: uint` | Deactivate a feed (owner/admin only) |
| `reactivate-feed` | `feed-id: uint` | Reactivate a deactivated feed |
| `start-new-validation-window` | `feed-id: uint` | Open a new validation period after previous window closes |

#### Validator Operations

| Function | Parameters | Description |
|----------|------------|-------------|
| `stake-to-validate` | `amount: uint` | Stake STX to become a validator |
| `unstake` | `amount: uint` | Withdraw staked STX |
| `submit-validation` | `feed-id: uint`, `accuracy-score: uint`, `reliability-score: uint`, `timeliness-score: uint` | Submit quality assessment for a feed |

#### Administrative

| Function | Parameters | Description |
|----------|------------|-------------|
| `pause-contract` | none | Emergency pause (owner only) |
| `unpause-contract` | none | Resume operations (owner only) |

### Read-Only Functions

| Function | Parameters | Returns | Description |
|----------|------------|---------|-------------|
| `get-feed` | `feed-id: uint` | Feed data tuple | Retrieve feed metadata and statistics |
| `get-feed-quality-score` | `feed-id: uint` | `(ok uint)` | Get average quality score |
| `get-validator-info` | `validator: principal` | Stake info tuple | Get validator's stake and statistics |
| `get-validation` | `feed-id: uint`, `validator: principal` | Validation tuple | Get specific validation details |
| `get-validation-window` | `feed-id: uint` | Window info tuple | Get validation period details |
| `is-validation-window-open` | `feed-id: uint` | `bool` | Check if validation is accepting submissions |
| `get-feed-count` | none | `uint` | Total number of registered feeds |
| `get-total-validations` | none | `uint` | Total validations submitted |
| `is-contract-paused` | none | `bool` | Check contract pause status |
| `get-dqt-balance` | `account: principal` | `uint` | Get DQT token balance |
| `is-valid-validator` | `validator: principal` | `bool` | Check if address has sufficient stake |

## Deployment Guide

### Local Development (Clarinet)

1. Start a local Clarinet console:
```bash
cd DataFeed_contract
clarinet console
```

2. Deploy and interact with the contract in the REPL.

### Testnet Deployment

1. Configure your deployment settings in `settings/Devnet.toml` or create a testnet configuration.

2. Deploy to testnet:
```bash
clarinet deployments generate --testnet
clarinet deployments apply --testnet
```

### Mainnet Deployment

1. Ensure thorough testing on testnet.

2. Configure mainnet settings in `settings/Mainnet.toml`.

3. Deploy to mainnet:
```bash
clarinet deployments generate --mainnet
clarinet deployments apply --mainnet
```

### Post-Deployment Verification

After deployment, verify the contract:

```clarity
;; Check contract is operational
(contract-call? .DataFeed is-contract-paused)
;; Expected: false

;; Verify feed counter initialized
(contract-call? .DataFeed get-feed-count)
;; Expected: u0
```

## Testing

Run the test suite:

```bash
cd DataFeed_contract
npm test
```

Or using Clarinet directly:

```bash
clarinet test
```

## Security Notes

### Access Control

- **Contract Owner**: The deploying address becomes the immutable contract owner with administrative privileges including pause/unpause functionality.
- **Feed Owners**: Only feed owners or the contract owner can deactivate/reactivate feeds or start new validation windows.
- **Validators**: Must maintain minimum stake to submit validations.

### Staking Considerations

- Validators must stake a minimum of 1 STX before submitting assessments.
- The staking mechanism ensures economic alignment with honest validation.
- Validators should verify they are not in an active validation before unstaking.

### Validation Integrity

- Each validator can only submit one assessment per feed per validation window.
- Scores must be within the valid range (0-100) for all three dimensions.
- Validations can only be submitted while the validation window is open.

### Emergency Procedures

- The contract owner can pause all operations in case of discovered vulnerabilities.
- When paused, new feed registrations are blocked.
- Existing read-only functions remain accessible during pause.

### Recommendations

1. **Audit**: Conduct a professional security audit before mainnet deployment.
2. **Multisig**: Consider implementing multisig control for administrative functions in production.
3. **Monitoring**: Set up monitoring for unusual validation patterns or stake movements.
4. **Gradual Rollout**: Start with limited feeds and validators to test the system in production conditions.

## Architecture

```
DataFeed_contract/
├── contracts/
│   └── DataFeed.clar      # Main contract
├── tests/                  # Test files
├── settings/              # Deployment configurations
├── Clarinet.toml          # Clarinet project configuration
├── package.json           # Node.js dependencies
└── vitest.config.js       # Test configuration
```

## Data Structures

### Feed Record
```clarity
{
    owner: principal,
    name: (string-ascii 64),
    source-url: (string-ascii 256),
    created-at: uint,
    is-active: bool,
    total-assessments: uint,
    cumulative-score: uint,
    last-updated: uint
}
```

### Validator Stake Record
```clarity
{
    amount: uint,
    staked-at: uint,
    total-validations: uint,
    reputation-score: uint
}
```

### Validation Record
```clarity
{
    accuracy-score: uint,
    reliability-score: uint,
    timeliness-score: uint,
    validated-at: uint,
    rewarded: bool
}
```

## License

This project is licensed under the MIT License - see the LICENSE file for details.

## Contributing

Contributions are welcome. Please ensure all tests pass and follow the existing code style when submitting pull requests.
