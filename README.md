# Immigrant-Remittance-Network

Immigrant-Remittance-Network is a Clarity-based smart contract system for low-fee cross-border money transfers.
It focuses on instant settlement, transparent FX rates, and regulatory compliance for immigrants sending
remittances home.

The system is intentionally simple and self-contained: there are no cross-contract calls and no trait usage.
All logic lives in two core contracts:

- `transfer-router` – routes remittances between senders and recipients, handling fees and FX quotes.
- `identity-compliance` – records verified identities and compliance status for senders and recipients.

## High-level architecture

The project is a single Clarinet workspace containing two smart contracts. Each contract is independent
and can be reasoned about in isolation. Contracts communicate only through on-chain state and events
observable by off-chain indexers or application code.

### transfer-router contract

`transfer-router` is responsible for:

- Registering remittance corridors (e.g. US → NGN, EU → GHS) with metadata such as base and quote assets.
- Quoting an exchange rate and protocol fee for a given corridor.
- Allowing a sender to create a remittance, locking the funds amount and metadata.
- Allowing the designated recipient to claim a remittance.
- Allowing the sender to cancel an unclaimed remittance.
- Emitting on-chain events (via return values) that off-chain services can index for fulfillment.

All balances are tracked as integer token amounts and basis points (bps) for fees and FX spreads.
No external token transfers are modeled in this contract; instead, the contract focuses on
remittance intent and accounting state.

### identity-compliance contract

`identity-compliance` is responsible for:

- Registering identities (both senders and recipients) with a stable identifier and metadata hash.
- Marking identities as KYC-verified.
- Marking identities as blocked due to sanctions or risk rules.
- Allowing updates to identity metadata by an admin.
- Exposing read-only views over identity status so off-chain services can enforce compliance.

The contract stores only hashes and boolean flags on-chain; detailed PII is handled entirely off-chain.
This keeps the protocol compliant and privacy-preserving.

## Core data model

### Common conventions

- **Amounts** are represented as unsigned integers (`uint`) in the smallest denomination of the asset.
- **Fees and FX spreads** are represented in basis points (`uint`), where `10000` bps = 100%.
- **Identifiers** such as corridors and identities are represented as ASCII strings (`(string-ascii ...)`).
- **Status flags** are boolean (`bool`) or small enums encoded as integers.

### transfer-router storage

`transfer-router` maintains:

- A map of remittance corridors keyed by corridor ID.
- A map of remittances keyed by a remittance ID.
- Per-remittance status tracking (pending, claimed, cancelled).

### identity-compliance storage

`identity-compliance` maintains:

- A map of identities keyed by an identity ID.
- For each identity: metadata hash, KYC verified flag, and blocked flag.

## Development workflow

This project uses Clarinet for local development.

- **Project initialization**: created with `clarinet new Immigrant-Remittance-Network`.
- **Contract creation** (on the development branch):
  - `clarinet contract new transfer-router`
  - `clarinet contract new identity-compliance`
- **Static checks**:
  - `clarinet check`

The `package.json` includes a Vitest-based test setup that can be extended with contract tests in `tests/`.

## Branching model

- `main` – contains only project initialization files (Clarinet.toml, package.json, configs) and this README.
- `development` – contains the actual `.clar` contract implementations and PR details.

New functionality should be implemented on `development` and merged into `main` via a pull request.

## Files of interest

- `Clarinet.toml` – Clarinet project configuration.
- `contracts/transfer-router.clar` – remittance routing logic (created on development branch).
- `contracts/identity-compliance.clar` – identity and compliance registry (created on development branch).
- `PR-DETAILS.md` – pull request description and change log (created on development branch).

## Running checks

From the project root:

```bash
clarinet check
```

This validates all `.clar` files for syntax and basic safety analysis.

## Future extensions

The current implementation is intentionally minimal. Potential future improvements include:

- Integrating with fungible token contracts for actual asset transfers.
- Adding time-locks and expiry windows for unclaimed remittances.
- Exposing richer reporting views for corridor volumes and risk metrics.
- Modeling tiered fee schedules per corridor and per user segment.
