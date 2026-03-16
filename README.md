
VoteAI is a decentralized smart contract system that enables AI-driven predictions for referendum outcomes. The platform allows users to submit prediction models, vote on their accuracy, and track performance metrics over time. This creates a decentralized oracle system for political and governance predictions.

## Features

### Core Functionality
- **Referendum Management**: Create and manage referendum proposals with metadata
- **AI Model Submissions**: Submit prediction models with confidence scores
- **Prediction Tracking**: Store and validate prediction outcomes
- **Reputation System**: Track predictor performance and reliability
- **Voting System**: Community voting on prediction accuracy
- **Reward Distribution**: Token-based incentives for accurate predictions

### Smart Contract Capabilities
- Referendum creation and management
- AI model prediction submission
- Outcome verification and scoring
- Reputation tracking for predictors
- Community governance through voting
- Automated reward distribution

## Technical Architecture

### Data Structures
- **Referendums**: Store proposal details, voting periods, and outcomes
- **Predictions**: AI model predictions with confidence scores and metadata
- **Predictors**: User profiles with reputation scores and historical performance
- **Votes**: Community votes on prediction accuracy
- **Outcomes**: Final results and accuracy measurements

### Key Functions
- `create-referendum`: Initialize new referendum proposals
- `submit-prediction`: Submit AI model predictions
- `finalize-referendum`: Close voting and determine outcomes
- `update-reputation`: Calculate and update predictor scores
- `distribute-rewards`: Allocate tokens based on accuracy
- `vote-on-prediction`: Community voting on prediction quality

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Stacks wallet for testing
- Node.js and npm for testing scripts

### Installation
```bash
git clone <repository-url>
cd VoteAI
npm install
```

### Testing
```bash
clarinet test
```

### Deployment
```bash
clarinet deploy --mainnet
```

## Usage Examples

### Creating a Referendum
```clarity
(create-referendum 
  "2024 Presidential Election" 
  "Prediction for 2024 US Presidential Election outcome"
  u1640995200  ;; voting deadline
  u1641081600) ;; outcome deadline
```

### Submitting a Prediction
```clarity
(submit-prediction 
  u1           ;; referendum-id
  u75          ;; confidence score (0-100)
  "candidate-a" ;; predicted outcome
  "Random Forest model with 85% historical accuracy")
```

### Voting on Predictions
```clarity
(vote-on-prediction 
  u1    ;; prediction-id
  true  ;; accuracy vote
  "Well-researched model with strong fundamentals")
```

## Contract Architecture

The VoteAI contract is built as a single, comprehensive smart contract that manages all functionality without external dependencies. It uses Clarity's built-in data structures and functions to provide:

- Secure state management
- Access control mechanisms
- Event emission for front-end integration
- Gas-optimized operations
- Error handling and validation

## Security Features

- Input validation on all user inputs
- Access control for administrative functions
- Prevention of double-voting
- Secure reward calculation and distribution
- Protection against manipulation attacks

## Roadmap

- [ ] Advanced ML model integration
- [ ] Cross-chain prediction aggregation
- [ ] Enhanced reputation algorithms
- [ ] Mobile app integration
- [ ] API for external data feeds

## Contributing

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Add tests for new functionality
5. Submit a pull request

## License

MIT License - see LICENSE file for details

## Contact

For questions and support, please open an issue on the GitHub repository.