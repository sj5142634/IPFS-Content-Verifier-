# 🔐 IPFS Content Verifier

A decentralized content verification system built on Stacks blockchain that enables users to verify and validate IPFS content through cryptographic hash validation and economic incentives.

## 🚀 Features

- **📝 Content Registration**: Register IPFS content with hash validation
- **🔍 Hash Verification**: Validate content integrity using IPFS hash comparison
- **💰 Economic Incentives**: Stake-based verification with rewards and penalties
- **⚡ Challenge System**: Community-driven content validation through challenges
- **📊 Reputation Tracking**: Verifier reputation system based on successful validations
- **🔄 Automatic Validation**: Built-in IPFS hash format validation

## 🛠️ Core Functions

### 📋 Content Verification

```clarity
(verify-content 
  "QmYourIPFSHashHere123456789012345678901234567890" 
  "image/jpeg" 
  1024 
  1000000)
```

### 🔎 Content Lookup

```clarity
(get-content-by-hash "QmYourIPFSHashHere123456789012345678901234567890")
(get-content-info 1)
```

### ⚔️ Challenge Content

```clarity
(challenge-content 1 "Invalid content hash" 1000000)
```

### 💸 Withdraw Stakes

```clarity
(withdraw-stake 1)
```

## 🎯 How It Works

1. **🔒 Stake & Verify**: Users stake STX tokens to verify IPFS content
2. **📈 Build Reputation**: Successful verifications increase reputation score
3. **🚨 Challenge Invalid Content**: Community can challenge suspicious content
4. **⚖️ Dispute Resolution**: Contract owner resolves challenges with rewards/penalties
5. **💎 Earn Rewards**: Honest verifiers earn rewards from successful challenges

## 📊 Contract State

- **Minimum Stake**: 1,000,000 microSTX (1 STX)
- **Challenge Period**: 144 blocks (~24 hours)
- **Reward Percentage**: 10% of total stakes

## 🔧 Usage Examples

### Register New Content
```bash
clarinet console
(contract-call? .ipfs-content-verifier verify-content 
  "QmYourIPFSHashHere123456789012345678901234567890" 
  "application/pdf" 
  u2048 
  u1000000)
```

### Check Content Status
```bash
(contract-call? .ipfs-content-verifier get-content-info u1)
```

### Challenge Suspicious Content
```bash
(contract-call? .ipfs-content-verifier challenge-content 
  u1 
  "Hash doesn't match actual content" 
  u1000000)
```

### View Your Reputation
```bash
(contract-call? .ipfs-content-verifier get-verifier-stats tx-sender)
```

## 🧪 Testing

Run the test suite:
```bash
clarinet test
```

## 🏗️ Development

### Prerequisites
- Clarinet installed
- Node.js for testing framework

### Setup
```bash
git clone <repository>
cd ipfs-content-verifier
clarinet check
```

### Deploy
```bash
clarinet deploy --testnet
```

## 🎪 Contract Architecture

The contract includes:
- **📚 Content Registry**: Stores verified content metadata
- **🛡️ Challenge System**: Handles content disputes
- **📈 Reputation System**: Tracks verifier performance
- **💰 Economic Model**: Stake-based incentives

## 🔍 Error Codes

- `u100`: Unauthorized access
- `u101`: Content already verified
- `u102`: Content not found
- `u103`: Invalid IPFS hash format
- `u104`: Invalid content type
- `u105`: Insufficient stake amount
- `u106`: Content already challenged
- `u107`: Challenge period expired
- `u108`: Invalid challenge

## 📜 License

MIT License - Build amazing things! 🚀

## 🤝 Contributing

1. Fork the repository
2. Create your feature branch
3. Commit your changes
4. Push to the branch
5. Create a Pull Request

---

*Made with ❤️ for the decentralized web*
