# **BitCarbon Protocol**

### *Bitcoin-Anchored Carbon Credit Registry*

---

## 🪙 Overview

**BitCarbon** is a decentralized carbon credit registry that leverages **Bitcoin’s immutability** and **Stacks smart contracts** to create a verifiable, transparent, and programmable carbon economy.

It enables **land stewards** and **environmental restoration projects** to tokenize measurable ecological impact as **fungible carbon credits** backed by satellite-monitored data and verified through trusted **oracle networks**.

By anchoring all records to Bitcoin, BitCarbon ensures **permanent, censorship-resistant auditability** for global carbon markets.

---

## 🌍 System Overview

BitCarbon connects **real-world environmental restoration** to **on-chain financial primitives** through a modular architecture:

| Layer                  | Component                               | Function                                                                                                                                     |
| ---------------------- | --------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------- |
| **Bitcoin Layer (L1)** | Immutable Ledger                        | Anchors all Stacks blocks, providing tamper-proof audit trail for carbon credit issuance and reversal events.                                |
| **Stacks Layer (L2)**  | Clarity Smart Contracts                 | Hosts the BitCarbon protocol logic for project registration, oracle verification, credit issuance, insurance pooling, and settlements.       |
| **Oracle Network**     | Verification Agents                     | Authorized data oracles confirm satellite and IoT-sourced sequestration data and environmental reversal events (fires, deforestation, etc.). |
| **Participants**       | Project Owners, Investors, Contributors | Register projects, mint and trade carbon credits, contribute to insurance pools, and manage environmental assets.                            |

---

## 🧩 Core Features

* **Trustless Project Registry:**
  Each restoration project is registered with precise geospatial bounds and metadata for ecosystem type, size, and verification history.

* **Oracle-Governed Verification:**
  Authorized oracles validate sequestration data to mint verified carbon credits.

* **Fungible Carbon Credits:**
  Each credit represents **1 metric ton of CO₂ sequestered**, subdivided into **micro-credits (1,000,000 units)** for granular trading.

* **Insurance Mechanism:**
  A native insurance pool protects projects and credit holders from environmental reversals such as wildfires or illegal deforestation.

* **Bitcoin Settlement Layer:**
  Every action and state change is anchored to Bitcoin via Stacks, ensuring permanent traceability and proof-of-impact.

---

## ⚙️ Contract Architecture

```
+---------------------------------------------------------------+
|                        BitCarbon Contract                     |
|---------------------------------------------------------------|
|                                                               |
|   [1] Project Management                                      |
|        • register-project                                     |
|        • update-project-status                                |
|                                                               |
|   [2] Credit Operations                                       |
|        • verify-and-mint (oracle verified)                    |
|        • transfer-credits                                     |
|                                                               |
|   [3] Insurance Module                                        |
|        • contribute-to-insurance                              |
|        • report-reversal (oracle verified)                    |
|                                                               |
|   [4] Oracle Governance                                       |
|        • authorize-oracle                                     |
|        • revoke-oracle                                        |
|                                                               |
|   [5] Read-only Queries                                       |
|        • get-project, get-user-balance, get-insurance-pool    |
|        • get-total-credits-minted, get-contract-stats         |
|                                                               |
+---------------------------------------------------------------+
```

---

## 🧠 Data Model

| Structure              | Description                                                                                                           |
| ---------------------- | --------------------------------------------------------------------------------------------------------------------- |
| **projects**           | Stores metadata for all registered restoration projects (owner, coordinates, area, type, status, insurance coverage). |
| **authorized-oracles** | Registry of oracle addresses permitted to perform verification and reversal reporting.                                |
| **project-credits**    | Tracks credit ownership per project and participant.                                                                  |
| **insurance-pool**     | Tracks STX contributions, coverage levels, contributors, and payout claims per project.                               |
| **reversal-events**    | Records verified environmental reversals and associated compensations.                                                |
| **user-balances**      | Tracks fungible carbon credit balances for all participants.                                                          |

---

## 🔄 Lifecycle & Data Flow

1. **Project Registration**

   * Land steward calls `register-project` with geospatial and ecosystem data.
   * Contract validates coordinates and area size, assigns a project ID.

2. **Verification & Credit Minting**

   * Authorized oracle calls `verify-and-mint` after confirming sequestration via external data.
   * Fungible carbon credits are minted to the project owner’s wallet.
   * State updates occur for project, balance, and total credits.

3. **Insurance Pooling**

   * Any participant contributes STX to insure projects via `contribute-to-insurance`.
   * STX locked in the pool accrues coverage for the project.

4. **Reversal Reporting**

   * In case of environmental loss, oracle reports through `report-reversal`.
   * Credits are burned proportionally; insured STX is paid as compensation.

5. **Trading & Settlement**

   * Holders can freely transfer credits via `transfer-credits`.
   * Every transaction is finalized on Bitcoin through the Stacks chain.

---

## 🧱 Key Constants

| Constant           | Description                                | Default     |
| ------------------ | ------------------------------------------ | ----------- |
| `MIN_PROJECT_SIZE` | Minimum project area in m²                 | `1000`      |
| `INSURANCE_RATE`   | Coverage rate applied to STX contributions | `10%`       |
| `CREDITS_PER_TON`  | Micro-credit units per ton CO₂             | `1,000,000` |

---

## 🧩 Oracle Interface

Defined through the `oracle-trait`:

```clarity
(define-trait oracle-trait
  (
    (verify-sequestration (uint uint) (response uint uint))
    (report-reversal (uint uint) (response bool uint))
  )
)
```

Oracles implementing this trait can perform verification duties by invoking authorized entrypoints with real-world data proofs.

---

## 🔐 Security & Trust Model

* **Bitcoin Anchoring:** All state changes are finalized on Bitcoin, ensuring immutability.
* **Oracle Authorization:** Only explicitly authorized principals can trigger verification or reversal events.
* **Reversal Insurance:** Built-in risk mitigation ensures compensation against ecological reversals.
* **On-Chain Transparency:** Every project, credit issuance, and reversal is publicly auditable.

---

## 📊 Read-Only Endpoints

| Function                          | Purpose                      |
| --------------------------------- | ---------------------------- |
| `get-project (id)`                | Fetch project details        |
| `get-user-balance (principal)`    | Query credit holdings        |
| `get-insurance-pool (project-id)` | Inspect pool data            |
| `get-total-credits-minted`        | Returns total credits issued |
| `get-contract-stats`              | Returns key system metrics   |

---

## 🧭 Deployment & Integration

1. **Deploy Contract:**
   Upload and deploy the BitCarbon Clarity contract to the Stacks mainnet or testnet.

2. **Authorize Oracles:**
   Admin registers verification oracles using `authorize-oracle`.

3. **Integrate Frontend:**
   Build interfaces for:

   * Project registration dashboards
   * Oracle verification tools
   * Insurance contribution panels
   * Credit trading markets

4. **Data Sources:**
   External oracle services (e.g., satellite imagery APIs, on-chain IoT feeds) should periodically report verified carbon sequestration data.

---

## 📚 Example Workflow

```clarity
;; 1. Register new project
(contract-call? .bitcarbon register-project -65000000 -64900000 2000000 2010000 u10000 "forest")

;; 2. Oracle verifies and mints 50 tons of sequestration
(contract-call? .bitcarbon verify-and-mint u1 u50)

;; 3. Contribute to insurance
(contract-call? .bitcarbon contribute-to-insurance u1 u5000)

;; 4. Transfer credits
(contract-call? .bitcarbon transfer-credits u25000000 'ST12345...)

;; 5. Oracle reports reversal (10 tons lost)
(contract-call? .bitcarbon report-reversal u1 u10)
```

---

## 🧩 Future Extensions

* Integration with **DeFi markets** for carbon credit collateralization
* **NFT-bound project certificates** for transparent verification
* Cross-chain bridging via **SatoshiLink or BTC<->Stacks interoperability**
* Dynamic pricing or staking incentives for credit holders

---

## 🧾 License

Licensed under the **MIT License** — open-source and free to build upon for climate-positive innovation.
