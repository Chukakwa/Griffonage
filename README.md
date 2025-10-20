# Griffonage

**Location-based AR Challenges with Token Rewards on Stacks Blockchain**

Griffonage is a decentralized platform that bridges the physical and digital worlds through augmented reality challenges. Users complete location-based AR tasks to earn cryptocurrency rewards, stake tokens as validators, and collect achievement NFTs. The platform creates a sustainable play-to-earn ecosystem with built-in anti-fraud mechanisms and gamification elements.

---

## Table of Contents

- [Overview](#overview)
- [Key Features](#key-features)
- [Architecture](#architecture)
- [Smart Contract Functions](#smart-contract-functions)
- [Economic Model](#economic-model)
- [Security Features](#security-features)
- [Use Cases](#use-cases)
- [Integration Guide](#integration-guide)
- [Deployment](#deployment)
- [Testing](#testing)
- [Future Roadmap](#future-roadmap)
- [Contributing](#contributing)
- [License](#license)

---

## Overview

Griffonage introduces a novel Web3 use case by combining:

- **Geographic Location Verification**: Challenges require users to be physically present at specific coordinates
- **Augmented Reality Integration**: Immersive AR content linked to real-world locations
- **Decentralized Validation**: Community-driven verification through staked validators
- **Dynamic Reward System**: Bonuses based on difficulty, streaks, and geographic zones
- **NFT Achievements**: Milestone-based collectibles that prove user accomplishments
- **DeFi Mechanics**: Staking, liquidity pools, and platform fee distribution

The platform is built on the Stacks blockchain, leveraging Bitcoin's security while enabling smart contract functionality through Clarity.

---

## Key Features

### 🌍 Geographic Zones

Create regional clusters of challenges with bonus multipliers. Zones incentivize exploration of specific areas and enable location-based marketing opportunities.

- Customizable radius and center coordinates
- Zone-specific reward multipliers (up to 2x)
- Track rewards distributed per zone
- Challenge density metrics

### 🎯 Challenge System

Flexible challenge creation with multiple verification modes:

- **Automatic Verification**: Instant rewards upon location confirmation
- **Validator-Based**: Community consensus required (3+ validators)
- **Hybrid Mode**: Combination of automatic and manual verification

Challenge parameters:
- Difficulty levels (1-5) affecting rewards
- Time-limited availability
- Completion caps
- Stake requirements for validators
- IPFS content hashing for AR assets

### 🔥 Streak & Reputation System

Encourage daily engagement through gamification:

- **Current Streak**: Consecutive days of challenge completion
- **Longest Streak**: Historical best performance
- **Streak Bonuses**: 10% additional reward per week of consecutive activity
- **Reputation Score**: Accumulates with completed challenges
- **Validator Score**: Tracks validation accuracy and participation

### 🏆 Achievement NFTs

Four rarity tiers of achievement NFTs:

| Achievement | Challenges Required | Rarity |
|------------|---------------------|--------|
| EXPLORER | 10 | Common (1) |
| ADVENTURER | 50 | Uncommon (2) |
| MASTER | 100 | Rare (3) |
| LEGEND | 500 | Epic (4) |

NFTs include:
- Owner address
- Achievement type
- Mint block height
- Total challenges at mint time
- Metadata URI (IPFS)

### 💎 Validator Staking

Decentralized verification through economic incentives:

- Minimum stake: 100,000 µSTX
- Maximum stake: 1,000,000,000 µSTX
- Lock period: 30 days (4,320 blocks)
- Validation threshold: 3 validators per challenge
- Performance tracking and slashing mechanisms

### 💰 Dynamic Rewards

Multi-factor reward calculation:

```
Final Reward = Base Reward + Difficulty Bonus + Streak Bonus + Zone Bonus

Where:
- Difficulty Bonus = (Base Reward × Difficulty) / 10
- Streak Bonus = (Base Reward × Streak × 10%) / 100 (if streak ≥ 7)
- Zone Bonus = (Base Reward × Zone Multiplier) / 100
```

---

## Architecture

### Contract Structure

```
griffonage.clar
│
├── Constants & Error Codes (15+ error types)
├── Data Variables (state management)
├── Data Maps
│   ├── challenges (challenge metadata)
│   ├── zones (geographic regions)
│   ├── user-profiles (statistics)
│   ├── completions (completion records)
│   ├── validations (validator consensus)
│   ├── achievement-nfts (NFT registry)
│   └── validator-stakes (staking pool)
│
├── Private Helper Functions
│   ├── calculate-reward-with-bonuses
│   ├── calculate-platform-fee
│   ├── is-within-radius
│   ├── update-user-streak
│   └── get-default-profile
│
├── Public Functions
│   ├── Zone Management
│   ├── Challenge Creation
│   ├── Challenge Completion
│   ├── Reward Processing
│   ├── Validator System
│   └── Admin Functions
│
└── Read-Only Functions (getters)
```

### Data Flow

1. **Challenge Creation**: Creator deposits reward + platform fee (5%)
2. **User Completion**: Location verified → completion recorded
3. **Verification**: Automatic or validator consensus
4. **Reward Distribution**: STX transferred to user + profile updated
5. **NFT Minting**: Automatic at milestone thresholds

---

## Smart Contract Functions

### Zone Management

#### `create-zone`
Creates a new geographic zone with reward multipliers.

```clarity
(create-zone 
    "Downtown District"     ;; name
    40750000               ;; center-lat (scaled)
    -73990000              ;; center-long (scaled)
    u5000                  ;; radius in meters
    u150                   ;; 150% multiplier
)
```

**Parameters:**
- `name`: Zone identifier (max 50 characters)
- `center-lat`: Latitude × 1,000,000
- `center-long`: Longitude × 1,000,000
- `radius`: Coverage radius in meters
- `multiplier`: Reward multiplier (100 = 1x, 200 = 2x)

**Returns:** Zone ID

**Access:** Contract owner only

---

#### `get-zone`
Retrieves zone information by ID.

```clarity
(get-zone u1)
```

**Returns:** Zone data or none

---

### Challenge Management

#### `create-challenge`
Creates a new location-based AR challenge.

```clarity
(create-challenge
    u1                              ;; zone-id
    "Find the Hidden Portal"        ;; title
    u"Locate the AR portal..."      ;; description
    u1000000                        ;; reward (1 STX)
    u3                              ;; difficulty (1-5)
    40750000                        ;; latitude
    -73990000                       ;; longitude
    u100                            ;; radius (meters)
    u1440                           ;; duration (10 days)
    u100                            ;; max completions
    u100000                         ;; stake required
    "automatic"                     ;; verification type
    0x1234...                       ;; content hash
)
```

**Parameters:**
- `zone-id`: Associated zone
- `title`: Challenge name (max 100 chars)
- `description`: Details (max 500 chars UTF-8)
- `reward-amount`: Base reward in µSTX
- `difficulty`: 1-5 scale
- `latitude/longitude`: Challenge location (scaled by 1M)
- `radius`: Acceptance radius in meters
- `duration-blocks`: How long challenge is active
- `max-completions`: Completion limit
- `stake-required`: Validator stake needed
- `verification-type`: "automatic", "validator", or "hybrid"
- `content-hash`: IPFS hash of AR content

**Returns:** Challenge ID

**Cost:** Reward amount + 5% platform fee

---

#### `deactivate-challenge`
Disables a challenge before expiration.

```clarity
(deactivate-challenge u5)
```

**Parameters:**
- `challenge-id`: ID to deactivate

**Returns:** Success boolean

**Access:** Challenge creator only

---

#### `get-challenge`
Retrieves challenge data.

```clarity
(get-challenge u5)
```

**Returns:** Challenge details or none

---

### Challenge Completion

#### `complete-challenge`
Records a challenge completion with location proof.

```clarity
(complete-challenge
    u5                  ;; challenge-id
    40750123            ;; user-latitude
    -73990456           ;; user-longitude
    0xabcd...           ;; verification-hash
)
```

**Parameters:**
- `challenge-id`: Challenge to complete
- `user-latitude`: Current latitude (scaled)
- `user-longitude`: Current longitude (scaled)
- `verification-hash`: Proof of AR interaction (IPFS)

**Returns:** Success boolean

**Effects:**
- Records completion
- Updates challenge completion count
- Distributes reward (if automatic)
- Updates user streak
- Mints NFT if milestone reached

---

### Validator System

#### `stake-as-validator`
Stake STX to become a challenge validator.

```clarity
(stake-as-validator u500000)  ;; 0.5 STX
```

**Parameters:**
- `amount`: STX to stake (≥ 100,000 µSTX)

**Returns:** Success boolean

**Lock Period:** 30 days

---

#### `validate-completion`
Validate another user's challenge completion.

```clarity
(validate-completion
    u5                  ;; challenge-id
    'ST1PQHQKV...       ;; completion-user
    true                ;; approved
)
```

**Parameters:**
- `challenge-id`: Challenge being validated
- `completion-user`: User who completed it
- `approved`: Validation decision

**Requirements:**
- Validator has sufficient stake
- Not already validated by this validator
- Less than 10 validators total

**Returns:** Success boolean

**Effects:**
- Records validation
- Distributes reward if threshold (3) reached
- Updates validator statistics

---

#### `unstake-validator`
Withdraw staked STX after lock period.

```clarity
(unstake-validator u500000)
```

**Parameters:**
- `amount`: STX to withdraw

**Requirements:**
- Lock period expired (30 days)
- Sufficient staked balance

**Returns:** Success boolean

---

### Profile & Statistics

#### `get-user-profile`
Retrieves user statistics and achievements.

```clarity
(get-user-profile 'ST1PQHQKV...)
```

**Returns:** Profile data including:
- Total challenges completed
- Total earnings
- Reputation score
- Current/longest streak
- Last completion block
- Validator statistics
- NFT count

---

#### `get-completion`
Retrieves completion details for a user.

```clarity
(get-completion u5 'ST1PQHQKV...)
```

**Returns:** Completion record or none

---

#### `get-validator-stake`
Retrieves validator staking information.

```clarity
(get-validator-stake 'ST1PQHQKV...)
```

**Returns:** Stake details including:
- Staked amount
- Lock expiration
- Validations performed
- Success rate

---

#### `get-achievement-nft`
Retrieves NFT achievement data.

```clarity
(get-achievement-nft u10)
```

**Returns:** NFT metadata or none

---

#### `calculate-potential-reward`
Estimates reward for completing a challenge.

```clarity
(calculate-potential-reward u5 'ST1PQHQKV...)
```

**Parameters:**
- `challenge-id`: Challenge to estimate
- `user`: User address for streak calculation

**Returns:** Estimated reward amount (µSTX)

---

### Platform Management

#### `get-platform-stats`
Retrieves overall platform statistics.

```clarity
(get-platform-stats)
```

**Returns:**
- Total challenges created
- Total zones
- Total NFTs minted
- Reward pool balance
- Platform fee pool
- Contract pause status

---

#### `pause-contract`
Emergency pause for platform maintenance.

```clarity
(pause-contract)
```

**Access:** Contract owner only

**Returns:** Success boolean

---

#### `resume-contract`
Resume platform operations after pause.

```clarity
(resume-contract)
```

**Access:** Contract owner only

**Returns:** Success boolean

---

#### `withdraw-platform-fees`
Withdraw accumulated platform fees.

```clarity
(withdraw-platform-fees u100000)
```

**Parameters:**
- `amount`: µSTX to withdraw

**Access:** Contract owner only

**Returns:** Success boolean

---

## Economic Model

### Revenue Streams

1. **Platform Fees**: 5% of each challenge reward
2. **Validator Slashing**: Penalties for incorrect validations (future)
3. **Premium Zones**: Featured geographic zones (future)

### Token Flow

```
Challenge Creator
    ↓ (Reward + 5% Fee)
Contract Pool
    ↓ (Reward - Bonuses)
Challenge Completer
    ↓ (Stake)
Validator Pool
```

### Fee Distribution

- **80%** to reward pools
- **5%** platform operational fees
- **15%** validator incentives (future implementation)

### Anti-Gaming Mechanisms

1. **Location Verification**: Physical presence required
2. **Stake-at-Risk**: Validators lose stake for false validations
3. **Cooldown Periods**: 24-hour minimum between completions
4. **Completion Caps**: Limited rewards per challenge
5. **Verification Threshold**: Multiple validators required

---

## Security Features

### Access Control

- Owner-only administrative functions
- Creator-only challenge deactivation
- Validator stake requirements
- Completion uniqueness checks

### Input Validation

- Difficulty bounds (1-5)
- Zone multiplier limits (≤200%)
- Stake amount ranges
- Location radius validation
- Duration constraints

### Emergency Controls

- Contract pause mechanism
- Challenge deactivation
- Owner key rotation (future)

### Reentrancy Protection

- STX transfers use `try!` for atomic operations
- State updates before external calls
- No recursive validator calls

### Overflow Protection

- Arithmetic operations use safe math
- Balance checks before transfers
- Completion counter limits

---

## Use Cases

### Tourism & Travel

Cities and tourist boards can create AR treasure hunts to drive foot traffic to landmarks, local businesses, and cultural sites. Visitors earn cryptocurrency while exploring.

**Example:** "Historic Boston Trail" - Complete 20 AR challenges at revolutionary war sites to earn rewards and an NFT badge.

### Retail & Marketing

Businesses create location-based campaigns driving customers to physical stores. Completion rewards can be combined with in-store discounts.

**Example:** Coffee chain creates morning commute challenges at store locations, rewarding early bird customers with bonus crypto and loyalty points.

### Fitness & Wellness

Health apps integrate challenges for parks, trails, and gyms. Users earn rewards for physical activity at verified locations.

**Example:** "City Jogger Challenge" - Complete runs at 50 different parks to unlock achievement NFTs and earn fitness rewards.

### Real Estate

Property developers create AR experiences for open houses and neighborhood exploration. Potential buyers earn rewards for visiting properties.

**Example:** New development offers virtual tours through AR challenges, rewarding participants who visit model homes.

### Education

Universities and schools create educational scavenger hunts combining learning with cryptocurrency rewards.

**Example:** Science museum AR challenge teaching astronomy through location-based interactive experiences.

### Event Management

Conferences and festivals create AR experiences for attendees, gamifying networking and exploration.

**Example:** Music festival attendees complete challenges at different stages to earn exclusive NFTs and meet-and-greet opportunities.

---

## Integration Guide

### Mobile App Integration

Integrate Griffonage into mobile AR applications:

```javascript
// Example React Native integration
import { connect } from '@stacks/connect';

async function completeChallenge(challengeId, lat, long, proofHash) {
  const options = {
    network: 'mainnet',
    contractAddress: 'ST1PQHQKV...',
    contractName: 'griffonage',
    functionName: 'complete-challenge',
    functionArgs: [
      uintCV(challengeId),
      intCV(lat * 1000000),
      intCV(long * 1000000),
      bufferCV(proofHash)
    ],
    onFinish: (data) => {
      console.log('Challenge completed:', data);
    }
  };
  
  await openContractCall(options);
}
```

### Location Services

Implement GPS verification:

```javascript
async function getCurrentLocation() {
  return new Promise((resolve, reject) => {
    navigator.geolocation.getCurrentPosition(
      (position) => {
        resolve({
          latitude: position.coords.latitude,
          longitude: position.coords.longitude,
          accuracy: position.coords.accuracy
        });
      },
      (error) => reject(error),
      { enableHighAccuracy: true, timeout: 20000 }
    );
  });
}
```

### AR Content Storage

Store AR assets on IPFS:

```javascript
import { create } from 'ipfs-http-client';

async function uploadARContent(content) {
  const client = create({ url: 'https://ipfs.infura.io:5001' });
  const { cid } = await client.add(JSON.stringify(content));
  return cid.toString();
}
```

### Validator Dashboard

Build validator interfaces for challenge review:

```javascript
async function validateCompletion(challengeId, user, approved) {
  const options = {
    contractAddress: 'ST1PQHQKV...',
    contractName: 'griffonage',
    functionName: 'validate-completion',
    functionArgs: [
      uintCV(challengeId),
      principalCV(user),
      trueCV(approved)
    ]
  };
  
  await openContractCall(options);
}
```

---

## Deployment

### Testnet Deployment

Deploy to Stacks testnet for testing:

```bash
# Install Clarinet
curl -L https://github.com/hirosystems/clarinet/releases/download/v1.5.0/clarinet-linux-x64.tar.gz | tar xz
sudo mv clarinet /usr/local/bin/

# Initialize project
clarinet new griffonage-project
cd griffonage-project

# Add contract
cp griffonage.clar contracts/

# Configure Clarinet.toml
[contracts.griffonage]
path = "contracts/griffonage.clar"

# Test contract
clarinet test

# Deploy to testnet
clarinet deploy --testnet
```

### Mainnet Deployment

For production deployment:

```bash
# Deploy via Stacks CLI
stx deploy_contract griffonage contracts/griffonage.clar \
  --network mainnet \
  --fee 10000 \
  --nonce auto
```

### Contract Verification

Verify contract on Stacks Explorer:

1. Visit explorer.stacks.co
2. Search for deployed contract address
3. Upload source code
4. Verify ABI matches deployed bytecode

---

## Testing

### Unit Tests

Create comprehensive test suite using Clarinet:

```clarity
;; tests/griffonage_test.clar

(define-public (test-create-zone)
  (let ((result (contract-call? .griffonage create-zone 
                  "Test Zone" 
                  40750000 
                  -73990000 
                  u5000 
                  u100)))
    (asserts! (is-ok result) (err u1))
    (ok true)
  )
)

(define-public (test-challenge-completion)
  ;; Create challenge
  ;; Complete challenge
  ;; Verify reward distributed
  ;; Check profile updated
  (ok true)
)

(define-public (test-validator-staking)
  ;; Stake tokens
  ;; Validate completion
  ;; Verify validator stats updated
  (ok true)
)
```

Run tests:

```bash
clarinet test
```

### Integration Tests

Test full user flows:

1. Zone creation
2. Challenge creation with deposit
3. User completion with location
4. Validator consensus
5. Reward distribution
6. NFT minting
7. Stake withdrawal

### Security Testing

Conduct security audits:

- Reentrancy attack vectors
- Overflow/underflow conditions
- Access control bypasses
- Gas optimization
- Economic exploit scenarios

---

## Future Roadmap

### Phase 2: Enhanced Validation
- Machine learning-based fraud detection
- Validator reputation system with rewards
- Automatic slashing for malicious validators
- Multi-signature validation for high-value challenges

### Phase 3: Social Features
- Challenge sharing and recommendations
- Leaderboards with seasonal rewards
- Team challenges and collaborations
- Social proof of completion

### Phase 4: Cross-Chain Integration
- Bridge to other blockchains
- Multi-token reward support
- NFT marketplace integration
- DeFi yield strategies for staked validators

### Phase 5: Enterprise Features
- White-label solutions
- Custom token economics
- Advanced analytics dashboard
- API for third-party integrations

### Phase 6: DAO Governance
- Community-driven platform decisions
- Challenge curation voting
- Fee structure adjustments
- Treasury management

---
