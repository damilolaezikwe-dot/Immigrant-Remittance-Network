# Overview

This pull request introduces the initial smart contracts for the Immigrant-Remittance-Network
as well as the supporting project configuration for local development and testing.

## Scope

- Add `transfer-router` contract implementing core remittance routing and accounting.
- Add `identity-compliance` contract implementing a simple identity and compliance registry.
- Wire both contracts into the existing Clarinet project configuration.

## transfer-router contract

The `transfer-router` contract focuses on modeling remittance intent and basic accounting
without performing any token transfers or cross-contract calls.

Key features:

- Registration of remittance corridors (e.g. `"USD-NGN"`, `"EUR-GHS"`) with base/quote assets.
- Simple fee and FX basis-point configuration per corridor.
- Creation of remittance records tying a sender, recipient, amount, and corridor together.
- State transitions for remittances: pending, claimed, and cancelled.
- Read-only helpers to query corridor definitions and remittance status.

All values are stored using `uint` amounts and basis points (`10000` bps = 100%), and
identifiers are represented as ASCII strings.

## identity-compliance contract

The `identity-compliance` contract provides an on-chain registry for identity identifiers
and their compliance state.

Key features:

- Registration of new identities keyed by an ASCII identifier with:
  - owner principal
  - metadata hash string
  - `kyc-verified` flag
  - `blocked` flag
- Optional admin principal that, when set, controls updates to compliance flags.
- Functions to:
  - set or clear KYC-verified status
  - block or unblock identities
  - update metadata hash (by owner or admin)
- Read-only helpers to retrieve identity details and to check:
  - if an identity is KYC-verified
  - if an identity is blocked
  - if an identity is currently allowed (KYC-verified and not blocked)

## Safety and simplicity

- No traits or cross-contract calls are used; both contracts are self-contained.
- Error conditions are represented using small, explicit error codes.
- State transitions are conservative and only change what is required.

## Testing and validation

- `clarinet check` is used to validate contract syntax and basic safety analysis.
- The project is wired for TypeScript/Vitest tests under the `tests/` directory for future
  unit test coverage.

## How to run checks

From the project root:

```bash
clarinet check
```

This command validates the Clarity contracts defined in `Clarinet.toml`.
