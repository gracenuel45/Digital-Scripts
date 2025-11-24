# Digital Script Licensing Marketplace

A decentralized smart contract platform built on Stacks blockchain that enables content creators to monetize their scripts through flexible licensing models with automated royalty distribution and transparent revenue tracking.

## Overview

This smart contract provides a complete marketplace infrastructure for digital script licensing, supporting multiple license tiers, automated payment distribution, and community review systems. The platform facilitates direct transactions between script creators and licensees while maintaining transparent revenue tracking and ensuring fair compensation through automated royalty distribution.

## Features

### Core Functionality

- **Script Publishing**: Creators can list their scripts with customizable pricing for different license tiers
- **Multi-Tier Licensing**: Support for Personal, Commercial, Exclusive, and Unlimited license types
- **Automated Payment Distribution**: Instant payment splitting between creators and platform treasury
- **Revenue Tracking**: Comprehensive earnings monitoring for content creators
- **License Management**: Automated validation and expiration tracking for time-limited licenses
- **Community Reviews**: Rating and review system restricted to license holders
- **Creator Withdrawals**: Self-service earnings withdrawal for creators

### License Tiers

1. **Personal License**: Individual non-commercial use with one-year validity
2. **Commercial License**: Business and commercial projects with one-year validity
3. **Exclusive License**: Sole rights with permanent validity
4. **Unlimited License**: Perpetual unrestricted usage rights

## Technical Specifications

### Platform Constants

- Platform Fee: 2.5% (250 basis points)
- Maximum Royalty Rate: 10% (1000 basis points)
- License Duration (Personal/Commercial): 365 days
- Content Hash Length: 44-64 characters (IPFS/Arweave compatible)

### Error Codes

- `ERR-UNAUTHORIZED-ACCESS (u100)`: User lacks permission for the operation
- `ERR-SCRIPT-NOT-FOUND (u101)`: Script identifier does not exist
- `ERR-INSUFFICIENT-PAYMENT (u102)`: Payment amount below required threshold
- `ERR-SCRIPT-ALREADY-EXISTS (u103)`: Script ID already registered
- `ERR-INVALID-LICENSE-TYPE (u104)`: Unsupported license tier requested
- `ERR-LICENSE-EXPIRED (u105)`: License validity period has ended
- `ERR-SCRIPT-NOT-ACTIVE (u106)`: Script listing is currently inactive
- `ERR-INVALID-PRICE (u107)`: Price must be greater than zero
- `ERR-TRANSFER-FAILED (u108)`: STX token transfer unsuccessful
- `ERR-ALREADY-PURCHASED (u109)`: License already acquired by user
- `ERR-INVALID-ROYALTY-RATE (u110)`: Royalty rate exceeds maximum allowed
- `ERR-INVALID-INPUT (u111)`: Input validation failed
- `ERR-INVALID-RATING (u112)`: Rating must be between 1-5 stars

## Public Functions

### publish-script

Publishes a new script to the marketplace with pricing and metadata.

**Parameters:**
- `title`: Script title (max 100 characters)
- `description`: Detailed description (max 500 characters)
- `genre`: Content category (max 50 characters)
- `content-hash`: Decentralized storage reference (44-64 characters)
- `personal-tier-price`: Price for personal license (microSTX)
- `commercial-tier-price`: Price for commercial license (microSTX)
- `exclusive-tier-price`: Price for exclusive/unlimited license (microSTX)
- `royalty-rate`: Creator royalty percentage in basis points (max 1000)

**Returns:** Script identifier (uint)

### acquire-license

Purchases a license for a published script with automated payment distribution.

**Parameters:**
- `script-identifier`: Unique script ID
- `desired-tier`: License type (1=Personal, 2=Commercial, 3=Exclusive, 4=Unlimited)

**Returns:** Boolean success indicator

**Payment Flow:**
1. Full payment transferred from buyer to contract
2. Creator receives payment minus platform fee (97.5%)
3. Platform treasury receives commission (2.5%)
4. License record created with validity terms

### withdraw-creator-earnings

Allows creators to withdraw their accumulated available balance.

**Parameters:** None

**Returns:** Amount withdrawn (uint)

### toggle-script-availability

Enables or disables a script listing (creator-only operation).

**Parameters:**
- `script-identifier`: Unique script ID
- `active-status`: Boolean to activate or deactivate

**Returns:** Boolean success indicator

### submit-script-review

Allows license holders to submit ratings and reviews for purchased scripts.

**Parameters:**
- `script-identifier`: Unique script ID
- `star-rating`: Rating from 1-5 stars
- `review-content`: Review text (max 300 characters)

**Returns:** Boolean success indicator

**Requirements:** Must own a license for the script

### update-treasury-address

Administrative function to update the platform treasury wallet (owner-only).

**Parameters:**
- `new-treasury-wallet`: New treasury principal address

**Returns:** Boolean success indicator

## Read-Only Functions

### fetch-script-metadata

Retrieves complete metadata for a script listing.

**Parameters:**
- `script-identifier`: Unique script ID

**Returns:** Script data map or none

### check-license-validity

Checks license status including expiration and validity.

**Parameters:**
- `script-identifier`: Unique script ID
- `licensee-wallet`: License holder's principal
- `tier-type`: License tier identifier

**Returns:** License status map or none

### fetch-creator-balance

Returns creator's complete earnings breakdown.

**Parameters:**
- `creator-wallet`: Creator's principal address

**Returns:** Balance data including lifetime revenue, available balance, and withdrawn total

### fetch-user-review

Retrieves a specific review submitted by a user.

**Parameters:**
- `script-identifier`: Unique script ID
- `reviewer-wallet`: Reviewer's principal address

**Returns:** Review data or none

### verify-active-license

Quick check for active, non-expired licenses.

**Parameters:**
- `script-identifier`: Unique script ID
- `licensee-wallet`: License holder's principal
- `tier-type`: License tier identifier

**Returns:** Boolean validity status

### get-current-script-counter

Returns the next available script identifier.

**Returns:** Next script ID (uint)

### get-treasury-wallet-address

Returns the current platform treasury wallet address.

**Returns:** Treasury principal address

## Data Structures

### script-registry

Stores complete metadata for each published script including pricing, ownership, and sales statistics.

### license-records

Tracks all license acquisitions with validity periods and payment information.

### creator-balances

Maintains earning records for each content creator with withdrawal history.

### user-reviews

Stores community feedback with ratings and review text from license holders.

## Usage Examples

### Publishing a Script

```clarity
(contract-call? .marketplace publish-script
    u"Cyberpunk Adventure Script"
    u"A thrilling cyberpunk narrative with rich character development"
    u"Science Fiction"
    "QmX7Kg9VhYzN8sP2qR3tL6mF4kJ9hB8vW5cD1eA2fG3hI4j"
    u1000000  ;; 1 STX for personal
    u5000000  ;; 5 STX for commercial
    u50000000 ;; 50 STX for exclusive
    u500      ;; 5% royalty rate
)
```

### Acquiring a License

```clarity
(contract-call? .marketplace acquire-license u1 u2) ;; Script #1, Commercial license
```

### Withdrawing Earnings

```clarity
(contract-call? .marketplace withdraw-creator-earnings)
```

### Submitting a Review

```clarity
(contract-call? .marketplace submit-script-review
    u1
    u5
    u"Excellent script with compelling dialogue and well-developed characters!"
)
```