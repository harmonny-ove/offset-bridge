# Offset Bridge

A Clarity smart contract that connects traditional carbon registries with blockchain-based trading systems, enabling transparent tracking, trading, and retirement of carbon credits on the Stacks blockchain.

## Overview

Offset Bridge provides a decentralized infrastructure for bridging carbon credits from traditional registries (such as Verra, Gold Standard, and others) to the blockchain. The contract enables registry operators to tokenize carbon credits, allowing users to trade and retire them in a transparent, immutable manner.

## Features

- **Registry Management**: Approve and manage carbon credit registries with operator permissions
- **Credit Bridging**: Bridge carbon credits from traditional registries to blockchain representation
- **Transparent Tracking**: Immutable records of credit ownership, transfers, and retirements
- **Credit Transfers**: Transfer carbon credits between users on-chain
- **Credit Retirement**: Permanently retire credits with optional beneficiary designation
- **Balance Management**: Track user balances by credit type
- **Comprehensive Statistics**: Access real-time statistics on bridged and retired credits
- **Operator Authorization**: Flexible operator management for registry administration

## Technical Specifications

- **Blockchain**: Stacks
- **Language**: Clarity (Version 3)
- **Epoch**: Latest
- **Contract Name**: offset-bridge
- **Version**: 1.0.0

### Data Structures

#### Carbon Credits
Each bridged carbon credit contains:
- Registry principal
- Registry credit ID
- Vintage year
- Amount
- Project name
- Credit type
- Owner
- Retirement status
- Bridge block height

#### Approved Registries
Registry records include:
- Registry name
- Active status

#### Retirement Records
Retirement records track:
- Credit ID
- Retired by (principal)
- Retirement block height
- Amount retired
- Optional beneficiary

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) - Clarity runtime packaged as a CLI
- Node.js (for testing)

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd offset-bridge
```

2. Navigate to the contract directory:
```bash
cd offset-bridge_contract
```

3. Install dependencies:
```bash
npm install
```

4. Run tests:
```bash
clarinet test
```

5. Check contract syntax:
```bash
clarinet check
```

## Usage Examples

### Adding a Registry (Contract Owner Only)

```clarity
(contract-call? .offset-bridge add-registry 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7 "Verra Registry")
```

### Adding a Registry Operator

```clarity
(contract-call? .offset-bridge add-registry-operator
  'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7
  'SP3FBR2AGK5H9QBDH3EEN6DF8EK8JY7RX8QJ5SVTE)
```

### Bridging Carbon Credits

Only approved registries or their operators can bridge credits:

```clarity
(contract-call? .offset-bridge bridge-carbon-credit
  "VCS-123-2024"           ;; registry-credit-id
  u2024                    ;; vintage-year
  u100                     ;; amount
  "Amazon Rainforest"      ;; project-name
  "VCS-Forestry"          ;; credit-type
  'SP1234...)             ;; beneficiary
```

### Transferring Credits

```clarity
(contract-call? .offset-bridge transfer-credits
  u1                       ;; credit-id
  u50                      ;; amount
  'SP5678...)             ;; recipient
```

### Retiring Credits

```clarity
(contract-call? .offset-bridge retire-credits
  u1                       ;; credit-id
  u25                      ;; amount
  (some "Acme Corp Carbon Neutrality Program"))  ;; beneficiary
```

### Reading Credit Information

```clarity
;; Get credit details
(contract-call? .offset-bridge get-credit-info u1)

;; Get user balance
(contract-call? .offset-bridge get-balance 'SP1234... "VCS-Forestry")

;; Get contract statistics
(contract-call? .offset-bridge get-contract-stats)

;; Get retirement information
(contract-call? .offset-bridge get-retirement-info u1)
```

## Contract Functions Documentation

### Public Functions

#### add-registry
```clarity
(define-public (add-registry (registry principal) (name (string-ascii 50))))
```
Adds or updates an approved carbon registry. Only callable by contract owner.

**Parameters:**
- `registry`: Principal address of the registry
- `name`: Name of the registry (max 50 characters)

**Returns:** `(ok true)` on success

**Errors:**
- `err-owner-only (u100)`: Caller is not the contract owner

---

#### deactivate-registry
```clarity
(define-public (deactivate-registry (registry principal)))
```
Deactivates a previously approved registry. Only callable by contract owner.

**Parameters:**
- `registry`: Principal address of the registry to deactivate

**Returns:** `(ok true)` on success

**Errors:**
- `err-owner-only (u100)`: Caller is not the contract owner
- `err-registry-not-approved (u107)`: Registry not found

---

#### add-registry-operator
```clarity
(define-public (add-registry-operator (registry principal) (operator principal)))
```
Authorizes an operator to act on behalf of a registry. Only callable by contract owner.

**Parameters:**
- `registry`: Principal address of the registry
- `operator`: Principal address of the operator

**Returns:** `(ok true)` on success

**Errors:**
- `err-owner-only (u100)`: Caller is not the contract owner

---

#### bridge-carbon-credit
```clarity
(define-public (bridge-carbon-credit
  (registry-credit-id (string-ascii 100))
  (vintage-year uint)
  (amount uint)
  (project-name (string-ascii 100))
  (credit-type (string-ascii 50))
  (beneficiary principal)))
```
Bridges carbon credits from a traditional registry to the blockchain. Only callable by approved registries.

**Parameters:**
- `registry-credit-id`: Unique identifier from the traditional registry
- `vintage-year`: Year the carbon reduction occurred
- `amount`: Number of credits to bridge
- `project-name`: Name of the carbon offset project
- `credit-type`: Type/category of carbon credit
- `beneficiary`: Principal who will receive the credits

**Returns:** `(ok credit-id)` - The newly created credit ID

**Errors:**
- `err-registry-not-approved (u107)`: Caller is not an approved registry
- `err-invalid-amount (u105)`: Amount is zero

---

#### transfer-credits
```clarity
(define-public (transfer-credits (credit-id uint) (amount uint) (recipient principal)))
```
Transfers carbon credits to another user.

**Parameters:**
- `credit-id`: ID of the credit to transfer
- `amount`: Amount to transfer
- `recipient`: Principal receiving the credits

**Returns:** `(ok true)` on success

**Errors:**
- `err-credit-not-found (u102)`: Credit ID does not exist
- `err-not-authorized (u101)`: Caller is not the credit owner
- `err-already-retired (u103)`: Credit has been retired
- `err-invalid-amount (u105)`: Amount is zero
- `err-insufficient-balance (u106)`: Insufficient credit balance

---

#### retire-credits
```clarity
(define-public (retire-credits
  (credit-id uint)
  (amount uint)
  (beneficiary (optional (string-ascii 100)))))
```
Permanently removes carbon credits from circulation. This action is irreversible.

**Parameters:**
- `credit-id`: ID of the credit to retire
- `amount`: Amount to retire
- `beneficiary`: Optional name of the entity on whose behalf the retirement is made

**Returns:** `(ok retirement-id)` - The retirement record ID

**Errors:**
- `err-credit-not-found (u102)`: Credit ID does not exist
- `err-not-authorized (u101)`: Caller is not the credit owner
- `err-already-retired (u103)`: Credit has been retired
- `err-invalid-amount (u105)`: Amount is zero
- `err-insufficient-balance (u106)`: Insufficient credit balance

---

### Read-Only Functions

#### is-registry-approved
```clarity
(define-read-only (is-registry-approved (registry principal)))
```
Checks if a registry is approved and active.

**Returns:** `bool` - True if registry is approved and active

---

#### get-registry-info
```clarity
(define-read-only (get-registry-info (registry principal)))
```
Retrieves registry information.

**Returns:** `(optional { name: (string-ascii 50), active: bool })`

---

#### get-credit-info
```clarity
(define-read-only (get-credit-info (credit-id uint)))
```
Retrieves complete information about a carbon credit.

**Returns:** Optional credit record with all metadata

---

#### get-balance
```clarity
(define-read-only (get-balance (owner principal) (credit-type (string-ascii 50))))
```
Gets user balance for a specific credit type.

**Returns:** `uint` - Balance amount (0 if no balance exists)

---

#### get-retirement-info
```clarity
(define-read-only (get-retirement-info (retirement-id uint)))
```
Retrieves retirement record information.

**Returns:** Optional retirement record

---

#### get-total-bridged
```clarity
(define-read-only (get-total-bridged))
```
Returns the total number of credits bridged to the blockchain.

**Returns:** `(ok uint)`

---

#### get-total-retired
```clarity
(define-read-only (get-total-retired))
```
Returns the total number of credits retired.

**Returns:** `(ok uint)`

---

#### get-next-credit-id
```clarity
(define-read-only (get-next-credit-id))
```
Returns the next credit ID that will be assigned.

**Returns:** `(ok uint)`

---

#### is-registry-operator
```clarity
(define-read-only (is-registry-operator (registry principal) (operator principal)))
```
Checks if an address is an authorized operator for a registry.

**Returns:** `bool`

---

#### get-contract-stats
```clarity
(define-read-only (get-contract-stats))
```
Returns comprehensive contract statistics.

**Returns:**
```clarity
(ok {
  total-bridged: uint,
  total-retired: uint,
  next-credit-id: uint,
  next-retirement-id: uint
})
```

## Deployment Guide

### Local Deployment (Devnet)

1. Start a local Clarinet console:
```bash
clarinet console
```

2. Deploy the contract:
```clarity
::deploy .offset-bridge
```

3. Interact with the contract using the console

### Testnet Deployment

1. Configure your testnet settings in `settings/Testnet.toml`

2. Deploy using Clarinet:
```bash
clarinet deployments generate --testnet
clarinet deployments apply --testnet
```

### Mainnet Deployment

1. Configure your mainnet settings in `settings/Mainnet.toml`

2. Thoroughly test on testnet before mainnet deployment

3. Deploy using Clarinet:
```bash
clarinet deployments generate --mainnet
clarinet deployments apply --mainnet
```

4. Verify contract deployment on a Stacks explorer

## Security Notes

### Access Control

- **Owner-Only Functions**: Registry management functions (`add-registry`, `deactivate-registry`, `add-registry-operator`) can only be called by the contract owner (deployer)
- **Registry Authorization**: Only approved and active registries can bridge new carbon credits
- **Ownership Verification**: Transfer and retirement functions verify that the caller owns the credits

### Important Considerations

1. **Irreversible Actions**: Credit retirement is permanent and cannot be undone
2. **Registry Trust**: The contract trusts approved registries to bridge legitimate carbon credits. Registry approval should be carefully managed
3. **Partial Transfers**: The current implementation supports full credit transfers. Partial transfers would require credit splitting functionality
4. **No Upgrade Path**: This contract does not include upgrade mechanisms. Consider this in production deployments
5. **Registry Deactivation**: Deactivating a registry only prevents new credits from being bridged; existing credits remain valid

### Error Codes

- `u100`: Owner-only operation
- `u101`: Not authorized
- `u102`: Credit not found
- `u103`: Credit already retired
- `u104`: Credit already bridged
- `u105`: Invalid amount (zero or negative)
- `u106`: Insufficient balance
- `u107`: Registry not approved
- `u108`: Transfer failed

### Best Practices

1. **Verify Registry Credentials**: Only approve registries with verified off-chain credentials
2. **Monitor Bridge Activity**: Regularly audit bridging activity for anomalies
3. **Retirement Beneficiaries**: Provide clear beneficiary information when retiring credits for transparency
4. **Balance Tracking**: Users should track their balances by credit type before transfers
5. **Credit Metadata**: Ensure accurate vintage year and project information when bridging credits

## Contributing

Contributions are welcome! Please ensure all tests pass and follow Clarity best practices.

## License

This project's license should be specified by the repository owner.

## Support

For issues, questions, or contributions, please open an issue in the repository.
