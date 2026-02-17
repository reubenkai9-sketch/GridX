
GridX is a decentralized energy management platform that rewards consumers for shifting their electricity usage to off-peak hours. By leveraging blockchain technology and smart contracts, GridX creates transparent incentives that help balance grid load while reducing costs for both utilities and consumers.

## Problem Statement

Electrical grids face significant challenges during peak demand hours, leading to:
- Higher operational costs for utilities
- Increased strain on infrastructure
- Environmental impact from firing up additional power plants
- Higher electricity rates for consumers

## Solution

GridX implements a reward-based system that incentivizes consumers to use electricity during off-peak hours. The smart contract manages:

1. **Energy Usage Registration**: Track consumption patterns with timestamps
2. **Peak Period Management**: Define and update peak/off-peak time windows
3. **Reward Distribution**: Automatically calculate and distribute rewards for off-peak usage
4. **Consumer Profiles**: Maintain user accounts with usage history and reward balances
5. **Utility Administration**: Allow authorized utilities to manage the system parameters

## Core Features

### For Consumers
- Register as energy consumers with verified meter IDs
- Record energy usage automatically or manually
- Earn rewards (in STX or tokens) for off-peak consumption
- Withdraw accumulated rewards
- View usage statistics and reward history

### For Utilities
- Define peak and off-peak time periods
- Set reward rates per kilowatt-hour
- Register and verify consumer meters
- Monitor grid load distribution
- Adjust incentive parameters based on demand

### System Management
- Multi-signature contract owner controls
- Emergency pause functionality
- Transparent reward calculation
- Immutable usage records
- Dispute resolution mechanisms

## Technical Architecture

The GridX smart contract is built on the Stacks blockchain using Clarity, ensuring:
- **Transparency**: All transactions and calculations are publicly verifiable
- **Security**: Non-custodial design with user-controlled withdrawals
- **Efficiency**: Optimized gas costs for frequent usage reporting
- **Reliability**: No external dependencies or oracle requirements

## Usage Flow

1. **Registration**: Consumer registers with their smart meter ID
2. **Usage Recording**: Energy consumption is recorded with timestamp and amount
3. **Reward Calculation**: System determines if usage occurred during off-peak hours
4. **Reward Accrual**: Tokens are allocated to consumer's account
5. **Withdrawal**: Consumer withdraws rewards at their convenience

## Reward Calculation

Rewards are calculated using the formula:
```
reward = energy_used (kWh) × off_peak_rate × time_factor
```

Where:
- `energy_used`: Actual consumption in kilowatt-hours
- `off_peak_rate`: Base reward rate set by utility
- `time_factor`: Multiplier based on how far into off-peak period

## Configuration

Key parameters managed by utilities:
- Peak hours definition (e.g., 4 PM - 9 PM)
- Off-peak reward rates
- Minimum usage threshold for rewards
- Maximum reward caps per billing cycle

## Security Considerations

- Only registered utilities can modify system parameters
- Consumers can only record usage for their own meters
- Reward claims are validated against actual recorded usage
- Rate changes include grace periods to prevent gaming
- All administrative actions are logged on-chain

## Installation & Deployment

```bash
# Install Clarinet
npm install -g @hirosystems/clarinet-cli

# Clone and navigate to project
cd GridX

# Check contract validity
clarinet check

# Run tests
npm test

# Deploy to testnet
clarinet deploy --testnet
```

## Testing

The project includes comprehensive tests covering:
- Consumer registration and validation
- Usage recording across different time periods
- Reward calculation accuracy
- Access control and authorization
- Edge cases and error conditions

## Future Enhancements

- Integration with IoT smart meters for automatic reporting
- Dynamic pricing based on real-time grid load
- Peer-to-peer energy trading marketplace
- Carbon credit tracking and rewards
- Mobile app for consumer interaction

## Contributing

GridX is designed for utilities and energy providers looking to implement demand response programs using blockchain technology. For partnership inquiries or technical support, please refer to the documentation.

## License

MIT License - See LICENSE file for details

## Contact

For more information about GridX implementation and deployment, visit the documentation in the `/docs` folder.
