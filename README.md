# RedAlertDAO

A decentralized autonomous organization built on the Stacks blockchain that enables rapid-consensus protocols for emergency management, disaster coordination, and crisis-resource allocation. RedAlertDAO allows a governed community of members, coordinators, and first responders to raise emergency alerts, vote on them with severity-adjusted quorum thresholds, manage physical and logistical resources, and govern policy through on-chain proposals — all within a transparent and auditable framework.

---

## Table of Contents

- [Overview](#overview)
- [Features](#features)
- [Architecture](#architecture)
  - [Roles](#roles)
  - [Alert Severity Levels](#alert-severity-levels)
  - [Voting Windows and Quorum Thresholds](#voting-windows-and-quorum-thresholds)
  - [Resource Types](#resource-types)
  - [Proposal Types](#proposal-types)
- [Contract Functions](#contract-functions)
  - [Initialization](#initialization)
  - [Membership Management](#membership-management)
  - [Zone Management](#zone-management)
  - [Responder Registry](#responder-registry)
  - [Emergency Alert Lifecycle](#emergency-alert-lifecycle)
  - [Resource Management](#resource-management)
  - [Governance Proposals](#governance-proposals)
  - [Treasury](#treasury)
  - [Emergency Mode Control](#emergency-mode-control)
  - [Read-Only Functions](#read-only-functions)
- [Error Codes](#error-codes)
- [Installation](#installation)
- [Deployment](#deployment)
- [Usage Examples](#usage-examples)
- [Security Considerations](#security-considerations)
- [License](#license)

---

## Overview

RedAlertDAO coordinates emergency response on-chain by combining a role-based membership system, severity-tiered alert consensus, an inventory-linked resource allocation engine, and a governance proposal framework. The contract is written in Clarity and deployed on the Stacks blockchain, inheriting Bitcoin's finality guarantees.

Key design principles:

- **Rapid consensus for critical events.** Voting windows shrink as alert severity rises. A critical emergency reaches its quorum window in approximately one hour of Stacks block time, while low-severity alerts allow up to 24 hours of deliberation.
- **Tiered quorum thresholds.** Critical alerts require only 20% member quorum for fast action; low-severity governance decisions require 66%.
- **Transparent resource tracking.** Every inventory item, allocation, and return is recorded on-chain and linked to the alert it serves.
- **Reputation incentives.** Members earn on-chain reputation points for raising alerts, voting, and participating in governance, creating a merit layer that reflects engagement over time.

---

## Features

- Role-based access control with four member roles: admin, coordinator, responder, and member
- Emergency alert creation with four severity levels (low, medium, high, critical)
- Inversely proportional voting windows — the more severe the alert, the shorter the consensus window
- Severity-adjusted quorum thresholds for both alerts and linked governance proposals
- Automatic emergency-mode flag triggered by any critical-level alert
- Operational zone registry with coordinator assignments and active alert counters
- First-responder registry with specialty tracking and deployment counters
- Full inventory management: add resources, restock, allocate to alerts, and return to inventory
- Governance proposals linked optionally to active alerts, inheriting their quorum requirements
- On-chain STX treasury with admin-controlled disbursement tied to specific alerts
- Reputation system rewarding voting (5 points on alerts, 3 on proposals) and resolved alert authorship (50 points)
- Comprehensive read-only query surface for front-end and indexer integration

---

## Architecture

### Roles

| Role | Description |
|---|---|
| `admin` | Full access. Can add/remove members, update roles, update zone coordinators, execute proposals, disburse treasury funds, and toggle emergency mode. |
| `coordinator` | Can create zones, update zone risk levels, register and assign responders, manage resources, finalize proposals, and resolve alerts. |
| `responder` | An active member who has registered in the responder registry. Can be assigned to alerts by coordinators. |
| `member` | Base role. Can raise alerts, vote on alerts, vote on proposals, and create governance proposals. |

The contract deployer (`CONTRACT-OWNER`) is the only address that can call `initialize-dao` and cannot be removed from the DAO or transferred away through normal membership functions.

### Alert Severity Levels

| Constant | Value | Description |
|---|---|---|
| `ALERT-LEVEL-LOW` | 1 | Minor incidents with low urgency |
| `ALERT-LEVEL-MEDIUM` | 2 | Moderate situations requiring coordinated attention |
| `ALERT-LEVEL-HIGH` | 3 | Serious emergencies needing rapid response |
| `ALERT-LEVEL-CRITICAL` | 4 | Life-threatening crises demanding immediate action |

### Voting Windows and Quorum Thresholds

| Severity | Voting Window | Approximate Duration | Quorum Threshold |
|---|---|---|---|
| Critical | 6 blocks | ~1 hour | 20% (2000 bps) |
| High | 24 blocks | ~4 hours | 30% (3000 bps) |
| Medium | 72 blocks | ~12 hours | 51% (5100 bps) |
| Low | 144 blocks | ~24 hours | 66% (6600 bps) |

Stacks block times average approximately 10 minutes. Governance proposals use a fixed 72-block (~12-hour) voting window but inherit the quorum threshold of any linked alert.

### Resource Types

| Constant | Value |
|---|---|
| `RESOURCE-FOOD` | 1 |
| `RESOURCE-WATER` | 2 |
| `RESOURCE-MEDICAL` | 3 |
| `RESOURCE-SHELTER` | 4 |
| `RESOURCE-PERSONNEL` | 5 |
| `RESOURCE-EQUIPMENT` | 6 |
| `RESOURCE-FUNDS` | 7 |

### Proposal Types

| Value | Description |
|---|---|
| `resource-alloc` | Propose allocation or redistribution of resources |
| `policy` | Propose changes to DAO operating rules |
| `membership` | Propose membership actions (invite, remove, role change) |
| `zone-update` | Propose changes to zone configuration |
| `emergency-action` | Propose an immediate action during a declared emergency |

---

## Contract Functions

### Initialization

#### `initialize-dao`

```clarity
(define-public (initialize-dao))
```

Bootstraps the DAO by registering the contract deployer as the first admin member with an initial reputation of 1000. Must be called exactly once immediately after deployment by the deployer address. Subsequent calls from any address will fail.

- **Authorization:** `CONTRACT-OWNER` only
- **Returns:** `(ok true)` on success

---

### Membership Management

#### `add-member`

```clarity
(define-public (add-member (new-member principal) (role (string-ascii 32))))
```

Invites a new principal into the DAO and assigns them one of the four valid roles. The new member starts with a reputation score of 100.

- **Parameters:**
  - `new-member` — the Stacks principal to add
  - `role` — one of `"admin"`, `"coordinator"`, `"responder"`, or `"member"`
- **Authorization:** Admin only
- **Returns:** `(ok true)` on success

---

#### `leave-dao`

```clarity
(define-public (leave-dao))
```

Allows the calling member to voluntarily deactivate their own membership. The contract owner cannot leave.

- **Authorization:** Any active member except the contract owner
- **Returns:** `(ok true)` on success

---

#### `remove-member`

```clarity
(define-public (remove-member (addr principal)))
```

Deactivates a member's account. The contract owner cannot be removed.

- **Parameters:**
  - `addr` — the principal to remove
- **Authorization:** Admin only
- **Returns:** `(ok true)` on success

---

#### `update-member-role`

```clarity
(define-public (update-member-role (addr principal) (new-role (string-ascii 32))))
```

Changes an existing active member's role to a new valid role.

- **Parameters:**
  - `addr` — the member's principal
  - `new-role` — one of `"admin"`, `"coordinator"`, `"responder"`, or `"member"`
- **Authorization:** Admin only
- **Returns:** `(ok true)` on success

---

### Zone Management

#### `create-zone`

```clarity
(define-public (create-zone
  (name        (string-ascii 64))
  (description (string-ascii 256))
  (region      (string-ascii 64))
  (risk-level  uint)))
```

Creates a new operational zone and assigns the caller as its coordinator.

- **Parameters:**
  - `name` — human-readable zone name
  - `description` — detailed description of the zone
  - `region` — geographic region identifier
  - `risk-level` — integer from 1 (low risk) to 4 (critical risk)
- **Authorization:** Coordinator or admin
- **Returns:** `(ok zone-id)` — the newly assigned zone ID

---

#### `update-zone-coordinator`

```clarity
(define-public (update-zone-coordinator (zone-id uint) (new-coordinator principal)))
```

Reassigns a zone's coordinator to a different active DAO member.

- **Parameters:**
  - `zone-id` — the ID of the zone to update
  - `new-coordinator` — the principal of the new coordinator (must be an active member)
- **Authorization:** Admin only
- **Returns:** `(ok true)` on success

---

#### `update-zone-risk-level`

```clarity
(define-public (update-zone-risk-level (zone-id uint) (risk-level uint)))
```

Updates the current risk level of an existing zone.

- **Parameters:**
  - `zone-id` — the ID of the zone to update
  - `risk-level` — integer from 1 to 4
- **Authorization:** Coordinator or admin
- **Returns:** `(ok true)` on success

---

### Responder Registry

#### `register-responder`

```clarity
(define-public (register-responder
  (name      (string-ascii 64))
  (specialty (string-ascii 64))
  (zone-id   uint)))
```

Registers the calling member as a first responder in the responder registry. Each member may register only once.

- **Parameters:**
  - `name` — the responder's display name
  - `specialty` — area of expertise, e.g. `"medical"`, `"fire"`, `"rescue"`, `"logistics"`, `"comms"`
  - `zone-id` — the primary zone the responder operates in (must exist)
- **Authorization:** Any active member who is not already registered
- **Returns:** `(ok responder-id)` — the newly assigned responder ID

---

#### `deactivate-responder`

```clarity
(define-public (deactivate-responder))
```

Allows a registered responder to deactivate their own responder record. The underlying membership account is unaffected.

- **Authorization:** Caller must have an existing responder record
- **Returns:** `(ok true)` on success

---

### Emergency Alert Lifecycle

#### `raise-alert`

```clarity
(define-public (raise-alert
  (title               (string-ascii 128))
  (description         (string-ascii 512))
  (level               uint)
  (zone-id             uint)
  (resources-requested uint)))
```

Creates a new emergency alert. The voting deadline is automatically computed based on the severity level. Raising a critical-level alert automatically sets the global `emergency-mode` variable to `true`. The raiser's `alerts-raised` counter is incremented.

- **Parameters:**
  - `title` — short title for the emergency
  - `description` — detailed description of the situation
  - `level` — severity level (1 to 4)
  - `zone-id` — the affected operational zone (must exist)
  - `resources-requested` — estimated units of resources needed
- **Authorization:** Any active member
- **Returns:** `(ok alert-id)` — the newly assigned alert ID

---

#### `vote-on-alert`

```clarity
(define-public (vote-on-alert (alert-id uint) (endorse bool)))
```

Casts a vote to acknowledge (`true`) or dispute (`false`) an active alert. Voting is only permitted before the alert's deadline. Each member may vote only once per alert. The caller receives 5 reputation points for participating.

- **Parameters:**
  - `alert-id` — the ID of the alert to vote on
  - `endorse` — `true` to acknowledge, `false` to dispute
- **Authorization:** Any active member
- **Returns:** `(ok true)` on success

---

#### `resolve-alert`

```clarity
(define-public (resolve-alert (alert-id uint)))
```

Marks an active alert as resolved. Updates the associated zone's active-alert counter and awards 50 reputation points to the alert's original raiser.

- **Parameters:**
  - `alert-id` — the ID of the alert to resolve
- **Authorization:** Coordinator or admin
- **Returns:** `(ok true)` on success

---

#### `cancel-alert`

```clarity
(define-public (cancel-alert (alert-id uint)))
```

Cancels an active alert before it is resolved. Decrements the zone's active-alert counter.

- **Parameters:**
  - `alert-id` — the ID of the alert to cancel
- **Authorization:** The original alert raiser, or any admin
- **Returns:** `(ok true)` on success

---

#### `assign-responder-to-alert`

```clarity
(define-public (assign-responder-to-alert (alert-id uint) (responder-addr principal)))
```

Assigns a registered, active responder to an active alert. Increments the alert's `responder-count` and the responder's `deployments` counter. Each responder may be assigned to a given alert only once.

- **Parameters:**
  - `alert-id` — the ID of the alert
  - `responder-addr` — the principal of the responder to assign (must have a responder record)
- **Authorization:** Coordinator or admin
- **Returns:** `(ok true)` on success

---

### Resource Management

#### `add-resource`

```clarity
(define-public (add-resource
  (resource-type uint)
  (name          (string-ascii 64))
  (description   (string-ascii 256))
  (quantity      uint)
  (unit          (string-ascii 32))
  (zone-id       uint)))
```

Adds a new resource item to the inventory. The full quantity is initially marked as available.

- **Parameters:**
  - `resource-type` — integer from 1 to 7 (see Resource Types table)
  - `name` — name of the resource
  - `description` — detailed description
  - `quantity` — initial quantity (must be greater than 0)
  - `unit` — unit of measure, e.g. `"kg"`, `"units"`, `"liters"`
  - `zone-id` — the zone where the resource is located (must exist)
- **Authorization:** Coordinator or admin
- **Returns:** `(ok resource-id)` — the newly assigned resource ID

---

#### `restock-resource`

```clarity
(define-public (restock-resource (resource-id uint) (amount uint)))
```

Increases the quantity and available balance of an existing resource.

- **Parameters:**
  - `resource-id` — the ID of the resource to restock
  - `amount` — the amount to add (must be greater than 0)
- **Authorization:** Coordinator or admin
- **Returns:** `(ok true)` on success

---

#### `allocate-resource-to-alert`

```clarity
(define-public (allocate-resource-to-alert
  (resource-id uint)
  (alert-id    uint)
  (amount      uint)))
```

Allocates a specified amount of an inventory resource to an active alert. Reduces the resource's `available` balance and increases its `allocated` balance. Updates the alert's `resources-allocated` field. Fails if there are insufficient available units.

- **Parameters:**
  - `resource-id` — the ID of the resource to allocate
  - `alert-id` — the ID of the target alert (must be active)
  - `amount` — the quantity to allocate (must be greater than 0 and within available stock)
- **Authorization:** Coordinator or admin
- **Returns:** `(ok true)` on success

---

#### `return-resource`

```clarity
(define-public (return-resource (resource-id uint) (alert-id uint)))
```

Returns previously allocated resources back to the available inventory. Marks the allocation record as returned; a given allocation can only be returned once.

- **Parameters:**
  - `resource-id` — the ID of the resource
  - `alert-id` — the alert ID the resource was allocated to
- **Authorization:** Coordinator or admin
- **Returns:** `(ok true)` on success

---

### Governance Proposals

#### `create-proposal`

```clarity
(define-public (create-proposal
  (title          (string-ascii 128))
  (description    (string-ascii 512))
  (proposal-type  (string-ascii 32))
  (linked-alert   uint)
  (execution-data (string-ascii 256))))
```

Creates a new governance proposal with a fixed 72-block (~12-hour) voting window. If `linked-alert` is greater than 0 and the alert exists, the proposal inherits the quorum threshold corresponding to the alert's severity level. Otherwise the default low-severity quorum (66%) applies.

- **Parameters:**
  - `title` — short title for the proposal
  - `description` — detailed description of the proposal
  - `proposal-type` — one of `"resource-alloc"`, `"policy"`, `"membership"`, `"zone-update"`, `"emergency-action"`
  - `linked-alert` — alert ID this proposal relates to, or `u0` for none
  - `execution-data` — free-form text capturing the intended execution details
- **Authorization:** Any active member
- **Returns:** `(ok proposal-id)` — the newly assigned proposal ID

---

#### `vote-on-proposal`

```clarity
(define-public (vote-on-proposal (proposal-id uint) (support bool)))
```

Casts a one-member-one-vote ballot on an active proposal before its deadline. The caller receives 3 reputation points.

- **Parameters:**
  - `proposal-id` — the ID of the proposal to vote on
  - `support` — `true` to vote in favor, `false` to vote against
- **Authorization:** Any active member
- **Returns:** `(ok true)` on success

---

#### `finalize-proposal`

```clarity
(define-public (finalize-proposal (proposal-id uint)))
```

Finalizes a proposal's outcome. Can be called after the deadline has passed, or at any time after early quorum is achieved. A proposal passes if quorum is met and yes-votes exceed no-votes; otherwise it is rejected.

- **Parameters:**
  - `proposal-id` — the ID of the proposal to finalize
- **Authorization:** Coordinator or admin
- **Returns:** `(ok true)` if the proposal passed, `(ok false)` if rejected

---

#### `execute-proposal`

```clarity
(define-public (execute-proposal (proposal-id uint)))
```

Marks a passed proposal as executed, confirming that off-chain actions have been carried out. Awards 25 reputation points to the proposal's creator.

- **Parameters:**
  - `proposal-id` — the ID of the passed proposal to execute
- **Authorization:** Admin only
- **Returns:** `(ok true)` on success

---

### Treasury

#### `deposit-to-treasury`

```clarity
(define-public (deposit-to-treasury (amount uint)))
```

Transfers STX from the caller's wallet into the DAO contract's treasury. Open to any principal — not limited to DAO members. Amount is denominated in micro-STX.

- **Parameters:**
  - `amount` — amount in micro-STX to deposit (must be greater than 0)
- **Authorization:** Any principal
- **Returns:** `(ok true)` on success

---

#### `disburse-from-treasury`

```clarity
(define-public (disburse-from-treasury
  (recipient principal)
  (amount    uint)
  (alert-id  uint)))
```

Disburses STX from the DAO treasury to a recipient, linked to an active or resolved emergency alert. The alert must not be cancelled.

- **Parameters:**
  - `recipient` — the principal to receive the STX
  - `amount` — amount in micro-STX (must not exceed treasury balance)
  - `alert-id` — the ID of the alert justifying the disbursement
- **Authorization:** Admin only
- **Returns:** `(ok true)` on success

---

### Emergency Mode Control

#### `set-emergency-mode`

```clarity
(define-public (set-emergency-mode (active bool)))
```

Manually toggles the global emergency mode flag. Emergency mode is also automatically set to `true` whenever a critical-level alert is raised.

- **Parameters:**
  - `active` — `true` to activate emergency mode, `false` to deactivate
- **Authorization:** Admin only
- **Returns:** `(ok true)` on success

---

### Read-Only Functions

| Function | Parameters | Returns |
|---|---|---|
| `get-dao-info` | none | Tuple with DAO name, counts, treasury, emergency mode, and current block height |
| `get-member` | `addr principal` | Optional member record |
| `get-member-by-index` | `idx uint` | Optional member record at sequential index |
| `get-alert` | `alert-id uint` | Optional alert record |
| `get-alert-vote` | `alert-id uint`, `voter principal` | Optional vote record |
| `get-alert-responder-status` | `alert-id uint`, `responder principal` | Optional assignment record |
| `is-alert-quorum-met` | `alert-id uint` | `(ok bool)` indicating whether quorum is currently met |
| `check-alert-expired` | `alert-id uint` | `(ok bool)` indicating whether the voting window has closed |
| `get-proposal` | `proposal-id uint` | Optional proposal record |
| `get-proposal-vote` | `proposal-id uint`, `voter principal` | Optional vote record |
| `is-proposal-quorum-met` | `proposal-id uint` | `(ok bool)` indicating whether quorum is currently met |
| `get-resource` | `resource-id uint` | Optional resource record |
| `get-resource-allocation` | `resource-id uint`, `alert-id uint` | Optional allocation record |
| `get-zone` | `zone-id uint` | Optional zone record |
| `get-responder` | `responder-id uint` | Optional responder record |
| `get-responder-by-address` | `addr principal` | Optional responder record resolved from address |
| `get-treasury-balance` | none | Treasury balance in micro-STX |
| `get-emergency-mode` | none | Current emergency mode boolean |

---

## Error Codes

| Code | Constant | Description |
|---|---|---|
| u100 | `ERR-NOT-AUTHORIZED` | Caller does not have the required role |
| u101 | `ERR-ALREADY-MEMBER` | Principal is already an active member |
| u102 | `ERR-NOT-MEMBER` | Principal is not an active member |
| u103 | `ERR-ALERT-NOT-FOUND` | No alert exists with the given ID |
| u104 | `ERR-ALERT-CLOSED` | Alert is not in active status |
| u105 | `ERR-ALREADY-VOTED` | Caller has already cast a vote on this item |
| u106 | `ERR-INVALID-ALERT-LEVEL` | Alert level is outside the range 1–4 |
| u107 | `ERR-RESOURCE-NOT-FOUND` | No resource exists with the given ID |
| u108 | `ERR-INSUFFICIENT-RESOURCES` | Available quantity or treasury balance is too low |
| u109 | `ERR-PROPOSAL-NOT-FOUND` | No proposal exists with the given ID |
| u110 | `ERR-PROPOSAL-CLOSED` | Proposal is not in active status |
| u111 | `ERR-QUORUM-NOT-MET` | Neither the deadline has passed nor quorum achieved |
| u112 | `ERR-ALREADY-EXECUTED` | Proposal has already been executed |
| u113 | `ERR-INVALID-PARAMETER` | A parameter is out of range or an invalid value |
| u114 | `ERR-RESPONDER-NOT-FOUND` | No responder record exists for the given address or ID |
| u115 | `ERR-ZONE-NOT-FOUND` | No zone exists with the given ID |
| u116 | `ERR-ALREADY-RESPONDER` | Principal is already registered as a responder |

---

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) v2.0 or later
- [Node.js](https://nodejs.org/) v18 or later (for test tooling)
- A Stacks wallet (e.g. [Leather](https://leather.io/) or [Xverse](https://www.xverse.app/)) for mainnet or testnet deployment

### Install Clarinet

**macOS (Homebrew):**

```bash
brew install clarinet
```

**Linux / Windows (via cargo):**

```bash
cargo install clarinet
```

**Using the installer script:**

```bash
curl -L https://github.com/hirosystems/clarinet/releases/latest/download/clarinet-linux-x64.tar.gz | tar -xz
sudo mv clarinet /usr/local/bin
```

Verify the installation:

```bash
clarinet --version
```

### Clone and Set Up the Project

```bash
git clone https://github.com/your-org/red-alert-dao.git
cd red-alert-dao
```

Place the contract file at:

```
contracts/red-alert-dao.clar
```

### Clarinet Project Structure

```
red-alert-dao/
├── Clarinet.toml
├── contracts/
│   └── red-alert-dao.clar
├── tests/
│   └── red-alert-dao_test.ts
└── settings/
    ├── Devnet.toml
    ├── Testnet.toml
    └── Mainnet.toml
```

### Clarinet.toml

```toml
[project]
name = "red-alert-dao"
requirements = []

[contracts.red-alert-dao]
path = "contracts/red-alert-dao.clar"
clarity_version = 3
epoch = "3.0"
```

### Check the Contract

```bash
clarinet check
```

### Run the Local Console

```bash
clarinet console
```

### Run Tests

```bash
clarinet test
```

---

## Deployment

### Step 1: Configure Your Wallet

Export your deployer private key and set it as an environment variable, or configure it inside `settings/Testnet.toml` and `settings/Mainnet.toml`.

```toml
# settings/Testnet.toml
[network]
name = "testnet"

[accounts.deployer]
mnemonic = "your twelve word seed phrase here ..."
derivation = "m/44'/5757'/0'/0/0"
```

### Step 2: Fund the Deployer Address

**Testnet:**
Use the [Stacks Testnet Faucet](https://explorer.hiro.so/sandbox/faucet?chain=testnet) to fund your deployer address with test STX.

**Mainnet:**
Ensure the deployer address holds enough STX to cover the deployment transaction fee (typically 0.01–0.05 STX for a contract this size).

### Step 3: Deploy to Testnet

```bash
clarinet deployments apply --testnet
```

Or deploy manually using the Stacks CLI:

```bash
stx deploy_contract red-alert-dao contracts/red-alert-dao.clar 2000 0 <deployer-private-key> --testnet
```

### Step 4: Deploy to Mainnet

```bash
clarinet deployments apply --mainnet
```

### Step 5: Initialize the DAO

Immediately after deployment, call `initialize-dao` from the deployer address. This is a one-time bootstrapping transaction.

**Using Clarinet console:**

```clarity
(contract-call? 'ST1DEPLOYER_ADDRESS.red-alert-dao initialize-dao)
```

**Using the Stacks.js SDK:**

```typescript
import { callReadOnlyFunction, makeContractCall, broadcastTransaction } from "@stacks/transactions";

const txOptions = {
  contractAddress: "ST1DEPLOYER_ADDRESS",
  contractName: "red-alert-dao",
  functionName: "initialize-dao",
  functionArgs: [],
  senderKey: deployerPrivateKey,
  network: new StacksTestnet(),
};

const transaction = await makeContractCall(txOptions);
await broadcastTransaction(transaction, network);
```

### Step 6: Verify Deployment

```clarity
(contract-call? 'ST1DEPLOYER_ADDRESS.red-alert-dao get-dao-info)
```

You should receive a response confirming `member-count: u1` and the deployer address enrolled as admin.

---

## Usage Examples

### Create a Zone

```clarity
(contract-call? .red-alert-dao create-zone
  "Zone-A"
  "Northern coastal region vulnerable to flooding"
  "North Atlantic Coast"
  u3)
```

### Raise a Critical Alert

```clarity
(contract-call? .red-alert-dao raise-alert
  "Category 4 Hurricane Landfall"
  "Hurricane making landfall in Zone-A. Evacuation required for coastal sectors 1–7."
  u4    ;; ALERT-LEVEL-CRITICAL
  u1    ;; zone-id
  u500) ;; 500 units of resources requested
```

### Vote on an Alert

```clarity
(contract-call? .red-alert-dao vote-on-alert u1 true)
```

### Add a Resource and Allocate It

```clarity
;; Add 1000 units of water to Zone A inventory
(contract-call? .red-alert-dao add-resource u2 "Bottled Water" "1-liter bottles" u1000 "bottles" u1)

;; Allocate 200 bottles to alert #1
(contract-call? .red-alert-dao allocate-resource-to-alert u1 u1 u200)
```

### Create and Vote on a Governance Proposal

```clarity
;; Create a proposal linked to active alert #1
(contract-call? .red-alert-dao create-proposal
  "Emergency Fund Release"
  "Release 500 STX from treasury for hotel accommodations in Zone-A"
  "resource-alloc"
  u1
  "Transfer 500 STX to logistics coordinator wallet ST1XYZ...")

;; Vote in support
(contract-call? .red-alert-dao vote-on-proposal u1 true)

;; Finalize once quorum is reached
(contract-call? .red-alert-dao finalize-proposal u1)
```

### Deposit and Disburse Treasury Funds

```clarity
;; Deposit 1000 STX (1,000,000,000 micro-STX)
(contract-call? .red-alert-dao deposit-to-treasury u1000000000)

;; Disburse 500 STX to a relief organization for alert #1
(contract-call? .red-alert-dao disburse-from-treasury
  'ST1RELIEF_ORG_ADDRESS
  u500000000
  u1)
```

---

## Security Considerations

- **Contract owner immutability.** The `CONTRACT-OWNER` constant is set to `tx-sender` at deploy time and cannot be changed. Custody of the deployer key is critical.
- **Single-member quorum risk.** On a freshly initialized DAO with one member, any single yes-vote meets quorum for all severity levels. Onboard additional members before raising live alerts.
- **Emergency mode is not a lockout.** Setting `emergency-mode` to `true` currently serves as an informational flag only; it does not gate any contract functions. Emergency mode is set automatically on critical alert creation and must be manually cleared with `set-emergency-mode`.
- **Off-chain execution data.** The `execute-proposal` function records that a passed proposal has been executed but does not enforce or validate the contents of `execution-data`. Coordination for actual execution remains off-chain.
- **Resource allocation does not lock alerts.** Resources can be allocated to an active alert, but resolving or cancelling an alert does not automatically return those resources. Coordinators must call `return-resource` explicitly.
- **No re-entrancy risk.** The only external call is `stx-transfer?` inside `deposit-to-treasury` and `disburse-from-treasury`. Clarity's post-condition model and execution semantics prevent re-entrancy by design.
- **Block height timing.** Voting deadlines are based on `stacks-block-height`. Block times are approximately 10 minutes but can vary. Plan accordingly for time-sensitive operations.

---

## License

This project is released under the MIT License. See `LICENSE` for details.