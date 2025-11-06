# Digital Learning Content Marketplace Contract

A blockchain-based smart contract platform built on Stacks that connects educators with learners by enabling the publication, discovery, and purchase of digital educational materials.

## Overview

This smart contract provides a decentralized marketplace where educators can publish educational content and students can purchase time-limited access to that content. The platform handles automated payment distribution with commission management and transparent access control.

## Key Features

- **Content Publishing**: Educators can create and publish educational materials with customizable pricing
- **Time-Limited Access**: Students receive access to purchased content for a defined period (90,000 blocks)
- **Automated Payment Distribution**: Payments are automatically split between content creators and the platform
- **Commission Management**: Configurable platform commission rate (default 2.5%, max 25%)
- **Access Control**: Built-in verification system for checking active access rights
- **Content Management**: Creators can update or deactivate their published content
- **Access Renewal**: Students can extend their access period for previously purchased content

## Technical Specifications

### Constants

- **Maximum Content Per Creator**: 100 items
- **Access Validity Period**: 90,000 blocks (approximately 6 months)
- **Commission Base Points**: 10,000 (for basis point calculations)
- **Maximum Commission Rate**: 2,500 basis points (25%)
- **Default Commission Rate**: 250 basis points (2.5%)

### Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | ERR-UNAUTHORIZED-ACCESS | Caller lacks required permissions |
| u101 | ERR-RESOURCE-NOT-FOUND | Requested content or record does not exist |
| u102 | ERR-DUPLICATE-ENTRY | Attempting to create duplicate entry |
| u103 | ERR-PERMISSION-DENIED | User not authorized for this action |
| u104 | ERR-INSUFFICIENT-FUNDS | Not enough STX for transaction |
| u105 | ERR-INVALID-PRICE | Price value is invalid |
| u106 | ERR-CONTENT-UNAVAILABLE | Content is deactivated or unavailable |
| u107 | ERR-INVALID-INPUT | Input validation failed |

## Data Structures

### Content Registry

Stores metadata for all published educational content:

```clarity
{
  creator-address: principal,
  content-title: (string-ascii 100),
  content-description: (string-utf8 500),
  price-microstacks: uint,
  topic-category: (string-ascii 50),
  published-at-block: uint,
  currently-available: bool
}
```

### Student Access Records

Tracks purchase history and access expiration:

```clarity
{
  acquired-at-block: uint,
  expires-at-block: uint
}
```

## Public Functions

### Content Creation and Management

#### create-content

Creates and publishes new educational content to the marketplace.

**Parameters:**
- `title` (string-ascii 100): Content title (1-100 characters)
- `description` (string-utf8 500): Content description (1-500 characters)
- `price` (uint): Price in microstacks (must be > 0)
- `category` (string-ascii 50): Topic category (1-50 characters)

**Returns:** Content ID (uint) on success

**Example:**
```clarity
(contract-call? .marketplace create-content 
  "Introduction to Blockchain" 
  "A comprehensive guide covering blockchain fundamentals" 
  u1000000 
  "Technology")
```

#### update-content

Allows content creators to update their published content details.

**Parameters:**
- `content-id` (uint): ID of the content to update
- `new-title` (string-ascii 100): Updated title
- `new-description` (string-utf8 500): Updated description
- `new-price` (uint): Updated price
- `new-category` (string-ascii 50): Updated category

**Authorization:** Only the original content creator

**Returns:** Boolean indicating success

#### deactivate-content

Makes content unavailable for new purchases while preserving existing access rights.

**Parameters:**
- `content-id` (uint): ID of the content to deactivate

**Authorization:** Content creator or contract owner

**Returns:** Boolean indicating success

### Student Functions

#### acquire-content

Purchases access to educational content with automatic payment distribution.

**Parameters:**
- `content-id` (uint): ID of the content to purchase

**Process:**
1. Validates content availability
2. Transfers creator earnings to content creator
3. Transfers platform commission to contract owner
4. Creates access record with expiration date
5. Adds content to student's library

**Returns:** Boolean indicating success

**Example:**
```clarity
(contract-call? .marketplace acquire-content u1)
```

#### renew-content-access

Extends the access period for previously purchased content.

**Parameters:**
- `content-id` (uint): ID of the content to renew

**Requirements:**
- Must have previously purchased the content
- Content must still be available

**Returns:** Boolean indicating success

### Administrative Functions

#### adjust-commission-rate

Updates the platform commission rate.

**Parameters:**
- `new-rate-basis-points` (uint): New commission rate in basis points (max 2500)

**Authorization:** Contract owner only

**Example:**
```clarity
(contract-call? .marketplace adjust-commission-rate u300) ;; Sets to 3%
```

#### withdraw-fees

Allows contract owner to withdraw accumulated platform fees.

**Parameters:**
- `withdrawal-amount` (uint): Amount in microstacks to withdraw

**Authorization:** Contract owner only

**Returns:** Transfer result

## Read-Only Functions

### check-purchase-exists

Verifies if a student has purchased specific content.

**Parameters:**
- `student-address` (principal): Student's wallet address
- `content-id` (uint): Content ID to check

**Returns:** Boolean

### check-content-availability

Checks if content is currently available for purchase.

**Parameters:**
- `content-id` (uint): Content ID to check

**Returns:** Boolean

### fetch-content-info

Retrieves complete information about a content item.

**Parameters:**
- `content-id` (uint): Content ID to query

**Returns:** Optional content data structure

### fetch-creator-content

Gets all content IDs published by a specific creator.

**Parameters:**
- `creator-address` (principal): Creator's wallet address

**Returns:** Optional list of content IDs

### fetch-student-library

Retrieves all content IDs owned by a student.

**Parameters:**
- `student-address` (principal): Student's wallet address

**Returns:** Optional list of content IDs

### fetch-access-details

Gets purchase and access information for a specific transaction.

**Parameters:**
- `student-address` (principal): Student's wallet address
- `content-id` (uint): Content ID

**Returns:** Optional access record

### verify-active-access

Determines if a student currently has valid access to content.

**Parameters:**
- `student-address` (principal): Student's wallet address
- `content-id` (uint): Content ID

**Returns:** Boolean indicating active access

## Payment Flow

When a student purchases content:

1. **Total Price Calculation**: Based on creator-set price
2. **Commission Calculation**: Platform commission = (price × commission rate) / 10000
3. **Creator Earnings**: Creator receives (price - commission)
4. **Commission Transfer**: Platform receives commission amount
5. **Access Grant**: Student receives time-limited access

Example with 1,000,000 microstacks price and 2.5% commission:
- Commission: 25,000 microstacks
- Creator receives: 975,000 microstacks
- Platform receives: 25,000 microstacks

## Access Control Model

- **Time-Based Access**: All purchases grant access for 90,000 blocks
- **Renewable Access**: Students can extend access by repurchasing
- **Block-Height Tracking**: Access expiration based on blockchain block height
- **Non-Transferable**: Access rights are tied to purchasing wallet address

## Security Considerations

### Input Validation

All user inputs are validated for:
- String length constraints
- Price positivity
- Content ID existence
- Category formatting

### Authorization Checks

- Content updates restricted to original creators
- Deactivation allowed for creators and contract owner
- Commission adjustments restricted to contract owner
- Fee withdrawals restricted to contract owner

### Payment Safety

- All STX transfers are validated before state changes
- Insufficient funds errors prevent partial transactions
- Commission calculations use basis points to avoid rounding errors

## Deployment

1. Deploy contract to Stacks blockchain
2. Contract deployer becomes contract owner
3. Default commission rate set to 250 basis points (2.5%)
4. Content ID counter initialized to 1

## Use Cases

### For Educators

- Publish courses, tutorials, study guides, or educational resources
- Set custom pricing for content
- Update content details as needed
- Receive automatic payments minus platform commission
- Deactivate outdated or incorrect content

### For Students

- Browse and purchase educational content
- Receive time-limited access to materials
- Renew access for frequently used content
- Build a personal library of learning resources
- Verify access status at any time

### For Platform Administrators

- Collect commission on all transactions
- Adjust commission rates as needed
- Deactivate inappropriate content
- Withdraw accumulated platform fees
- Monitor marketplace activity

## Limitations

- Maximum 100 content items per creator
- Content lists capped at 100 items (overflow protection)
- Access duration fixed at 90,000 blocks
- No refund mechanism implemented
- Content cannot be reactivated once deactivated
- No content preview or rating system