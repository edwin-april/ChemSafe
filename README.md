# ChemSafe

A supply chain protocol that tokenizes chemical product data, proving on-chain safety and proper handling compliance on the Stacks blockchain.

## Overview

ChemSafe is a decentralized solution for tracking chemical products throughout their supply chain lifecycle. By representing each chemical batch as a non-fungible token (NFT), the protocol ensures immutable records of safety compliance, handling history, and custody transfers. This enables manufacturers, handlers, regulators, and end-users to verify the complete provenance and compliance status of chemical products.

## Features

### Core Functionality

- **NFT-Based Batch Tracking**: Each chemical batch is minted as a unique NFT, providing verifiable ownership and custody tracking
- **Certified Handler Registry**: Only certified and authorized handlers can interact with chemical batches
- **Hazard Level Classification**: Four-tier hazard classification system (Low, Medium, High, Critical)
- **Compliance Certification**: On-chain compliance verification with certificate hashing and standards tracking
- **Complete Handling History**: Immutable audit trail of all handling events including transfers, storage, and processing
- **Batch Recall System**: Emergency recall functionality for compromised or non-compliant batches

### Safety and Compliance

- **Handler Certification Levels**: Handlers must be certified at the appropriate level to handle specific hazard classifications
- **Expiry Tracking**: Automatic expiry date tracking for both batches and handler certifications
- **Temperature Logging**: Record temperature data during handling events for cold-chain compliance
- **Safety Data Hash Storage**: Store cryptographic hashes of safety data sheets (SDS) on-chain

## Technical Specifications

### Blockchain

- **Network**: Stacks
- **Language**: Clarity
- **Token Standard**: Non-Fungible Token (NFT)

### Data Structures

#### Chemical Batch

| Field | Type | Description |
|-------|------|-------------|
| product-name | string-ascii (64) | Name of the chemical product |
| cas-number | string-ascii (20) | Chemical Abstracts Service registry number |
| hazard-level | uint | Hazard classification (1-4) |
| manufacturer | principal | Address of the batch manufacturer |
| production-date | uint | Block height at production |
| expiry-date | uint | Block height at expiry |
| quantity | uint | Current quantity of the batch |
| unit | string-ascii (10) | Unit of measurement |
| compliance-status | uint | Current compliance status |
| current-handler | principal | Address of current custodian |
| is-recalled | bool | Recall status flag |
| safety-data-hash | buff (32) | Hash of safety data sheet |

#### Certified Handler

| Field | Type | Description |
|-------|------|-------------|
| name | string-ascii (64) | Handler organization name |
| certification-level | uint | Maximum hazard level authorized |
| certified-until | uint | Certification expiry block |
| is-active | bool | Active status flag |
| batches-handled | uint | Total batches handled count |

### Constants

#### Hazard Levels

- `hazard-low` (u1): Low hazard materials
- `hazard-medium` (u2): Medium hazard materials
- `hazard-high` (u3): High hazard materials
- `hazard-critical` (u4): Critical hazard materials

#### Compliance Status

- `status-pending` (u0): Awaiting compliance review
- `status-approved` (u1): Compliance approved
- `status-rejected` (u2): Compliance rejected
- `status-recalled` (u3): Batch recalled

#### Error Codes

- `err-owner-only` (u100): Function restricted to contract owner
- `err-not-authorized` (u101): Caller not authorized for action
- `err-batch-not-found` (u102): Batch ID does not exist
- `err-batch-already-exists` (u103): Batch ID already in use
- `err-invalid-handler` (u104): Handler not found or invalid
- `err-invalid-status` (u105): Invalid status or parameter value
- `err-compliance-failed` (u106): Compliance check failed
- `err-batch-recalled` (u107): Operation blocked due to batch recall

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) - Clarity development environment
- Node.js (for running tests)

### Setup

1. Clone the repository:

```bash
git clone https://github.com/your-username/ChemSafe.git
cd ChemSafe
```

2. Install dependencies:

```bash
cd ChemSafe_contract
npm install
```

3. Verify Clarinet installation:

```bash
clarinet --version
```

4. Check contract syntax:

```bash
clarinet check
```

## Usage Examples

### Register a Certified Handler

Only the contract owner can register handlers:

```clarity
(contract-call? .ChemSafe register-handler
    'ST1HANDLER...
    "Acme Chemical Logistics"
    u3  ;; certification level (can handle up to high hazard)
    u52560  ;; valid for approximately 1 year (52560 blocks)
)
```

### Create a New Chemical Batch

Certified handlers can create new batches:

```clarity
(contract-call? .ChemSafe create-batch
    "Sodium Hydroxide Solution"
    "1310-73-2"
    u3  ;; hazard-high
    u100  ;; production block
    u52660  ;; expiry block
    u1000  ;; quantity
    "liters"
    0x1234567890abcdef1234567890abcdef1234567890abcdef1234567890abcdef
)
```

### Transfer Custody

Transfer a batch to another certified handler:

```clarity
(contract-call? .ChemSafe transfer-custody
    u1  ;; batch-id
    'ST1NEWHANDLER...
    "Distribution Center Alpha"
    i20  ;; temperature in Celsius
    "Routine transfer for regional distribution"
)
```

### Record Handling Event

Log storage, processing, or other handling events:

```clarity
(contract-call? .ChemSafe record-handling
    u1  ;; batch-id
    "stored"
    "Warehouse B, Rack 12"
    i4  ;; temperature
    "Received and stored per protocol"
)
```

### Certify Compliance

Contract owner certifies batch compliance:

```clarity
(contract-call? .ChemSafe certify-compliance
    u1  ;; batch-id
    0xabcdef1234567890abcdef1234567890abcdef1234567890abcdef1234567890
    "ISO 9001, OSHA 29 CFR 1910.1200"
    u26280  ;; valid for ~6 months
)
```

### Query Batch Information

```clarity
;; Get complete batch information
(contract-call? .ChemSafe get-batch-info u1)

;; Check compliance status
(contract-call? .ChemSafe is-batch-compliant u1)

;; Get safety summary
(contract-call? .ChemSafe get-batch-safety-summary u1)

;; Get handling history entry
(contract-call? .ChemSafe get-history-entry u1 u0)

;; Check if batch is expired
(contract-call? .ChemSafe is-batch-expired u1)
```

### Recall a Batch

Emergency recall by owner or manufacturer:

```clarity
(contract-call? .ChemSafe recall-batch
    u1  ;; batch-id
    "Contamination detected during quality control"
)
```

## Contract Functions Documentation

### Public Functions

#### Handler Management

| Function | Description | Access |
|----------|-------------|--------|
| `register-handler` | Register a new certified handler | Owner only |
| `deactivate-handler` | Deactivate an existing handler | Owner only |

#### Batch Operations

| Function | Description | Access |
|----------|-------------|--------|
| `create-batch` | Create and mint a new chemical batch NFT | Certified handlers |
| `transfer-custody` | Transfer batch to another certified handler | Current handler |
| `record-handling` | Log a handling event for a batch | Current handler |
| `update-quantity` | Update batch quantity (consumption/distribution) | Current handler |
| `recall-batch` | Recall a batch from circulation | Owner or manufacturer |

#### Compliance

| Function | Description | Access |
|----------|-------------|--------|
| `certify-compliance` | Issue compliance certification | Owner only |
| `reject-compliance` | Reject batch compliance | Owner only |

### Read-Only Functions

| Function | Description |
|----------|-------------|
| `get-batch-info` | Get complete batch information |
| `get-handler-info` | Get handler registration details |
| `get-compliance-certification` | Get compliance certificate details |
| `get-history-entry` | Get specific handling history entry |
| `get-history-count` | Get total history entries for a batch |
| `is-batch-compliant` | Check if batch is currently compliant |
| `is-valid-handler` | Verify handler is active and certified |
| `handler-can-handle-hazard` | Check if handler can handle hazard level |
| `get-batch-owner` | Get NFT owner of a batch |
| `get-total-batches` | Get total batches created |
| `get-total-compliant-batches` | Get count of compliant batches |
| `get-total-handlers` | Get count of registered handlers |
| `is-batch-expired` | Check if batch has expired |
| `get-batch-safety-summary` | Get safety status summary for a batch |

## Deployment Guide

### Local Development

1. Start a local Clarinet console:

```bash
cd ChemSafe_contract
clarinet console
```

2. Test contract deployment:

```bash
clarinet check
```

3. Run unit tests:

```bash
npm test
```

### Testnet Deployment

1. Configure your deployment settings in `settings/Testnet.toml`

2. Deploy to Stacks testnet:

```bash
clarinet deployments generate --testnet
clarinet deployments apply --testnet
```

3. Verify deployment on the [Stacks Explorer](https://explorer.stacks.co/?chain=testnet)

### Mainnet Deployment

1. Configure mainnet settings in `settings/Mainnet.toml`

2. Ensure you have sufficient STX for deployment fees

3. Deploy to Stacks mainnet:

```bash
clarinet deployments generate --mainnet
clarinet deployments apply --mainnet
```

4. Verify deployment on the [Stacks Explorer](https://explorer.stacks.co/)

## Security Notes

### Access Control

- **Contract Owner**: Has administrative privileges including handler registration, compliance certification, and emergency recalls
- **Certified Handlers**: Must be registered and maintain active certification to interact with batches
- **Hazard Level Matching**: Handlers can only manage batches at or below their certification level

### Data Integrity

- All batch data is stored on-chain and immutable once created
- Handling history provides complete audit trail
- Safety data sheets are referenced by cryptographic hash

### Risk Considerations

- **Centralized Owner Authority**: The contract owner has significant control; consider implementing a multi-sig pattern for production
- **Block Height Timing**: Expiry dates use block heights which may vary in real-time duration
- **Off-Chain Data**: Safety data sheets are stored off-chain; ensure reliable IPFS or similar storage

### Recommended Practices

1. **Multi-Signature**: Implement multi-sig for owner functions in production environments
2. **Regular Audits**: Conduct regular smart contract audits before mainnet deployment
3. **Handler Verification**: Establish robust off-chain processes for handler certification verification
4. **Data Backup**: Maintain off-chain backups of batch data and safety documents
5. **Incident Response**: Develop procedures for batch recalls and compliance violations
6. **Monitoring**: Implement monitoring for unusual activity patterns

### Known Limitations

- Handler certification renewal must be done by creating a new registration
- No built-in mechanism for partial batch transfers (splitting)
- History entries cannot be modified or deleted once recorded

## Project Structure

```
ChemSafe/
├── ChemSafe_contract/
│   ├── contracts/
│   │   └── ChemSafe.clar          # Main smart contract
│   ├── tests/                      # Unit tests
│   ├── settings/                   # Deployment configurations
│   ├── Clarinet.toml              # Clarinet configuration
│   ├── package.json               # Node.js dependencies
│   └── vitest.config.js           # Test configuration
├── README.md                       # This file
└── .gitignore
```

## Testing

Run the test suite:

```bash
cd ChemSafe_contract
npm test
```

## Contributing

1. Fork the repository
2. Create a feature branch (`git checkout -b feature/new-feature`)
3. Commit your changes (`git commit -am 'Add new feature'`)
4. Push to the branch (`git push origin feature/new-feature`)
5. Create a Pull Request

## License

This project is licensed under the MIT License - see the LICENSE file for details.

## Contact

For questions, issues, or contributions, please open an issue on the GitHub repository.
