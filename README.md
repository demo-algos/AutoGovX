# AutoGovX

Self-executing governance framework for decentralized organizations on the Stacks blockchain.

## Overview

AutoGovX provides a self-executing decision framework for decentralized organizations and on-chain collectives. Members can create proposals, vote on them, and proposals that meet quorum and approval thresholds are automatically marked as executed when finalized. The contract is written in Clarity and designed for deployment on the Stacks network.

## Features

- **Membership Management**: Owner-controlled member registry with active/inactive status tracking.
- **Proposal Lifecycle**: Members create proposals that progress through active, executed, rejected, or expired states.
- **On-Chain Voting**: One-member-one-vote system with immutable vote records stored on-chain.
- **Self-Executing Finalization**: Any caller can trigger finalization after the voting period ends. Proposals that meet both quorum and approval thresholds are automatically marked as executed.
- **Configurable Governance Parameters**: The contract owner can adjust the voting period, quorum threshold, and approval threshold at any time.

## Default Governance Parameters

| Parameter | Default Value | Description |
|---|---|---|
| Voting Period | 144 blocks (~1 day) | Number of blocks a proposal remains open for voting |
| Quorum Threshold | 51% | Minimum percentage of members that must vote |
| Approval Threshold | 60% | Minimum percentage of votes that must be "for" to pass |

## Proposal Status Codes

| Status | Value | Meaning |
|---|---|---|
| `STATUS_ACTIVE` | `u1` | Proposal is open for voting |
| `STATUS_EXECUTED` | `u2` | Proposal passed and was executed |
| `STATUS_REJECTED` | `u3` | Quorum was met but approval threshold was not |
| `STATUS_EXPIRED` | `u4` | Voting period ended without reaching quorum |

## Error Codes

| Constant | Code | Description |
|---|---|---|
| `ERR_UNAUTHORIZED` | `u100` | Caller is not the contract owner |
| `ERR_ALREADY_MEMBER` | `u101` | Principal is already registered as a member |
| `ERR_NOT_MEMBER` | `u102` | Principal is not an active member |
| `ERR_PROPOSAL_NOT_FOUND` | `u103` | No proposal exists with the given ID |
| `ERR_PROPOSAL_EXPIRED` | `u104` | Proposal voting period has ended |
| `ERR_PROPOSAL_STILL_ACTIVE` | `u105` | Proposal voting period has not yet ended |
| `ERR_ALREADY_VOTED` | `u106` | Member has already voted on this proposal |
| `ERR_PROPOSAL_NOT_ACTIVE` | `u107` | Proposal is not in active status |
| `ERR_INVALID_PARAMETER` | `u108` | Provided parameter value is out of valid range |
| `ERR_QUORUM_NOT_MET` | `u109` | Quorum threshold was not reached |
| `ERR_ALREADY_EXECUTED` | `u110` | Proposal has already been finalized |
| `ERR_PROPOSAL_REJECTED` | `u111` | Proposal was rejected |
| `ERR_CANNOT_REMOVE_SELF` | `u112` | Contract owner cannot remove themselves |

## Contract Functions

### Membership

#### `initialize`

```
(define-public (initialize))
```

Registers the contract owner as the first member of the organization. Must be called once before any other membership or proposal operations. Can only be called by the contract owner.

**Parameters**: None

**Returns**: `(ok true)` on success.

---

#### `add-member`

```
(define-public (add-member (new-member principal)))
```

Adds a new member to the organization with a default voting power of 1.

**Parameters**:

| Name | Type | Description |
|---|---|---|
| `new-member` | `principal` | The Stacks address of the member to add |

**Authorization**: Contract owner only.

**Returns**: `(ok true)` on success.

---

#### `remove-member`

```
(define-public (remove-member (member principal)))
```

Deactivates an existing member. Sets their `is-active` flag to `false` and decrements the member count. The contract owner cannot remove themselves.

**Parameters**:

| Name | Type | Description |
|---|---|---|
| `member` | `principal` | The Stacks address of the member to remove |

**Authorization**: Contract owner only.

**Returns**: `(ok true)` on success.

---

### Proposals

#### `create-proposal`

```
(define-public (create-proposal (title (string-ascii 80)) (description (string-ascii 256))))
```

Creates a new governance proposal. The proposal is set to active status and assigned an expiration block height based on the current voting period setting.

**Parameters**:

| Name | Type | Description |
|---|---|---|
| `title` | `string-ascii 80` | Short title for the proposal (must not be empty) |
| `description` | `string-ascii 256` | Detailed description of the proposal |

**Authorization**: Active members only.

**Returns**: `(ok uint)` -- the new proposal ID.

---

#### `vote`

```
(define-public (vote (proposal-id uint) (vote-for bool)))
```

Casts a vote on an active proposal. Each member may vote once per proposal. The vote tallies on the proposal are updated immediately.

**Parameters**:

| Name | Type | Description |
|---|---|---|
| `proposal-id` | `uint` | The ID of the proposal to vote on |
| `vote-for` | `bool` | `true` to vote in favor, `false` to vote against |

**Authorization**: Active members only. Member must not have already voted on this proposal.

**Returns**: `(ok true)` on success.

---

#### `finalize-proposal`

```
(define-public (finalize-proposal (proposal-id uint)))
```

Finalizes a proposal after its voting period has ended. This is the self-executing mechanism: anyone can call this function to trigger the state transition. If both quorum and approval thresholds are met, the proposal is marked as executed. If quorum is met but approval is not, the proposal is rejected. If quorum is not met, the proposal is marked as expired.

**Parameters**:

| Name | Type | Description |
|---|---|---|
| `proposal-id` | `uint` | The ID of the proposal to finalize |

**Authorization**: None (any caller can finalize an eligible proposal).

**Returns**: `(ok uint)` -- the resulting status code (`STATUS_EXECUTED`, `STATUS_REJECTED`, or `STATUS_EXPIRED`).

---

### Governance Parameters

#### `set-voting-period`

```
(define-public (set-voting-period (new-period uint)))
```

Updates the voting period for future proposals. Does not affect proposals that are already active.

**Parameters**:

| Name | Type | Description |
|---|---|---|
| `new-period` | `uint` | New voting period in Stacks blocks (must be greater than 0) |

**Authorization**: Contract owner only.

---

#### `set-quorum-threshold`

```
(define-public (set-quorum-threshold (new-quorum uint)))
```

Updates the quorum threshold -- the minimum percentage of members that must vote for a proposal to be considered valid.

**Parameters**:

| Name | Type | Description |
|---|---|---|
| `new-quorum` | `uint` | New quorum percentage, between 1 and 100 inclusive |

**Authorization**: Contract owner only.

---

#### `set-approval-threshold`

```
(define-public (set-approval-threshold (new-threshold uint)))
```

Updates the approval threshold -- the minimum percentage of "for" votes required for a proposal to pass.

**Parameters**:

| Name | Type | Description |
|---|---|---|
| `new-threshold` | `uint` | New approval percentage, between 1 and 100 inclusive |

**Authorization**: Contract owner only.

---

### Read-Only Functions

#### `get-proposal`

```
(define-read-only (get-proposal (proposal-id uint)))
```

Returns the full proposal record for the given ID, or `none` if the proposal does not exist.

---

#### `get-member`

```
(define-read-only (get-member (who principal)))
```

Returns the membership record for the given principal, or `none` if not registered.

---

#### `has-voted`

```
(define-read-only (has-voted (proposal-id uint) (who principal)))
```

Returns `true` if the given principal has cast a vote on the specified proposal, `false` otherwise.

---

#### `get-vote`

```
(define-read-only (get-vote (proposal-id uint) (who principal)))
```

Returns the vote record `{ vote: bool }` for the given principal on the specified proposal, or `none` if they have not voted.

---

#### `get-proposal-count`

```
(define-read-only (get-proposal-count))
```

Returns the total number of proposals that have been created.

---

#### `get-member-count`

```
(define-read-only (get-member-count))
```

Returns the current number of active members.

---

#### `get-governance-params`

```
(define-read-only (get-governance-params))
```

Returns a tuple with the current governance configuration:

```
{ voting-period: uint, quorum-threshold: uint, approval-threshold: uint }
```

---

#### `is-proposal-executed`

```
(define-read-only (is-proposal-executed (proposal-id uint)))
```

Returns `true` if the specified proposal has been executed, `false` otherwise (including if the proposal does not exist).

---

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) (v2.0 or later)
- [Stacks CLI](https://docs.stacks.co/) (for mainnet/testnet deployment)

### Setup

1. Install Clarinet:

```bash
curl -L https://github.com/hirosystems/clarinet/releases/latest/download/clarinet-linux-x64.tar.gz | tar xz
```

Or on macOS:

```bash
brew install clarinet
```

2. Create a new Clarinet project:

```bash
clarinet new autogovx
cd autogovx
```

3. Create the contract:

```bash
clarinet contract new autogovx
```

4. Replace the contents of `contracts/autogovx.clar` with the AutoGovX contract source code.

5. Verify the contract compiles:

```bash
clarinet check
```

### Running Tests

Create test files in the `tests/` directory and run them with:

```bash
clarinet test
```

### Interactive Console

Launch the Clarinet console to interact with the contract locally:

```bash
clarinet console
```

Example session:

```clarity
;; Initialize the contract (as deployer)
(contract-call? .autogovx initialize)

;; Add a member
(contract-call? .autogovx add-member 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)

;; Create a proposal (switch to a member address first in test)
(contract-call? .autogovx create-proposal "Increase treasury allocation" "Proposal to allocate 10% of treasury to development fund")

;; Vote on proposal 1
(contract-call? .autogovx vote u1 true)

;; Check proposal details
(contract-call? .autogovx get-proposal u1)
```

## Deployment

### Testnet

1. Configure your deployment plan in `settings/Devnet.toml` or generate a testnet deployment:

```bash
clarinet deployments generate --testnet
```

2. Review the generated deployment plan in `deployments/` and update the deployer address and network settings.

3. Deploy to testnet:

```bash
clarinet deployments apply --testnet
```

### Mainnet

1. Generate the mainnet deployment plan:

```bash
clarinet deployments generate --mainnet
```

2. Review and confirm all settings in the generated deployment file, including the deployer wallet, contract name, and fee estimates.

3. Deploy to mainnet:

```bash
clarinet deployments apply --mainnet
```

### Post-Deployment

After deploying the contract, the contract owner must call `initialize` to register themselves as the first member before any governance operations can begin.

## Usage Flow

1. **Initialize**: Contract owner calls `initialize` to become the first member.
2. **Add Members**: Contract owner calls `add-member` for each organization participant.
3. **Create Proposals**: Any active member calls `create-proposal` with a title and description.
4. **Vote**: Active members call `vote` with the proposal ID and their position (`true` for, `false` against).
5. **Finalize**: After the voting period ends (the block height exceeds the proposal's `expires-at` value), anyone calls `finalize-proposal` to resolve the outcome.
6. **Query Results**: Use `get-proposal` or `is-proposal-executed` to check the final status.

## License

This project is unlicensed. Add a license file as appropriate for your use case.