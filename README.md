# Decentralized-Tool-Leasing
## P2P Manufacturing Tool Leasing

A decentralized marketplace smart contract built on Stacks (Clarity) for peer-to-peer leasing of manufacturing equipment. Tool owners can list their assets, lessees can book them, and payments are held in escrow until the lease period is successfully completed.

## Overview

This contract enables trustless equipment rental by:

- Allowing tool owners to register and list manufacturing equipment
- Enabling lessees to book tools for a specified duration
- Holding payments in escrow within the contract
- Releasing funds to owners only after successful lease completion

## Contract Functions

### For Tool Owners

**`register-tool`** — Register a new tool for leasing.

| Parameter | Type | Description |
|-----------|------|-------------|
| `name` | string-ascii (64) | Name of the tool |
| `description` | string-utf8 (256) | Detailed description |
| `daily-rate` | uint | Daily rental rate in uSTX |

Returns the new `tool-id`.

**`set-tool-listing-status`** — Enable or disable a tool listing.

| Parameter | Type | Description |
|-----------|------|-------------|
| `tool-id` | uint | ID of the tool |
| `is-listed` | bool | Whether the tool is available |

**`claim-payment`** — Claim escrowed funds after a lease is marked complete.

| Parameter | Type | Description |
|-----------|------|-------------|
| `lease-id` | uint | ID of the completed lease |

### For Lessees

**`create-lease-agreement`** — Book a tool and deposit payment into escrow.

| Parameter | Type | Description |
|-----------|------|-------------|
| `tool-id` | uint | ID of the tool to lease |
| `lease-duration-in-blocks` | uint | Duration in Stacks blocks (~144 blocks/day) |

The total cost is calculated as `(days + 1) * daily-rate` and transferred to the contract.

**`confirm-lease-completion`** — Confirm the lease ended successfully (callable after the lease period ends).

| Parameter | Type | Description |
|-----------|------|-------------|
| `lease-id` | uint | ID of the lease to complete |

### Read-Only Functions

| Function | Description |
|----------|-------------|
| `get-tool-details(tool-id)` | Returns tool information |
| `get-lease-details(lease-id)` | Returns lease agreement details |
| `get-lease-status(lease-id)` | Returns current lease status |

## Lease Lifecycle

1. **Owner registers tool** → Tool is listed and available
2. **Lessee creates lease** → Status: `"booked"`, funds held in escrow
3. **Lease period elapses** → Lessee can confirm completion
4. **Lessee confirms** → Status: `"completed"`
5. **Owner claims payment** → Status: `"claimed"`, funds released

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | `ERR_UNAUTHORIZED` | Caller lacks permission |
| u101 | `ERR_TOOL_NOT_FOUND` | Tool ID doesn't exist |
| u102 | `ERR_LEASE_NOT_FOUND` | Lease ID doesn't exist |
| u103 | `ERR_INSUFFICIENT_FUNDS` | Lessee lacks required STX |
| u104 | `ERR_LEASE_PERIOD_INVALID` | Duration must be > 0 |
| u105 | `ERR_TOOL_UNAVAILABLE` | Tool is not currently listed |
| u106 | `ERR_LEASE_NOT_ACTIVE` | Lease is not in bookable state |
| u107 | `ERR_LEASE_NOT_COMPLETED` | Lease period hasn't ended or isn't confirmed |
| u108 | `ERR_FUNDS_ALREADY_CLAIMED` | Payment already withdrawn |

## Usage Example

```clarity
;; Owner lists a CNC machine at 50 STX/day
(contract-call? .p2p-leasing register-tool 
  "CNC Router" 
  u"Industrial 3-axis CNC router, 4x8 ft bed" 
  u50000000)

;; Lessee books it for ~7 days (1008 blocks)
(contract-call? .p2p-leasing create-lease-agreement u1 u1008)

;; After lease period, lessee confirms
(contract-call? .p2p-leasing confirm-lease-completion u1)

;; Owner claims payment
(contract-call? .p2p-leasing claim-payment u1)
```

## Notes

- Block time is approximated at 144 blocks per day
- The contract uses `as-contract` for escrow functionality
- Dispute resolution (`"disputed"` status) is defined but not yet implemented