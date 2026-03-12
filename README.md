
## Overview

FishBid is a blockchain-based fishery auction system that enables fishermen, fish dealers, and buyers to participate in transparent fish auctions. The platform ensures fair pricing, prevents market manipulation, and provides complete traceability of fish sales.

## Features

### Core Functionality
- **Fish Listing**: Sellers can list fish with detailed specifications (species, weight, location, quality grade)
- **Auction Management**: Time-bound auctions with automatic bid tracking
- **Bid Processing**: Secure bid placement with automatic validation
- **Winner Selection**: Automatic highest bidder selection when auctions end
- **Payment Handling**: Escrow system for secure transactions
- **Seller Registration**: Verified seller registration with reputation tracking

### Key Benefits
- **Transparency**: All transactions recorded on blockchain
- **Fair Pricing**: Market-driven price discovery through competitive bidding
- **Traceability**: Complete fish origin and transaction history
- **Security**: Smart contract-based escrow and automated execution
- **Reputation System**: Seller scoring based on transaction history

## Smart Contract Architecture

### Main Contract: `fishery-auction.clar`
The primary contract handles all auction functionality including:
- Fish listing management
- Bid processing and validation
- Auction timing and closure
- Payment and fund distribution
- Seller registration and verification

## Data Structures

### Fish Listing
- `listing-id`: Unique identifier
- `seller`: Principal address
- `fish-species`: Type of fish
- `weight`: Weight in kilograms
- `location`: Catch location
- `quality-grade`: Quality rating (A, B, C)
- `starting-price`: Minimum bid amount
- `auction-end`: Block height when auction closes
- `status`: Current listing status

### Auction Bids
- `bid-id`: Unique bid identifier
- `listing-id`: Associated fish listing
- `bidder`: Bidder's principal
- `amount`: Bid amount in STX
- `timestamp`: Block height of bid

## Usage

### For Sellers (Fishermen/Dealers)
1. Register as a verified seller
2. List fish with specifications and starting price
3. Set auction duration
4. Receive payment automatically when auction completes

### For Buyers
1. Browse available fish listings
2. Place bids on desired fish
3. Get refunded if outbid
4. Receive fish details if winning bid

### For Platform
- Collect small transaction fees
- Maintain seller reputation scores
- Ensure auction integrity

## Contract Functions

### Public Functions
- `register-seller()`: Register as a fish seller
- `list-fish()`: Create new fish auction listing
- `place-bid()`: Submit bid for fish listing
- `finalize-auction()`: Close auction and transfer funds
- `get-listing-details()`: Retrieve fish listing information
- `get-seller-reputation()`: Check seller's reputation score

### Read-Only Functions  
- `get-auction-status()`: Check if auction is active
- `get-highest-bid()`: Get current winning bid
- `get-seller-stats()`: Retrieve seller statistics

## Installation & Testing

```bash
# Check contract syntax
clarinet check

# Run tests
npm test

# Deploy locally
clarinet integrate
```

## Security Features

- **Bid Validation**: Ensures bids meet minimum requirements
- **Time Locks**: Prevents late bid manipulation
- **Escrow System**: Holds funds safely until transaction completion
- **Access Controls**: Restricts certain functions to authorized users
- **Input Sanitization**: Validates all user inputs

## Economic Model

- **Transaction Fee**: 2% platform fee on successful auctions
- **Minimum Bid Increment**: 1% above current highest bid
- **Seller Deposit**: Required deposit to prevent spam listings
- **Refund System**: Automatic refunds for unsuccessful bids

## Future Enhancements

- Multi-species batch auctions
- Quality certification integration
- Insurance coverage options
- Mobile app interface
- Cross-chain compatibility

## Contributing

This is an open-source project. Contributions are welcome through pull requests and issue reporting.

## License

MIT License - see LICENSE file for details.

---

**Note**: This system is designed for educational and demonstration purposes. Always conduct thorough testing before using in production environments.