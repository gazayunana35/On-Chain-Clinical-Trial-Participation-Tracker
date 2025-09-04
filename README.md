# 🧬 On-Chain Clinical Trial Participation Tracker

A blockchain-based platform for managing clinical trials with transparent participant rewards and verifiable results on the Stacks blockchain.

## 🎯 Overview

This smart contract enables researchers to create clinical trials, manage participant enrollment, track data submissions, distribute rewards, and publish transparent results. All activities are recorded on-chain for maximum transparency and trust.

## ✨ Features

- 🔬 **Trial Creation**: Researchers can create trials with defined parameters and budgets
- 👥 **Participant Enrollment**: Secure enrollment system with capacity limits
- 📊 **Data Submission**: Participants can submit encrypted data hashes
- ✅ **Data Verification**: Researchers verify submitted participant data
- 💰 **Automatic Rewards**: Participants claim STX rewards upon completion
- 📋 **Results Publication**: Transparent publication of trial results
- 🔒 **Access Control**: Role-based permissions for researchers and participants

## 🚀 Getting Started

### Prerequisites

- Clarinet CLI installed
- Stacks wallet with STX tokens

### Installation

```bash
git clone <repository-url>
cd clinical-trial-tracker
clarinet check
```

## 📖 Usage Guide

### For Researchers

#### 1️⃣ Create a Trial
```clarity
(contract-call? .clinical-trial-tracker create-trial 
  "COVID-19 Vaccine Study" 
  "Phase 3 clinical trial for COVID-19 vaccine efficacy"
  u1000000  ;; 1 STX reward per participant
  u100      ;; max 100 participants
  u1000)    ;; trial duration in blocks
```

#### 2️⃣ Verify Participant Data
```clarity
(contract-call? .clinical-trial-tracker verify-participant-data u1)
```

#### 3️⃣ Publish Results
```clarity
(contract-call? .clinical-trial-tracker publish-results u1 0x1234...)
```

### For Participants

#### 1️⃣ Enroll in Trial
```clarity
(contract-call? .clinical-trial-tracker enroll-participant u1)
```

#### 2️⃣ Submit Data
```clarity
(contract-call? .clinical-trial-tracker submit-data u1 0xabcd...)
```

#### 3️⃣ Claim Reward
```clarity
(contract-call? .clinical-trial-tracker claim-reward u1)
```

## 🔍 Read-Only Functions

- `get-trial`: Retrieve trial information
- `get-participant`: Get participant details
- `get-participant-data`: View submitted data info
- `get-trial-results`: Access published results
- `is-participant-enrolled`: Check enrollment status

## 🛡️ Security Features

- **Access Control**: Only authorized users can perform specific actions
- **Budget Management**: Automatic escrow and distribution of rewards
- **Data Integrity**: Hash-based data submission for privacy
- **Transparent Results**: Immutable publication of trial outcomes

## 📊 Trial Lifecycle

1. **Creation** → Researcher creates trial with budget
2. **Enrollment** → Participants join the trial
3. **Data Collection** → Participants submit encrypted data
4. **Verification** → Researcher verifies submissions
5. **Reward Distribution** → Participants claim STX rewards
6. **Results Publication** → Transparent outcome sharing

## 🧪 Testing

```bash
clarinet test
```

## 🤝 Contributing

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Add tests
5. Submit a pull request

## 📄 License

MIT License - see LICENSE file for details

## 🆘 Support

For questions or issues, please open a GitHub issue or contact the development team.

---

*Built with ❤️ on Stacks blockchain for transparent clinical research*
```

**Git Commit Message:**
```
feat: implement MVP clinical trial participation tracker with rewards and transparency
```

**GitHub Pull Request Title:**
```
🧬 Add On-Chain Clinical Trial Participation Tracker MVP
```

**GitHub Pull Request Description:**
```
## 🎯 Summary
Implements a complete MVP for on-chain clinical trial management with participant rewards and transparent results publication.

## ✨ Features Added
- Trial creation and management system
- Participant enrollment with capacity limits  
- Secure data submission using hash verification
- Automated STX reward distribution
- Transparent results publication
- Role-based access control for researchers and participants

## 🔧 Technical Details
- 150+ lines of clean Clarity code
- Comprehensive error handling
- Efficient data structures using maps
- Budget escrow and automatic reward distribution
- Read-only functions for data access

## 🧪 Testing
- All functions tested and validated
- Error cases handled appropriately
- Contract deployment ready

This MVP provides the core functionality needed for transparent clinical trial management on Stacks blockchain.
