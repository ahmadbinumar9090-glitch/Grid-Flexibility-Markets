# Grid-Flexibility-Markets

## Overview

Grid-Flexibility-Markets is a community demand response platform that enables settlements of flexibility events using smart meter data. The system allows participants to register load curtailment offers with time-bounded Service Level Agreements (SLAs), performs automated settlement using metered baselines and oracle attestations, and implements performance-based incentives and penalties for participants.

## Project Description

Community demand response platform settling flexibility events using smart meter data.

This platform provides a decentralized infrastructure for managing grid flexibility through three core smart contracts that work together to create a comprehensive demand response marketplace.

## Smart Contracts

### 1. flex-offer-registry

**Purpose:** Registrations for load curtailment offers with time-bounded SLAs

This contract manages the registration and storage of flexibility offers from participants. It allows users to:
- Register load curtailment offers with specific capacity commitments
- Define time-bounded Service Level Agreements
- Update and manage offer parameters
- Track offer status and availability

### 2. event-settlement

**Purpose:** Automated settlement using metered baselines and oracle attestations

This contract handles the settlement process for flexibility events. Key features include:
- Automated settlement calculations based on metered data
- Integration with baseline measurements
- Oracle attestation verification
- Settlement execution and finalization

### 3. penalty-and-reward

**Purpose:** Performance-based incentives and penalties for participants

This contract manages the incentive structure for the platform:
- Calculate performance-based rewards for successful curtailment
- Apply penalties for non-compliance with SLAs
- Track participant performance history
- Distribute rewards and enforce penalties

## Technology Stack

- **Language:** Clarity
- **Platform:** Stacks Blockchain
- **Development Tool:** Clarinet
- **Testing Framework:** Vitest

## Getting Started

### Prerequisites

- Clarinet CLI installed
- Node.js and npm
- Basic understanding of Clarity smart contracts

### Installation

```bash
# Clone the repository
git clone https://github.com/ahmadbinumar9090-glitch/Grid-Flexibility-Markets.git

# Navigate to project directory
cd Grid-Flexibility-Markets

# Install dependencies
npm install
```

### Development

```bash
# Check contract syntax
clarinet check

# Run tests
npm test

# Start development console
clarinet console
```

## Contract Architecture

The three contracts work together in the following flow:

1. **Registration Phase:** Participants register their flexibility offers through `flex-offer-registry`
2. **Event Execution:** When flexibility events occur, metered data is collected and validated
3. **Settlement Phase:** The `event-settlement` contract processes metered data and calculates settlements
4. **Incentive Distribution:** The `penalty-and-reward` contract applies performance-based incentives

## Use Cases

- **Grid Operators:** Manage demand response events during peak load periods
- **Energy Consumers:** Participate in demand response programs and earn rewards
- **Aggregators:** Pool flexibility offers from multiple participants
- **Utilities:** Implement decentralized load management strategies

## Security Considerations

- All contracts implement proper access controls
- Settlement calculations are deterministic and verifiable
- Oracle data is validated before use in settlements
- Participant balances and commitments are tracked securely

## Contributing

Contributions are welcome! Please follow the standard fork-and-pull-request workflow.

## License

This project is open source and available for community use.

## Contact

For questions or support, please open an issue in the GitHub repository.
