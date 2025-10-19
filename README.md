# Bitcoin-Backed Stablecoin Protocol (BTCS)

A robust Clarity smart contract implementing a Bitcoin-backed stablecoin protocol on the Stacks blockchain. BTCS maintains a 1:1 peg to USD through over-collateralization with Bitcoin, featuring automated liquidation, collateral management, and stability mechanisms.

## Overview

The Bitcoin-Backed Stablecoin Protocol enables users to:
- Deposit BTC collateral to mint BTCS stablecoins
- Maintain a minimum 150% collateral ratio for protocol stability
- Transfer and trade BTCS tokens
- Burn BTCS to withdraw collateral
- Participate in liquidation of undercollateralized positions

## Key Features

### 1. **Collateral Management**
- Users deposit BTC as collateral to mint BTCS
- Minimum collateral ratio: 150% (enforced on-chain)
- Real-time collateral ratio tracking per user
- Automatic liquidation of positions below minimum ratio

### 2. **Minting & Burning**
- Mint BTCS against BTC collateral with ratio validation
- Burn BTCS to withdraw proportional collateral
- Maximum supply cap: 1 trillion BTCS tokens
- Stability fee mechanism for protocol sustainability

### 3. **Token Transfers**
- Standard ERC20-like transfer functionality
- Approve/transfer-from pattern for delegated transfers
- Balance tracking and allowance management
- Prevents self-transfers and invalid amounts

### 4. **Liquidation System**
- Automatic liquidation of undercollateralized positions
- Liquidation queue tracking with timestamps
- Protects protocol solvency
- Incentivizes users to maintain healthy ratios

### 5. **Admin Controls**
- Contract owner can update BTC price feed
- Pause/unpause mechanism for emergency situations
- Fee withdrawal for protocol revenue
- Owner-only access controls

## Contract Functions

### Public Functions (State-Changing)

#### `mint(amount: uint, collateral-amount: uint) → bool`
Mint new BTCS tokens against BTC collateral.
- **Parameters:**
  - `amount`: BTCS tokens to mint
  - `collateral-amount`: BTC collateral to deposit
- **Requirements:** Collateral ratio ≥ 150%, amount > 0
- **Returns:** `true` on success

#### `burn(amount: uint) → uint`
Burn BTCS tokens and withdraw proportional collateral.
- **Parameters:** `amount` - BTCS tokens to burn
- **Returns:** Collateral amount returned
- **Requirements:** User has sufficient balance

#### `transfer(recipient: principal, amount: uint) → bool`
Transfer BTCS tokens to another account.
- **Parameters:**
  - `recipient`: Destination principal
  - `amount`: Tokens to transfer
- **Returns:** `true` on success

#### `approve(spender: principal, amount: uint) → bool`
Approve a spender to transfer tokens on your behalf.
- **Parameters:**
  - `spender`: Principal to approve
  - `amount`: Maximum tokens to spend
- **Returns:** `true` on success

#### `transfer-from(owner: principal, recipient: principal, amount: uint) → bool`
Transfer tokens from an approved account.
- **Parameters:**
  - `owner`: Token owner principal
  - `recipient`: Destination principal
  - `amount`: Tokens to transfer
- **Returns:** `true` on success

#### `liquidate(target: principal) → bool`
Liquidate an undercollateralized position.
- **Parameters:** `target` - Principal to liquidate
- **Requirements:** Target collateral ratio < 150%
- **Returns:** `true` on success

#### `update-btc-price(new-price: uint) → bool`
Update BTC price feed (admin only).
- **Parameters:** `new-price` - New BTC price in satoshis
- **Returns:** `true` on success

#### `set-pause(pause-state: bool) → bool`
Pause or unpause the contract (admin only).
- **Parameters:** `pause-state` - `true` to pause, `false` to resume
- **Returns:** `true` on success

#### `withdraw-fees(amount: uint) → bool`
Withdraw accumulated stability fees (admin only).
- **Parameters:** `amount` - Fees to withdraw
- **Returns:** `true` on success

### Read-Only Functions (View)

#### `get-balance(account: principal) → uint`
Get BTCS token balance of an account.

#### `get-collateral(account: principal) → uint`
Get BTC collateral deposited by an account.

#### `get-debt(account: principal) → uint`
Get BTCS debt (minted amount) of an account.

#### `get-collateral-ratio(account: principal) → uint`
Get current collateral ratio (in basis points, 10000 = 100%).

#### `get-total-supply() → uint`
Get total BTCS tokens in circulation.

#### `get-total-debt() → uint`
Get total BTCS debt across all users.

#### `get-total-collateral() → uint`
Get total BTC collateral locked in protocol.

#### `get-btc-price() → uint`
Get current BTC price used for calculations.

## Error Codes

| Code | Error | Description |
|------|-------|-------------|
| 1 | ERR-UNAUTHORIZED | Caller is not authorized (admin-only function) |
| 2 | ERR-INSUFFICIENT-BALANCE | Account has insufficient token balance |
| 3 | ERR-INSUFFICIENT-COLLATERAL | Collateral ratio below 150% minimum |
| 4 | ERR-INVALID-AMOUNT | Amount is zero or invalid |
| 5 | ERR-MAX-SUPPLY-EXCEEDED | Minting would exceed max supply cap |
| 6 | ERR-PRICE-FEED-ERROR | Price feed error |
| 7 | ERR-TRANSFER-FAILED | Token transfer failed |
| 100 | ERR-PAUSED | Contract is paused |
| 101 | ERR-SAME-RECIPIENT | Sender and recipient are the same |
| 102 | ERR-INSUFFICIENT-ALLOWANCE | Spender allowance insufficient |
| 103 | ERR-LIQUIDATION-FAILED | Liquidation conditions not met |

## Constants

- **DECIMALS:** 8 (standard for Bitcoin)
- **MAX-SUPPLY:** 1,000,000,000,000 BTCS
- **MIN-COLLATERAL-RATIO:** 15,000 basis points (150%)
- **STABILITY-FEE:** 50 basis points (0.5%)

## Usage Example

### Minting BTCS

```clarity
;; Deposit 1 BTC (100,000,000 satoshis) to mint 50,000 BTCS
(contract-call? .bitcoin-stablecoin mint u50000000000 u100000000)
