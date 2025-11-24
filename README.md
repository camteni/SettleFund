# SettleFund

A secure, on-chain protocol for managing and releasing tokenized legal settlement funds to beneficiaries upon court or arbitration finality.

## Overview

SettleFund is a Clarity smart contract deployed on the Stacks blockchain that provides a trustless escrow system for legal settlement funds. The protocol ensures that funds are held securely until proper legal authorization (court ruling or arbitration decision) confirms the release to beneficiaries.

## Features

### Core Functionality
- **Settlement Creation**: Create escrow settlements with designated beneficiaries and case references
- **Multi-Stage Workflow**: Supports pending, finalized, released, disputed, and cancelled states
- **Court/Arbitration Finality**: Settlements must be finalized before funds can be released
- **Dispute Resolution**: Built-in dispute mechanism with arbitrator resolution
- **Cancellation Support**: Creators can cancel pending settlements and receive refunds

### Access Control
- **Contract Owner Authority**: Global administrative control over the protocol
- **Authorized Finalizers**: Delegated authority to finalize settlements (e.g., legal representatives)
- **Authorized Arbitrator**: Designated dispute resolution authority
- **Role-Based Permissions**: Different actions restricted to appropriate parties

### Transparency
- **On-Chain Records**: All settlement data stored immutably on-chain
- **User Settlement Tracking**: Query all settlements for any user
- **Total Funds Visibility**: Real-time tracking of all funds held in contract

## Technical Specifications

| Property | Value |
|----------|-------|
| Blockchain | Stacks |
| Language | Clarity |
| Version | 1.0.0 |
| Token | STX (native Stacks token) |
| Max Settlements per User | 50 |
| Case Reference Length | Up to 64 ASCII characters |

### Settlement Status Codes

| Status | Code | Description |
|--------|------|-------------|
| PENDING | 0 | Settlement created, awaiting finalization |
| FINALIZED | 1 | Approved for release by authorized party |
| RELEASED | 2 | Funds transferred to beneficiary |
| DISPUTED | 3 | Under dispute, awaiting arbitrator resolution |
| CANCELLED | 4 | Settlement cancelled, funds returned to creator |

### Error Codes

| Error | Code | Description |
|-------|------|-------------|
| ERR-NOT-AUTHORIZED | u100 | Caller not authorized for this action |
| ERR-SETTLEMENT-NOT-FOUND | u101 | Settlement ID does not exist |
| ERR-SETTLEMENT-ALREADY-EXISTS | u102 | Settlement with this ID already exists |
| ERR-INVALID-AMOUNT | u103 | Amount must be greater than zero |
| ERR-SETTLEMENT-NOT-FINALIZED | u104 | Settlement must be finalized first |
| ERR-SETTLEMENT-ALREADY-FINALIZED | u105 | Settlement already finalized |
| ERR-SETTLEMENT-ALREADY-RELEASED | u106 | Settlement funds already released |
| ERR-INSUFFICIENT-FUNDS | u107 | Insufficient funds for operation |
| ERR-INVALID-BENEFICIARY | u108 | Invalid beneficiary (cannot be creator) |
| ERR-SETTLEMENT-DISPUTED | u109 | Settlement is in disputed state |
| ERR-CANNOT-CANCEL | u110 | Settlement cannot be cancelled |

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) - Clarity development environment
- [Node.js](https://nodejs.org/) (v16 or higher)
- [Stacks Wallet](https://www.hiro.so/wallet) for deployment

### Setup

1. Clone the repository:
```bash
git clone https://github.com/your-username/SettleFund.git
cd SettleFund
```

2. Install dependencies:
```bash
cd SettleFund_contract
npm install
```

3. Verify the setup:
```bash
clarinet check
```

### Running Tests

```bash
cd SettleFund_contract
clarinet test
```

Or using Vitest:
```bash
npm test
```

## Usage Examples

### Creating a Settlement

Create a new settlement fund for a beneficiary:

```clarity
;; Create settlement with 1000 STX for case #ABC-2024-001
(contract-call? .SettleFund create-settlement
    'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7  ;; beneficiary
    u1000000000  ;; amount in microSTX (1000 STX)
    "CASE-ABC-2024-001"  ;; case reference
)
;; Returns: (ok u0) - settlement ID
```

### Finalizing a Settlement

After court/arbitration approval, finalize the settlement:

```clarity
;; Finalize settlement ID 0
(contract-call? .SettleFund finalize-settlement u0)
;; Returns: (ok true)
```

### Releasing Funds

Release funds to the beneficiary after finalization:

```clarity
;; Release funds for settlement ID 0
(contract-call? .SettleFund release-funds u0)
;; Returns: (ok true)
```

### Disputing a Settlement

Either party can dispute a pending settlement:

```clarity
;; Dispute settlement ID 0
(contract-call? .SettleFund dispute-settlement u0)
;; Returns: (ok true)
```

### Resolving a Dispute

Contract owner or authorized arbitrator resolves the dispute:

```clarity
;; Resolve dispute - release to beneficiary
(contract-call? .SettleFund resolve-dispute u0 true)
;; Returns: (ok true)

;; Resolve dispute - refund to creator
(contract-call? .SettleFund resolve-dispute u0 false)
;; Returns: (ok true)
```

### Cancelling a Settlement

Creator can cancel a pending settlement:

```clarity
;; Cancel settlement ID 0
(contract-call? .SettleFund cancel-settlement u0)
;; Returns: (ok true)
```

### Querying Settlement Information

```clarity
;; Get settlement details
(contract-call? .SettleFund get-settlement u0)

;; Get settlement status
(contract-call? .SettleFund get-settlement-status u0)

;; Get user's settlements
(contract-call? .SettleFund get-user-settlements 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)

;; Check if settlement can be released
(contract-call? .SettleFund can-release u0)

;; Get total funds held in contract
(contract-call? .SettleFund get-total-funds-held)
```

## Contract Functions Documentation

### Public Functions

#### create-settlement
```clarity
(define-public (create-settlement (beneficiary principal) (amount uint) (case-reference (string-ascii 64)))
```
Creates a new settlement fund. Transfers STX from caller to contract.

**Parameters:**
- `beneficiary`: Principal to receive funds upon release
- `amount`: Amount in microSTX to lock in settlement
- `case-reference`: Legal case identifier (up to 64 ASCII characters)

**Returns:** Settlement ID (uint)

**Authorization:** Any user

---

#### finalize-settlement
```clarity
(define-public (finalize-settlement (settlement-id uint))
```
Marks a settlement as finalized (court-approved).

**Parameters:**
- `settlement-id`: ID of the settlement to finalize

**Authorization:** Creator, contract owner, or authorized finalizer

---

#### release-funds
```clarity
(define-public (release-funds (settlement-id uint))
```
Releases funds to the beneficiary. Settlement must be finalized first.

**Parameters:**
- `settlement-id`: ID of the settlement

**Authorization:** Creator, contract owner, or authorized finalizer

---

#### dispute-settlement
```clarity
(define-public (dispute-settlement (settlement-id uint))
```
Marks a pending settlement as disputed.

**Parameters:**
- `settlement-id`: ID of the settlement to dispute

**Authorization:** Creator or beneficiary

---

#### resolve-dispute
```clarity
(define-public (resolve-dispute (settlement-id uint) (release-to-beneficiary bool))
```
Resolves a disputed settlement.

**Parameters:**
- `settlement-id`: ID of the disputed settlement
- `release-to-beneficiary`: `true` to release to beneficiary, `false` to refund creator

**Authorization:** Contract owner or authorized arbitrator

---

#### cancel-settlement
```clarity
(define-public (cancel-settlement (settlement-id uint))
```
Cancels a pending settlement and refunds the creator.

**Parameters:**
- `settlement-id`: ID of the settlement to cancel

**Authorization:** Creator only

---

#### add-authorized-finalizer
```clarity
(define-public (add-authorized-finalizer (finalizer principal))
```
Adds a principal as an authorized finalizer.

**Authorization:** Contract owner only

---

#### remove-authorized-finalizer
```clarity
(define-public (remove-authorized-finalizer (finalizer principal))
```
Removes a principal from authorized finalizers.

**Authorization:** Contract owner only

---

#### set-arbitrator
```clarity
(define-public (set-arbitrator (arbitrator principal))
```
Sets the authorized arbitrator for dispute resolution.

**Authorization:** Contract owner only

### Read-Only Functions

| Function | Description | Returns |
|----------|-------------|---------|
| `get-settlement` | Get full settlement details | Settlement tuple or none |
| `get-settlement-status` | Get settlement status code | (ok uint) or error |
| `get-user-settlements` | Get list of user's settlement IDs | List of uints |
| `get-total-funds-held` | Get total STX locked in contract | uint |
| `get-settlement-count` | Get total number of settlements created | uint |
| `is-authorized-finalizer` | Check if principal is authorized | bool |
| `get-arbitrator` | Get authorized arbitrator | (optional principal) |
| `get-contract-owner` | Get contract owner principal | principal |
| `can-release` | Check if settlement can be released | (ok bool) or error |

## Deployment Guide

### Local Development (Devnet)

1. Start local Stacks node:
```bash
cd SettleFund_contract
clarinet integrate
```

2. Deploy contract:
```bash
clarinet deployments apply --devnet
```

### Testnet Deployment

1. Configure your wallet in `settings/Testnet.toml`

2. Ensure you have testnet STX (get from [Stacks Faucet](https://explorer.stacks.co/sandbox/faucet?chain=testnet))

3. Deploy to testnet:
```bash
clarinet deployments generate --testnet
clarinet deployments apply --testnet
```

### Mainnet Deployment

1. Configure your wallet in `settings/Mainnet.toml`

2. Generate deployment plan:
```bash
clarinet deployments generate --mainnet
```

3. Review and apply deployment:
```bash
clarinet deployments apply --mainnet
```

**Important:** The deploying wallet becomes the permanent contract owner with administrative privileges.

## Security Considerations

### Access Control
- The contract owner is set at deployment and cannot be changed
- Authorized finalizers should be trusted legal entities (courts, arbitrators, legal representatives)
- The authorized arbitrator has significant power to resolve disputes - choose carefully

### Fund Safety
- All funds are held in the contract until properly released or refunded
- Settlements follow a strict state machine: pending -> finalized -> released
- Disputed settlements are locked until resolved by authorized parties

### Best Practices
- Always verify beneficiary addresses before creating settlements
- Use meaningful case references for audit trails
- Monitor settlement status changes through blockchain events
- Implement proper key management for authorized finalizers

### Limitations
- Each user can track up to 50 settlements (configurable limit)
- Case references limited to 64 ASCII characters
- No native support for partial releases or multiple beneficiaries
- Contract owner cannot be transferred

### Audit Recommendations
- Conduct formal security audit before mainnet deployment
- Test all state transitions thoroughly
- Verify access control for all functions
- Monitor for unusual patterns in settlement creation/resolution

## Project Structure

```
SettleFund/
├── README.md
├── .gitignore
└── SettleFund_contract/
    ├── Clarinet.toml
    ├── package.json
    ├── tsconfig.json
    ├── vitest.config.js
    ├── contracts/
    │   └── SettleFund.clar
    ├── settings/
    │   └── [network configs]
    └── tests/
        └── [test files]
```

## License

This project is open source. Please review the license file for details.

## Contributing

Contributions are welcome. Please ensure all changes include appropriate tests and documentation updates.

## Support

For questions, issues, or feature requests, please open an issue in the repository.
