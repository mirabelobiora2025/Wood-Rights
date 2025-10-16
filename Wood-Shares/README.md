# Sustainable Forestry Asset Tokenization Platform

## Overview

This smart contract enables fractional ownership of forest timber rights through blockchain tokenization. Forest owners can register parcels, issue tokens representing ownership shares, and distribute harvest revenues to token holders based on environmental compliance verification.

## Key Features

- Fractional ownership of forest timber rights through tokenization
- Environmental compliance verification by authorized auditors
- Automated revenue distribution based on token holdings
- Comprehensive parcel registry with geolocation data
- Transaction history tracking and user reputation system
- Emergency pause mechanism for platform security

## Contract Constants

### Geographic Boundaries
- Maximum latitude: 90,000,000 micro-degrees
- Minimum latitude: -90,000,000 micro-degrees
- Maximum longitude: 180,000,000 micro-degrees
- Minimum longitude: -180,000,000 micro-degrees

### System Parameters
- Maximum sustainability score: 100
- Minimum reputation score: 100
- Percentage multiplier: 100

## Core Data Structures

### Parcel Registry
Each forest parcel contains:
- Owner principal address
- Geographic coordinates (latitude/longitude)
- Hectare size and estimated timber volume
- Primary tree species
- Planting and harvest dates
- Environmental certification information
- Token supply and pricing details
- Verification and harvest status
- Optional metadata URI

### Ownership Ledger
Tracks token holdings for each user-parcel combination.

### User Profiles
Contains:
- Reputation score
- Transaction count
- Verification status
- Registration timestamp

### Audit Records
Post-harvest environmental assessments including:
- Harvested volume
- Compliance score
- Auditor information
- Report URI

## Public Functions

### User Management

#### initialize-user-profile
Creates a new user profile with default values.

**Returns:** `(ok true)`

### Parcel Management

#### register-parcel
Registers a new forest parcel with complete details and tokenization parameters.

**Parameters:**
- `latitude-coordinate` (int): Parcel latitude in micro-degrees
- `longitude-coordinate` (int): Parcel longitude in micro-degrees
- `hectare-size` (uint): Size of parcel in hectares
- `primary-species` (string-ascii 50): Primary tree species
- `estimated-volume` (uint): Estimated timber volume
- `planting-date` (uint): Block height of planting
- `harvest-date` (uint): Expected harvest block height
- `certification-info` (string-ascii 100): Environmental certification details
- `total-token-supply` (uint): Total tokens to issue
- `token-unit-price` (uint): Price per token in microSTX
- `metadata-uri` (optional string-ascii 256): URI to additional metadata

**Returns:** `(ok parcel-id)`

**Validations:**
- Platform must not be paused
- Coordinates must be within valid geographic bounds
- Species name must not be empty
- All numeric values must be positive
- Harvest date must be after planting date and in the future
- Certification info must be provided

#### update-metadata
Updates the metadata URI for a parcel (owner only).

**Parameters:**
- `parcel-id` (uint): Parcel identifier
- `new-metadata-uri` (string-ascii 256): New metadata URI

**Returns:** `(ok true)`

### Token Trading

#### purchase-tokens
Purchase timber rights tokens from the parcel owner.

**Parameters:**
- `parcel-id` (uint): Parcel identifier
- `token-quantity` (uint): Number of tokens to purchase

**Returns:** `(ok true)`

**Validations:**
- Platform must not be paused
- Sufficient tokens must be available
- Buyer cannot be the parcel owner
- Payment is automatically transferred to owner

#### transfer-tokens
Transfer tokens between platform users.

**Parameters:**
- `recipient-principal` (principal): Recipient address
- `parcel-id` (uint): Parcel identifier
- `token-quantity` (uint): Number of tokens to transfer

**Returns:** `(ok true)`

**Validations:**
- Platform must not be paused
- Sender must have sufficient balance
- Cannot transfer to self

### Environmental Compliance

#### verify-environmental-compliance
Mark a parcel as environmentally verified (authorized auditors only).

**Parameters:**
- `parcel-id` (uint): Parcel identifier

**Returns:** `(ok true)`

**Authorization:** Authorized auditors only

#### submit-audit-report
Submit post-harvest environmental audit report.

**Parameters:**
- `parcel-id` (uint): Parcel identifier
- `harvested-volume` (uint): Actual harvested volume
- `compliance-score` (uint): Environmental compliance score (0-100)
- `report-uri` (string-ascii 256): URI to full audit report

**Returns:** `(ok true)`

**Authorization:** Authorized auditors only

**Validations:**
- Harvest date must have passed
- Compliance score must be between 0-100
- Report URI must be provided

### Revenue Distribution

#### claim-harvest-revenue
Claim proportional harvest revenue based on token ownership.

**Parameters:**
- `parcel-id` (uint): Parcel identifier

**Returns:** `(ok revenue-amount)`

**Process:**
1. Verifies harvest completion via audit report
2. Calculates proportional share based on token holdings
3. Transfers revenue to token holder
4. Burns claimed tokens

**Formula:**
```
holder-percentage = (holder-balance * 100) / total-supply
total-revenue = harvested-volume * timber-price-per-unit
claimant-share = (total-revenue * holder-percentage) / 100
```

### Administrative Functions

#### authorize-auditor
Add a new authorized environmental auditor.

**Parameters:**
- `auditor-principal` (principal): Auditor address

**Returns:** `(ok true)`

**Authorization:** Contract administrator only

#### revoke-auditor
Remove auditor authorization.

**Parameters:**
- `auditor-principal` (principal): Auditor address

**Returns:** `(ok true)`

**Authorization:** Contract administrator only

#### pause-platform
Suspend all platform operations in emergency.

**Returns:** `(ok true)`

**Authorization:** Contract administrator only

#### unpause-platform
Resume normal platform operations.

**Returns:** `(ok true)`

**Authorization:** Contract administrator only

#### update-timber-price
Update the base timber market price.

**Parameters:**
- `new-price` (uint): New price per unit in microSTX

**Returns:** `(ok true)`

**Authorization:** Contract administrator only

## Read-Only Functions

### get-parcel-details
Retrieve complete parcel information by identifier.

**Parameters:** `parcel-id` (uint)

**Returns:** Optional parcel data

### get-token-balance
Check token balance for a specific user and parcel.

**Parameters:**
- `user-principal` (principal)
- `parcel-id` (uint)

**Returns:** Token balance (uint)

### get-total-parcels
Query total number of registered forest parcels.

**Returns:** Total count (uint)

### get-platform-status
Check if platform operations are currently suspended.

**Returns:** Boolean (true if paused)

### get-user-profile
Retrieve user profile and reputation information.

**Parameters:** `user-principal` (principal)

**Returns:** Optional user profile data

### get-audit-report
Get environmental audit report for completed harvest.

**Parameters:** `parcel-id` (uint)

**Returns:** Optional audit record

### is-authorized-auditor
Verify if address is an authorized environmental auditor.

**Parameters:** `auditor-principal` (principal)

**Returns:** Boolean

### calculate-token-value
Calculate total value of token holdings for a parcel.

**Parameters:**
- `parcel-id` (uint)
- `token-quantity` (uint)

**Returns:** `(ok total-value)` or error

### is-harvest-ready
Determine if parcel has reached harvest readiness.

**Parameters:** `parcel-id` (uint)

**Returns:** `(ok boolean)` or error

## Error Codes

- `ERR-UNAUTHORIZED-ACCESS` (100): Caller lacks required permissions
- `ERR-PARCEL-NOT-FOUND` (101): Parcel ID does not exist
- `ERR-RESOURCE-EXISTS` (102): Resource already exists
- `ERR-INVALID-AMOUNT` (103): Invalid numerical value
- `ERR-INSUFFICIENT-BALANCE` (104): Insufficient token balance
- `ERR-INVALID-TIMESTAMP` (105): Invalid date/time value
- `ERR-HARVEST-EXPIRED` (106): Harvest period has expired
- `ERR-HARVEST-NOT-READY` (107): Harvest not yet completed
- `ERR-INVALID-COORDINATES` (108): Geographic coordinates out of bounds
- `ERR-INVALID-SPECIES` (109): Invalid species information
- `ERR-TRANSFER-FAILED` (110): Token transfer failed
- `ERR-INVALID-INPUT` (111): Invalid input parameters

## Usage Workflow

### For Forest Owners

1. Call `initialize-user-profile` to create account
2. Call `register-parcel` with complete forest details
3. Set token pricing and supply
4. Wait for buyers to purchase tokens via `purchase-tokens`
5. Receive payment automatically upon token sales

### For Investors

1. Call `initialize-user-profile` to create account
2. Browse available parcels using `get-parcel-details`
3. Purchase tokens via `purchase-tokens`
4. Wait for harvest completion
5. Claim proportional revenue via `claim-harvest-revenue`

### For Auditors

1. Receive authorization via `authorize-auditor` (admin action)
2. Verify environmental compliance via `verify-environmental-compliance`
3. Submit post-harvest audit via `submit-audit-report`

## Security Considerations

- All token transfers are atomic and protected by balance checks
- Platform can be paused in emergency situations
- Auditor whitelist prevents unauthorized compliance verification
- Owner-only functions enforce strict access control
- Coordinate validation prevents invalid geographic data
- Timestamp validation ensures logical date ordering

## Development Notes

- Contract uses Clarity language for Stacks blockchain
- All geographic coordinates stored as micro-degrees (1/1,000,000 of a degree)
- Block height used for timestamps
- Revenue calculation uses integer arithmetic with percentage multiplier
- Token burning occurs upon revenue claim to prevent double-claiming